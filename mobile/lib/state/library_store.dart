import 'dart:io';

import 'package:flutter/foundation.dart';

import '../data/storage.dart';
import '../models/models.dart';
import '../models/reading_stats.dart';
import '../services/ai_service.dart';
import '../services/open_library_service.dart';
import '../services/sync_service.dart';
import '../services/wikidata_service.dart';

/// The single source of app state. Screens read it with
/// `context.watch<LibraryStore>()` and call its methods to change things;
/// every change is written straight to disk.
class LibraryStore extends ChangeNotifier {
  LibraryStore({WikidataService? wikidata, AiService? ai, SyncService? sync, OpenLibraryService? openLibrary, SylStorage? storage})
      : _storage = storage,
        clock = DateTime.now,
        wikidata = wikidata ?? WikidataService(),
        ai = ai ?? AiService(),
        sync = sync ?? SyncService(),
        openLibrary = openLibrary ?? OpenLibraryService();

  /// In-memory store for tests and previews: nothing is written to disk.
  LibraryStore.memory({
    List<Entity> entities = const [],
    List<Relationship> relationships = const [],
    AppSettings settings = const AppSettings(),
    List<Book>? books,
    SyncService? sync,
    WikidataService? wikidata,
    AiService? ai,
    OpenLibraryService? openLibrary,
    DateTime Function()? clock,
  })  : clock = clock ?? DateTime.now,
        wikidata = wikidata ?? WikidataService(),
        ai = ai ?? AiService(),
        sync = sync ?? SyncService(),
        openLibrary = openLibrary ?? OpenLibraryService(),
        _memoryOnly = true {
    _entities = [...entities];
    _relationships = [...relationships];
    _settings = settings;
    _books = books != null ? [...books] : _booksFromOldLibrary();
    _loading = false;
  }

  bool _memoryOnly = false;

  /// What "today" is for the reading log (tests set it).
  DateTime Function() clock;
  final WikidataService wikidata;
  final AiService ai;
  final SyncService sync;
  final OpenLibraryService openLibrary;
  SylStorage? _storage;

  List<Entity> _entities = [];
  List<Relationship> _relationships = [];
  AppSettings _settings = const AppSettings();
  List<Book> _books = [];
  DeletedLog _deleted = DeletedLog();
  bool _loading = true;
  String? _error;
  final Set<String> _busy = {}; // entity ids with an AI/Wikidata call in flight

  List<Entity> get entities => List.unmodifiable(_entities);
  List<Relationship> get relationships => List.unmodifiable(_relationships);
  AppSettings get settings => _settings;
  bool get loading => _loading;
  String? get error => _error;

  /// Something the user should know about that didn't stop the library opening.
  String? get notice => _notice;
  String? _notice;
  String get dataPath => _storage?.root.path ?? '';
  bool isBusy(String id) => _busy.contains(id);

  /// All your books, in the order you added them.
  List<Book> get bookList => List.unmodifiable(_books);

  /// Goes up with every change to the library, so a sync can tell whether you
  /// changed something while it was waiting for the PC.
  int _revision = 0;

  /// Who is named in whose facts, worked out once between changes: the map
  /// and the entry page ask for it on every rebuild.
  final Map<String, List<Entity>> _mentions = {};
  final Map<String, RegExp?> _patterns = {};

  @override
  void notifyListeners() {
    _mentions.clear();
    _patterns.clear();
    super.notifyListeners();
  }

  /// The book the Library and Map show, if any.
  Book? get currentBook => bookByTitle(_settings.currentBook);

  /// The chapter of the book the Library shows (its spoiler shield).
  int? get spoilerChapter => currentBook?.chapter;

  Book? bookByTitle(String? title) {
    if (title == null) return null;
    final t = title.trim().toLowerCase();
    for (final b in _books) {
      if (b.title.toLowerCase() == t) return b;
    }
    return null;
  }

  /// The spoiler shield for a book: how far you've read it. Entries with no
  /// book, or a book you haven't set a chapter for, are not limited. A book
  /// you removed keeps the chapter you'd reached.
  int? chapterFor(String? bookTitle) {
    final b = bookByTitle(bookTitle);
    return b != null || bookTitle == null ? b?.chapter : _settings.removedBooks[_titleKey(bookTitle)];
  }

  static String _titleKey(String title) => title.trim().toLowerCase();

  /// The spoiler shield that applies to [e]: its own book's chapter.
  int? capFor(Entity e) => chapterFor(e.book);

  /// Whether [e] first appears past your chapter in its book. Such entries are
  /// counted, never named, everywhere in the app.
  bool isHidden(Entity e) => e.isPast(capFor(e));

  /// Wikidata describes the whole story ("King of Gondor"), so its description
  /// and other names are only shown openly once you've finished [e]'s book.
  /// Until then the entry page keeps them behind a tap.
  bool wikidataIsSafe(Entity e) => bookByTitle(e.book)?.status == 'finished';

  /// Every entry you've reached.
  List<Entity> get visibleEntities => _entities.where((e) => !isHidden(e)).toList();

  /// [e]'s AI lore, unless it was written from chapters you haven't reached.
  Lore loreFor(Entity e) => e.visibleLore(capFor(e));

  /// Before books existed there was one chapter for everything: every book
  /// starts with that chapter, so nothing hidden before becomes visible.
  List<Book> _booksFromOldLibrary() {
    final titles = <String>{
      if (_settings.currentBook != null) _settings.currentBook!,
      for (final e in _entities)
        if (e.book != null && e.book!.trim().isNotEmpty) e.book!.trim(),
    };
    final now = nowIso();
    final out = <Book>[];
    for (final t in titles) {
      if (out.any((b) => b.title.toLowerCase() == t.toLowerCase())) continue;
      out.add(Book(id: _uniqueBookId(t, out), title: t, chapter: _settings.spoilerChapter, updatedAt: now));
    }
    return out;
  }

  String _uniqueBookId(String title, List<Book> taken) {
    final base = slugify(title);
    var id = base;
    var n = 2;
    while (taken.any((b) => b.id == id)) {
      id = '$base-${n++}';
    }
    return id;
  }

  Future<void> load() async {
    if (_memoryOnly) return;
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      final storage = _storage ??= await SylStorage.open();
      await storage.settled();
      _entities = await _storage!.loadEntities();
      _relationships = await _storage!.loadRelationships();
      _settings = await _storage!.loadSettings();
      _deleted = await _storage!.loadDeleted();
      final books = await _storage!.loadBooks();
      if (books == null) {
        _books = _booksFromOldLibrary();
        await _storage!.saveBooks(_books);
      } else {
        _books = books;
      }
      await tidyBooks();
      if (storage.unreadable.isNotEmpty) {
        _notice = "SYL couldn't read ${storage.unreadable.join(', ')}. A copy is kept in the data folder"
            '${_settings.syncUrl.isEmpty ? '.' : '; a sync may bring back what was in it.'}';
      }
    } catch (e) {
      _error = 'Could not open the SYL library: $e';
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  // ---- lookups --------------------------------------------------------------

  Entity? byId(String id) {
    for (final e in _entities) {
      if (e.id == id) return e;
    }
    return null;
  }

  Entity? byName(String name) {
    final n = name.trim().toLowerCase();
    for (final e in _entities) {
      if (e.name.toLowerCase() == n || e.external.aliases.any((a) => a.toLowerCase() == n)) return e;
    }
    return null;
  }

  /// Every book title in use: your books plus any an entry names (one
  /// spelling each: "mistborn" and "Mistborn" are the same book).
  List<String> get books {
    final out = <String>[];
    for (final t in [for (final b in _books) b.title, for (final e in _entities) ?e.book]) {
      if (t.trim().isNotEmpty && !out.any((o) => sameTitle(o, t))) out.add(t.trim());
    }
    return out..sort((a, b) => a.toLowerCase().compareTo(b.toLowerCase()));
  }

  /// Keeps books and entries in step: books whose titles differ only in
  /// capitals become one (keeping whichever knows more), every entry's book is
  /// spelled like its book, and a book an entry names but your list lacks is
  /// added (with no chapter set yet).
  Future<void> tidyBooks() async {
    var changed = false;
    final keep = <String, Book>{};
    for (final b in _books) {
      final k = b.title.trim().toLowerCase();
      final other = keep[k];
      if (other == null) {
        keep[k] = b;
        continue;
      }
      var winner = _richer(other, b);
      final loser = identical(winner, other) ? b : other;
      // Keep the nicer spelling ("Mistborn" over "mistborn") whichever copy wins.
      if (winner.title == winner.title.toLowerCase() && loser.title != loser.title.toLowerCase()) {
        winner = winner.copyWith(title: loser.title.trim(), updatedAt: nowIso());
      }
      keep[k] = winner;
      _deleted.books[loser.id] = nowIso();
      changed = true;
    }
    _books = keep.values.toList();

    for (final e in _entities.toList()) {
      final title = e.book?.trim();
      if (title == null || title.isEmpty) continue;
      final book = bookByTitle(title);
      if (book == null) {
        if (_settings.removedBooks.containsKey(_titleKey(title))) continue; // you removed it
        _books.add(Book(id: _uniqueBookId(title, _books), title: title, updatedAt: nowIso()));
        changed = true;
      } else if (book.title != e.book) {
        await _put(e.copyWith(book: book.title));
      }
    }
    // A removed book that came back (with a sync) takes up your old chapter again.
    for (final (i, b) in _books.indexed.toList()) {
      if (!_settings.removedBooks.containsKey(_titleKey(b.title))) continue;
      final chapter = _settings.removedBooks[_titleKey(b.title)];
      if (b.chapter == null && chapter != null) {
        _books[i] = b.copyWith(chapter: chapter, updatedAt: nowIso());
        changed = true;
      }
      await _forgetRemoved(b.title);
    }
    final current = bookByTitle(_settings.currentBook);
    if (current != null && current.title != _settings.currentBook) {
      _settings = _settings.copyWith(currentBook: current.title);
      await _storage?.saveSettings(_settings);
    }
    if (changed) {
      await _storage?.saveDeleted(_deleted);
      await _saveBooks();
    }
  }

  /// Of two copies of one book, the one that knows more about it.
  static Book _richer(Book a, Book b) {
    int score(Book x) =>
        (x.chapter != null ? 4 : 0) + (x.coverId != null ? 2 : 0) + (x.totalChapters != null ? 2 : 0) +
        (x.author.isNotEmpty ? 1 : 0) + (x.title != x.title.toLowerCase() ? 1 : 0);
    final sa = score(a), sb = score(b);
    if (sa != sb) return sa > sb ? a : b;
    return a.updatedAt.compareTo(b.updatedAt) >= 0 ? a : b;
  }

  int get visibleFactCount => _entities.fold(0, (n, e) => n + e.visibleFacts(capFor(e)).length);

  /// Whether you've reached the link's chapter in its book, and both its ends.
  bool linkVisible(Relationship r) {
    for (final e in [byId(r.source), byId(r.target)]) {
      if (e != null && isHidden(e)) return false;
    }
    if (r.chapter == null) return true;
    final cap = chapterFor(byId(r.source)?.book ?? byId(r.target)?.book);
    return cap == null || r.chapter! <= cap;
  }

  List<Relationship> linksFor(String id) => _relationships.where((r) => r.involves(id) && linkVisible(r)).toList();

  /// Other entities whose name or alias shows up in [e]'s visible facts.
  List<Entity> mentionsIn(Entity e) => _mentions[e.id] ??= _findMentions(e);

  List<Entity> _findMentions(Entity e) {
    final text = e.visibleFacts(capFor(e)).map((f) => f.text).join(' ');
    if (text.isEmpty) return [];
    return _entities.where((o) {
      if (o.id == e.id || isHidden(o)) return false;
      return _patterns.putIfAbsent(o.id, () => o.mentionPattern)?.hasMatch(text) ?? false;
    }).toList();
  }

  /// Entities that mention [e] in their facts (backlinks).
  List<Entity> mentionedBy(Entity e) => _entities.where((o) => o.id != e.id && !isHidden(o) && mentionsIn(o).any((m) => m.id == e.id)).toList();

  List<Entity> search(String q, {String? type}) {
    final query = q.trim().toLowerCase();
    return _entities.where((e) {
      if (type != null && e.type != type) return false;
      if (query.isEmpty) return true;
      if (e.name.toLowerCase().contains(query)) return true;
      // Part of another name would give it away ("king" finding Aragorn); all of it, you already know.
      final safe = wikidataIsSafe(e);
      if (e.external.aliases.any((a) => safe ? a.toLowerCase().contains(query) : a.toLowerCase() == query)) return true;
      if (loreFor(e).tags.any((t) => t.toLowerCase().contains(query))) return true;
      return e.visibleFacts(capFor(e)).any((f) => f.text.toLowerCase().contains(query));
    }).toList();
  }

  // ---- mutations ------------------------------------------------------------

  Future<void> _put(Entity e) async {
    final updated = e.copyWith(meta: EntityMeta(
      firstSeen: e.meta.firstSeen,
      lastUpdated: nowIso(),
      status: e.meta.status,
      source: e.meta.source,
    ));
    // In memory first: a second quick change must build on this one.
    _revision++;
    final i = _entities.indexWhere((x) => x.id == e.id);
    if (i >= 0) {
      _entities[i] = updated;
    } else {
      _entities.add(updated);
      _entities.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }
    await _storage?.saveEntity(updated);
    notifyListeners();
  }

  /// Creates an entity; returns the existing one if the name is taken.
  Future<Entity> createEntity({
    required String name,
    required String type,
    String? book,
    int chapter = 1,
    WikidataInfo? wikidataInfo,
  }) async {
    final existing = byName(name) ?? (wikidataInfo == null ? null : byId(wikidataInfo.id));
    if (existing != null) return existing;
    var id = wikidataInfo?.id ?? slugify(name);
    var n = 2;
    while (byId(id) != null || (_storage?.entityExists(id) ?? false)) {
      id = '${slugify(name)}-${n++}';
    }
    var e = Entity.create(
      name: name,
      type: type,
      book: book ?? _settings.currentBook,
      discoveryChapter: chapter,
      source: wikidataInfo == null ? 'manual' : 'wikidata',
    );
    e = Entity(id: id, name: e.name, type: e.type, book: e.book, discoveryChapter: e.discoveryChapter, meta: e.meta);
    if (wikidataInfo != null) e = _applyWikidata(e, wikidataInfo);
    await _put(e);
    return e;
  }

  Future<void> updateEntity(Entity e) => _put(e);

  Future<void> deleteEntity(String id) async {
    _revision++;
    _entities.removeWhere((e) => e.id == id);
    final now = nowIso();
    _deleted.entities[id] = now;
    for (final r in _relationships.where((r) => r.involves(id))) {
      _deleted.relationships[r.key] = now;
    }
    _relationships.removeWhere((r) => r.involves(id));
    await _storage?.deleteEntity(id);
    await _storage?.saveRelationships(_relationships);
    await _storage?.saveDeleted(_deleted);
    notifyListeners();
  }

  Future<void> addFact(Entity e, String text, int chapter) async {
    final current = byId(e.id) ?? e;
    final t = text.trim();
    if (t.isEmpty) return;
    final dup = current.facts.any((f) => f.chapter == chapter && f.text.toLowerCase() == t.toLowerCase());
    if (dup) return;
    final facts = [...current.facts, Fact.create(t, chapter)]
      ..sort((a, b) => a.chapter != b.chapter ? a.chapter.compareTo(b.chapter) : a.timestamp.compareTo(b.timestamp));
    await _put(current.copyWith(
      facts: facts,
      discoveryChapter: chapter < current.discoveryChapter ? chapter : current.discoveryChapter,
    ));
  }

  /// Rewrites a fact in place. It keeps its id, so the edit replaces the old
  /// words on the PC at the next sync instead of sitting beside them.
  Future<void> updateFact(Entity e, String factId, String text, int chapter) async {
    final current = byId(e.id) ?? e;
    final t = text.trim();
    if (t.isEmpty) return;
    final facts = [
      for (final f in current.facts) f.id == factId ? f.copyWith(text: t, chapter: chapter) : f,
    ]..sort((a, b) => a.chapter != b.chapter ? a.chapter.compareTo(b.chapter) : a.timestamp.compareTo(b.timestamp));
    await _put(current.copyWith(
      facts: facts,
      discoveryChapter: chapter < current.discoveryChapter ? chapter : current.discoveryChapter,
    ));
  }

  Future<void> removeFact(Entity e, String factId) async {
    final current = byId(e.id) ?? e;
    _deleted.facts[factId] = nowIso();
    await _put(current.copyWith(facts: current.facts.where((f) => f.id != factId).toList()));
    await _storage?.saveDeleted(_deleted);
  }

  Future<void> addLink(String source, String target, String type, {String description = '', int? chapter}) async {
    if (source == target) return;
    final exists = _relationships.any(
        (r) => r.source == source && r.target == target && r.type.toLowerCase() == type.toLowerCase());
    if (exists) return;
    _revision++;
    _relationships.add(Relationship(
      source: source,
      target: target,
      type: type.trim(),
      description: description.trim(),
      chapter: chapter,
      createdAt: nowIso(),
    ));
    await _storage?.saveRelationships(_relationships);
    notifyListeners();
  }

  Future<void> removeLink(Relationship r) async {
    _revision++;
    _relationships.removeWhere((x) => x.source == r.source && x.target == r.target && x.type == r.type);
    _deleted.relationships[r.key] = nowIso();
    await _storage?.saveRelationships(_relationships);
    await _storage?.saveDeleted(_deleted);
    notifyListeners();
  }

  Future<void> updateSettings(AppSettings s) async {
    _settings = s;
    await _storage?.saveSettings(s);
    notifyListeners();
  }

  // ---- books -------------------------------------------------------------------

  Future<void> _saveBooks() async {
    _revision++;
    await _storage?.saveBooks(_books);
    notifyListeners();
  }

  /// Adds a book (or returns the one with that title). The first book you add
  /// becomes the one the Library shows.
  Future<Book> addBook({
    required String title,
    String author = '',
    int? totalChapters,
    List<String> chapterNames = const [],
    int? chapter,
    String status = 'reading',
    String? openLibraryKey,
    int? coverId,
  }) async {
    final t = title.trim();
    final existing = bookByTitle(t);
    if (existing != null) return existing;
    if (t.isEmpty) throw ArgumentError('A book needs a title');
    // Adding a removed book again: its entries are shielded where you left off.
    final leftOff = _settings.removedBooks[_titleKey(t)];
    final b = Book(
      id: _uniqueBookId(t, _books),
      title: t,
      author: author.trim(),
      totalChapters: totalChapters,
      chapterNames: chapterNames,
      chapter: chapter ?? leftOff,
      status: status,
      openLibraryKey: openLibraryKey,
      coverId: coverId,
      updatedAt: nowIso(),
    );
    _revision++;
    _books.add(b);
    await _forgetRemoved(t);
    if (currentBook == null && status == 'reading') {
      _settings = _settings.copyWith(currentBook: t);
      await _storage?.saveSettings(_settings);
    }
    await _saveBooks();
    return b;
  }

  /// Saves changes to a book. A new title is carried over to its entries.
  /// Moving your chapter on (or back) is noted in the book's reading log for
  /// today, and marking it finished notes the day you finished it.
  Future<void> updateBook(Book b) async {
    final i = _books.indexWhere((x) => x.id == b.id);
    if (i < 0) return;
    final old = _books[i];
    _revision++;
    _books[i] = _logReading(old, b).copyWith(updatedAt: nowIso());
    if (old.title != b.title) {
      for (final e in _entities.where((e) => sameTitle(e.book, old.title)).toList()) {
        await _put(e.copyWith(book: b.title));
      }
      if (_settings.currentBook == old.title) {
        _settings = _settings.copyWith(currentBook: b.title);
        await _storage?.saveSettings(_settings);
      }
    }
    await _saveBooks();
  }

  /// [b] with today's reading noted. Only a move from a chapter you'd already
  /// set counts: setting where you are for the first time isn't reading.
  /// Going back takes chapters off today again (so an undo leaves no trace).
  Book _logReading(Book old, Book b) {
    final today = dayKey(clock());
    var log = b.readingLog;
    final moved = old.chapter != null && b.chapter != null ? b.chapter! - old.chapter! : 0;
    if (moved != 0) {
      final day = b.readOn(today) ?? ReadingDay(today);
      final chapters = day.chapters + moved;
      log = [
        for (final d in log)
          if (d.date != today) d,
        if (chapters > 0 || day.marked) day.copyWith(chapters: chapters < 0 ? 0 : chapters),
      ]..sort((x, y) => x.date.compareTo(y.date));
    }
    if (b.status == 'finished') {
      return b.copyWith(readingLog: log, finishedAt: old.status == 'finished' ? b.finishedAt : (b.finishedAt ?? today));
    }
    return b.copyWith(readingLog: log, clearFinishedAt: true);
  }

  /// You read the last chapter: the book is finished, and today counts as a
  /// day you read. Returns the book as it was, for [updateBook] to undo it.
  Future<Book> finishBook(Book b) async {
    final before = _books.where((x) => x.id == b.id).firstOrNull ?? b;
    await updateBook(_markedToday(before).copyWith(status: 'finished'));
    return before;
  }

  /// "I read today": today counts for your streak even if you didn't finish a chapter.
  Future<void> markReadToday(Book b) async {
    final current = _books.where((x) => x.id == b.id).firstOrNull;
    if (current == null) return;
    await updateBook(_markedToday(current));
  }

  Book _markedToday(Book b) {
    final today = dayKey(clock());
    final day = b.readOn(today) ?? ReadingDay(today);
    return b.copyWith(
      readingLog: [for (final d in b.readingLog) if (d.date != today) d, day.copyWith(marked: true)]
        ..sort((x, y) => x.date.compareTo(y.date)),
    );
  }

  /// Your reading habit across every book, as of now.
  ReadingStats get readingStats => ReadingStats(_books, clock());

  /// How many books you mean to finish this year (null clears the goal).
  Future<void> setReadingGoal(int? books) => updateSettings(
      books == null || books <= 0 ? _settings.copyWith(clearGoal: true) : _settings.copyWith(readingGoal: books));

  /// The photo you chose as [b]'s cover, if it is on this device.
  File? coverFileFor(Book b) => _storage?.coverFile(b.coverFile);

  /// Uses a photo you picked as [b]'s cover.
  Future<void> setOwnCover(Book b, List<int> bytes, String extension) async {
    final storage = _storage;
    if (storage == null) return;
    final old = b.coverFile;
    final name = await storage.saveCover(b.id, bytes, extension);
    final current = _books.where((x) => x.id == b.id).firstOrNull ?? b;
    await updateBook(current.copyWith(coverFile: name));
    await storage.deleteCover(old);
  }

  /// Goes back to the Open Library cover.
  Future<void> clearOwnCover(Book b) async {
    final current = _books.where((x) => x.id == b.id).firstOrNull ?? b;
    await _storage?.deleteCover(current.coverFile);
    await updateBook(current.copyWith(clearCoverFile: true));
  }

  final Set<String> _coverTried = {};

  /// Finds a cover on Open Library for a book that has none yet (once per
  /// book per session, and quietly: no connection just means no cover).
  Future<void> findCover(Book b) async {
    if (b.coverId != null || _memoryOnly || !_coverTried.add(b.id)) return;
    try {
      final q = b.author.isEmpty ? b.title : '${b.title} ${b.author}';
      final hit = (await openLibrary.search(q)).where((h) => h.coverId != null).firstOrNull;
      final current = _books.where((x) => x.id == b.id).firstOrNull;
      if (hit == null || current == null) return;
      await updateBook(current.copyWith(coverId: hit.coverId, openLibraryKey: current.openLibraryKey ?? hit.key));
    } catch (_) {}
  }

  /// Moves your place in a book (null turns its spoiler shield off).
  Future<void> setChapter(String bookTitle, int? chapter) async {
    final b = bookByTitle(bookTitle) ?? await addBook(title: bookTitle);
    await updateBook(chapter == null ? b.copyWith(clearChapter: true) : b.copyWith(chapter: chapter));
  }

  /// The book the Library and Map show.
  Future<void> setCurrentBook(String? title) =>
      updateSettings(title == null ? _settings.copyWith(clearBook: true) : _settings.copyWith(currentBook: title));

  Future<void> _forgetRemoved(String title) async {
    if (!_settings.removedBooks.containsKey(_titleKey(title))) return;
    _settings = _settings.copyWith(removedBooks: {..._settings.removedBooks}..remove(_titleKey(title)));
    await _storage?.saveSettings(_settings);
  }

  /// Removes a book from your list. Its entries stay (they keep the title),
  /// and so does their spoiler shield.
  Future<void> deleteBook(String id) async {
    final b = _books.where((x) => x.id == id).firstOrNull;
    if (b == null) return;
    _revision++;
    _books.removeWhere((x) => x.id == id);
    _deleted.books[id] = nowIso();
    if (_entities.any((e) => sameTitle(e.book, b.title))) {
      _settings = _settings.copyWith(removedBooks: {..._settings.removedBooks, _titleKey(b.title): b.chapter});
      await _storage?.saveSettings(_settings);
    }
    await _storage?.saveDeleted(_deleted);
    if (_settings.currentBook == b.title) {
      final next = _books.where((x) => x.status == 'reading').firstOrNull;
      _settings = next == null ? _settings.copyWith(clearBook: true) : _settings.copyWith(currentBook: next.title);
      await _storage?.saveSettings(_settings);
    }
    await _saveBooks();
  }

  // ---- sync with the PC -------------------------------------------------------

  bool _syncing = false;
  bool get syncing => _syncing;

  /// Send this library to `syl.py serve` on the PC and take the merged
  /// library it returns. Returns a short summary for the user.
  Future<String> syncWithPc() async {
    if (_syncing) return 'A sync is already running.';
    _syncing = true;
    notifyListeners();
    try {
      final before = _entities.length;
      late SyncResult r;
      for (var attempt = 1; ; attempt++) {
        final sent = _revision;
        r = await sync.sync(
          _settings.syncUrl,
          _settings.syncCode,
          entities: _entities,
          relationships: _relationships,
          deleted: _deleted,
          books: _books,
        );
        if (sent == _revision) break;
        // You changed something while the PC was answering, so its answer
        // doesn't have it: send the library again rather than lose the change.
        if (attempt == 5) throw SyncException('The library kept changing during the sync. Try again in a moment.');
      }
      _entities = [...r.entities];
      _relationships = [...r.relationships];
      _deleted = r.deleted;
      if (r.books != null) _books = [...r.books!];
      // Written again if something changes while the files are being saved.
      for (int? saved; saved != _revision;) {
        final first = saved == null;
        saved = _revision;
        await _storage?.replaceLibrary([..._entities], [..._relationships], _deleted,
            books: r.books == null ? null : [..._books], backup: first);
      }
      await tidyBooks();
      final diff = _entities.length - before;
      final change = diff == 0 ? 'no new entries' : (diff > 0 ? '$diff new' : '${-diff} removed');
      return 'Synced: ${_entities.length} entries ($change), ${_relationships.length} links.';
    } finally {
      _syncing = false;
      notifyListeners();
    }
  }

  // ---- Wikidata -------------------------------------------------------------

  Entity _applyWikidata(Entity e, WikidataInfo w) => e.copyWith(
        type: e.type == 'Other' ? w.type : e.type,
        external: ExternalData(
          wikidataId: w.id,
          description: w.description,
          aliases: {...e.external.aliases, ...w.aliases}.toList()..sort(),
          instanceOf: w.instanceOf,
          safeFacts: w.safeFacts,
        ),
      );

  /// Link an existing entity to a Wikidata item; the user's facts are kept.
  Future<void> linkWikidata(Entity e, String qid) async {
    _busy.add(e.id);
    notifyListeners();
    try {
      final info = await wikidata.fetch(qid);
      final now = byId(e.id);
      if (now != null) await _put(_applyWikidata(now, info)); // null: deleted meanwhile
    } finally {
      _busy.remove(e.id);
      notifyListeners();
    }
  }

  // ---- AI -------------------------------------------------------------------

  List<String> _connectionsText(Entity e) {
    final out = <String>[];
    for (final r in linksFor(e.id)) {
      final other = byId(r.other(e.id));
      if (other == null) continue;
      out.add(r.source == e.id ? '${r.type} of ${other.name}' : '${other.name} is ${r.type} of this entity');
    }
    return out;
  }

  Future<void> generateLore(Entity e) async {
    _busy.add(e.id);
    notifyListeners();
    try {
      final current = byId(e.id) ?? e;
      final lore = await ai.generateLore(
          e: current, connections: _connectionsText(current), settings: _settings, chapter: capFor(current));
      // Writing takes a while: keep any facts added (or a deletion) meanwhile.
      final now = byId(e.id);
      if (now != null) await _put(now.copyWith(lore: lore));
    } finally {
      _busy.remove(e.id);
      notifyListeners();
    }
  }
}
