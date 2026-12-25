// The one place that changes the library and saves it.

import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:path_provider/path_provider.dart';

import 'book_text.dart';
import 'cast.dart';
import 'cast_list.dart';
import 'layout.dart';
import 'lookup.dart';
import 'patchwork.dart';
import 'migrate.dart';
import 'model.dart';
import 'names.dart';
import 'relations.dart';
import 'sample.dart';
import 'understand.dart';

/// Someone the book's own text (or a photo of it) mentions, not yet on the map.
class Newcomer {
  Newcomer(this.name, {this.alsoCalled = const [], this.kind = Kind.person, this.count = 1, this.snippet = '', this.chapter = 1, this.with_ = const {}});
  String name;
  final List<String> alsoCalled;
  Kind kind;
  final int count;
  final String snippet;
  final int chapter;

  /// Name -> how many paragraphs they share.
  final Map<String, int> with_;
}

class Store extends ChangeNotifier {
  Store({Library? library, this.persist = true, Lookup? lookup})
      : lib = library ?? Library(),
        lookup = lookup ?? Lookup();

  final Lookup lookup;

  Library lib;
  final bool persist;

  /// Set when the data file couldn't be read. It is kept beside the new one.
  String? recoveredFrom;

  /// Set when the last save failed (a full disk, say).
  String? saveError;

  Directory? _dir;
  File? _file;
  File? _secret;
  Future<void> _saving = Future.value();
  final Map<String, BookIndex> _index = {};

  // ------------------------------------------------------------------ io

  Future<void> load() async {
    if (persist && !kIsWeb) {
      final dir = _dir = await getApplicationDocumentsDirectory();
      _file = File('${dir.path}/syl.json');
      _secret = File('${dir.path}/syl_secret.json');
      var key = '';
      try {
        if (await _secret!.exists()) {
          key = ((jsonDecode(await _secret!.readAsString()) as Map)['ai_key'] as String?) ?? '';
        }
      } catch (_) {}
      // The last version could be left in its sample library, with your own
      // set aside. Bring yours back.
      final aside = File('${dir.path}/syl_mine.json');
      if (await aside.exists()) {
        try {
          if (await _file!.exists()) await _file!.rename('${dir.path}/syl_old_sample.json');
          await aside.rename(_file!.path);
        } catch (_) {}
      }
      try {
        if (await _file!.exists()) {
          final raw = (jsonDecode(await _file!.readAsString()) as Map).cast<String, Object?>();
          lib = Library.fromJson(raw, aiKey: key);
          if (needsMigration(raw)) {
            await _file!.copy('${dir.path}/syl_before_map.json');
            migrate(lib);
          }
        }
      } catch (_) {
        // Never save over a file we couldn't read. Keep it, start clean.
        final kept = '${_file!.path}.unreadable-${DateTime.now().millisecondsSinceEpoch}';
        try {
          await _file!.rename(kept);
          recoveredFrom = kept;
        } catch (_) {
          recoveredFrom = _file!.path;
          _file = null;
        }
        lib = Library(settings: Settings(aiKey: key));
      }
    }
    if (!lib.settings.samplesAdded) {
      lib.settings.samplesAdded = true;
      addSamples();
    }
    for (final b in lib.books) {
      arrange(b, save: false);
    }
    _changed();
    unawaited(_sweep());
  }

  void addSamples() {
    final s = sampleLibrary();
    for (final b in s.books) {
      if (lib.book(b.id) == null) lib.books.add(b);
      lib.deleted.remove(b.id);
    }
    lib.people.addAll(s.people.where((p) => lib.person(p.id) == null));
    lib.ties.addAll(s.ties.where((t) => lib.tie(t.id) == null));
    lib.notes.addAll(s.notes.where((n) => lib.note(n.id) == null));
    if (!lib.events.any((e) => lib.book(e.bookId)?.sample ?? false)) lib.events.addAll(s.events);
    for (final b in s.books) {
      arrange(b, save: false);
    }
    _changed();
  }

  bool get hasSamples => lib.books.any((b) => b.sample);

  void removeSamples() {
    _remember();
    for (final b in [...lib.books.where((b) => b.sample)]) {
      _dropBook(b, remember: false);
    }
    _changed();
  }

  /// Saves run one after another, each writing a temp file and renaming it
  /// over the old one, so a crash mid-save can't leave half a file.
  void _changed() {
    notifyListeners();
    if (!persist || kIsWeb || _file == null) return;
    final text = jsonEncode(lib.toJson());
    final secret = jsonEncode({'ai_key': lib.settings.aiKey});
    _saving = _saving.then((_) async {
      final tmp = File('${_file!.path}.tmp');
      await tmp.writeAsString(text, flush: true);
      await tmp.rename(_file!.path);
      await _secret!.writeAsString(secret, flush: true);
      if (saveError != null) {
        saveError = null;
        notifyListeners();
      }
    }).catchError((Object e) {
      saveError = '$e';
      notifyListeners();
    });
  }

  Future<void> flush() => _saving;
  String exportJson() => const JsonEncoder.withIndent(' ').convert(lib.toJson());

  /// One step back, for the Undo that follows anything that removes.
  String? _before;
  bool _grouped = false;
  void _remember() {
    if (!_grouped) _before = jsonEncode(lib.toJson());
  }

  /// Everything [f] does is undone by a single Undo.
  T asOne<T>(T Function() f) {
    _remember();
    final was = _grouped;
    _grouped = true;
    try {
      return f();
    } finally {
      _grouped = was;
    }
  }

  void undo() {
    if (_before == null) return;
    final key = lib.settings.aiKey;
    lib = Library.fromJson((jsonDecode(_before!) as Map).cast<String, Object?>(), aiKey: key);
    _before = null;
    _changed();
  }

  // --------------------------------------------------------------- books

  List<Book> get shelf {
    final l = [...lib.books];
    int rank(Book b) => switch (b.status) {
          BookStatus.reading => 0,
          BookStatus.upNext => 1,
          BookStatus.finished => 2,
        };
    l.sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      if (r != 0) return r;
      final x = b.finishedAt ?? b.lastOpenedAt ?? b.addedAt, y = a.finishedAt ?? a.lastOpenedAt ?? a.addedAt;
      return x.compareTo(y);
    });
    return l;
  }

  /// The paper used least so far, for the next book.
  int get freeHue {
    final n = List.filled(6, 0);
    for (final b in lib.books) {
      n[b.hue % 6] += b.sample ? 1 : 2;
    }
    return n.indexOf(n.reduce((a, b) => a < b ? a : b));
  }

  Cast cast(Book b, {int? asOf}) => Cast(lib, b, asOf: asOf);

  Book addBook({
    required String title,
    String author = '',
    int? chapters,
    String? series,
    int seriesIndex = 1,
    int chapter = 0,
    int? hue,
    BookIndex? text,
    int? coverId,
    Uint8List? cover,
    List<String>? chapterNames,
  }) {
    final b = Book(
      id: newId('b'),
      title: title.trim(),
      author: author.trim(),
      chapters: (chapters ?? 0) > 0 ? chapters : null,
      series: (series?.trim().isEmpty ?? true) ? null : series!.trim(),
      seriesIndex: seriesIndex,
      hue: hue ?? freeHue,
      chapterNames: chapterNames,
      lastOpenedAt: DateTime.now(),
    );
    lib.books.add(b);
    if (text != null) _attach(b, text);
    if (cover != null) setCover(b, coverId, cover);
    if (chapter > 0) setChapter(b, chapter, log: false);
    _changed();
    return b;
  }

  // ------------------------------------------------------------- covers

  final Map<String, Uint8List> _covers = {};
  final Set<String> _askedFor = {};

  File? _coverFile(Book b) => _dir == null ? null : File('${_dir!.path}/cover_${b.id}');

  /// The book's cover, once it's here. A backup carries only its number, so
  /// after restoring one the picture is fetched again.
  Uint8List? cover(Book b) {
    if (b.coverId == null) return null;
    final c = _covers[b.id];
    if (c == null && _askedFor.add(b.id)) unawaited(_loadCover(b));
    return c;
  }

  Future<void> _loadCover(Book b) async {
    final id = b.coverId;
    if (id == null) return;
    Uint8List? got;
    final f = _coverFile(b);
    try {
      if (f != null && await f.exists()) got = await f.readAsBytes();
    } catch (_) {}
    if (got == null) {
      got = await lookup.cover(id);
      if (got == null) return;
      try {
        await f?.writeAsBytes(got, flush: true);
      } catch (_) {}
    }
    if (b.coverId != id) return;
    _covers[b.id] = got;
    notifyListeners();
  }

  void setCover(Book b, int? id, Uint8List? bytes) {
    b
      ..coverId = id
      ..editedAt = DateTime.now();
    if (bytes != null) {
      _covers[b.id] = bytes;
      _askedFor.add(b.id);
      final f = _coverFile(b);
      if (f != null) {
        _saving = _saving.then((_) => f.writeAsBytes(bytes, flush: true)).then((_) {}).catchError((Object _) {});
      }
    }
    _changed();
  }

  void updateBook(Book b, void Function(Book) edit) {
    final oldWorld = b.world;
    edit(b);
    if ((b.chapters ?? 1) <= 0) b.chapters = null;
    b.editedAt = DateTime.now();
    if (b.world != oldWorld) {
      final shared = lib.books.any((x) => x.world == oldWorld);
      for (final p in lib.people) {
        // Moving into a series takes this book's people along.
        if (p.world == oldWorld && (!shared || p.bookId == b.id)) p.world = b.world;
      }
    }
    _changed();
  }

  static String _bare(String t) => t.toLowerCase().replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');

  /// A book of the reader's own that is already called this.
  Book? sameBook(String title, {String? except}) {
    final t = _bare(title);
    if (t.isEmpty) return null;
    return lib.books.where((b) => b.id != except && !b.sample && _bare(b.title) == t).firstOrNull;
  }

  /// The same book is on the shelf twice: everything from both goes on one
  /// map. Returns the one that stays.
  Book joinBooks(Book a, Book b) {
    _remember();
    final before = _before;
    int size(Book x) => (x.hasText ? 100000 : 0) + lib.people.where((p) => p.bookId == x.id).length;
    final keep = size(b) > size(a) ? b : a, gone = identical(keep, a) ? b : a;
    final here = [for (final p in lib.people) if (p.world == keep.world) p];
    final moved = [for (final p in lib.people) if (p.bookId == gone.id) p];
    final now = DateTime.now();
    for (final p in moved) {
      p
        ..bookId = keep.id
        ..world = keep.world
        ..x = null
        ..y = null
        ..pinned = false
        ..editedAt = now;
    }
    for (final p in lib.people) {
      if (p.diedBook == gone.id) p.diedBook = keep.id;
    }
    for (final t in lib.ties) {
      for (final s in t.states) {
        if (s.bookId == gone.id) s.bookId = keep.id;
      }
    }
    for (final n in lib.notes) {
      if (n.bookId == gone.id) n.bookId = keep.id;
    }
    for (var i = 0; i < lib.events.length; i++) {
      final e = lib.events[i];
      if (e.bookId == gone.id) lib.events[i] = ReadEvent(bookId: keep.id, from: e.from, to: e.to, at: e.at);
    }
    for (final p in moved) {
      final twin = here.where((h) => h.name.toLowerCase() == p.name.toLowerCase()).firstOrNull;
      if (twin != null) merge(twin, p);
    }
    keep
      ..chapters ??= gone.chapters
      ..chapter = max(keep.chapter, gone.chapter)
      ..rating ??= gone.rating
      ..coverId ??= gone.coverId
      ..editedAt = now;
    if (keep.author.isEmpty) keep.author = gone.author;
    if (keep.chapterNames.isEmpty) keep.chapterNames = gone.chapterNames;
    _dropBook(gone);
    arrange(keep, save: false);
    _before = before;
    _changed();
    return keep;
  }

  void deleteBook(Book b) {
    _remember();
    _dropBook(b);
    _changed();
  }

  void _dropBook(Book b, {bool remember = true}) {
    final now = DateTime.now();
    void gone(String id) {
      if (remember) lib.deleted[id] = now;
    }

    lib.books.remove(b);
    gone(b.id);
    final out = {for (final p in lib.people) if (p.bookId == b.id) p.id};
    lib.people.removeWhere((p) => out.contains(p.id));
    lib.ties.removeWhere((t) => out.contains(t.a) || out.contains(t.b));
    lib.notes.removeWhere((n) => n.bookId == b.id);
    lib.events.removeWhere((e) => e.bookId == b.id && b.sample);
    out.forEach(gone);
    // Its cover and names stay on disk until the next start, for Undo.
  }

  /// Clears out what deleted books left behind.
  Future<void> _sweep() async {
    final dir = _dir;
    if (dir == null || recoveredFrom != null) return;
    try {
      await for (final f in dir.list()) {
        final id = RegExp(r'^(?:cover_(.+)|names_(.+)\.json)$').firstMatch(f.uri.pathSegments.last);
        if (f is File && id != null && lib.book(id[1] ?? id[2]) == null) await f.delete();
      }
    } catch (_) {}
  }

  void opened(Book b) {
    b.lastOpenedAt = DateTime.now();
    _changed();
  }

  /// You've read up to here.
  void setChapter(Book b, int chapter, {bool log = true}) {
    final to = chapter.clamp(0, b.chapters ?? 9999);
    if (to == b.chapter) return;
    if (to > b.chapter) {
      if (log) lib.events.add(ReadEvent(bookId: b.id, from: b.chapter, to: to));
    } else {
      // Stepping back undoes today's reading of those chapters, so a slip of
      // the thumb doesn't count.
      for (var i = lib.events.length - 1; i >= 0; i--) {
        final e = lib.events[i];
        if (e.bookId != b.id) continue;
        if (DateTime.now().difference(e.at) > const Duration(hours: 12)) break;
        if (e.from >= to) {
          lib.events.removeAt(i);
        } else if (e.to > to) {
          lib.events[i] = ReadEvent(bookId: e.bookId, from: e.from, to: to, at: e.at);
        }
      }
    }
    b.chapter = to;
    if (b.status == BookStatus.upNext) b.status = BookStatus.reading;
    if (b.isFinished && to < (b.chapters ?? 0)) {
      b.status = BookStatus.reading;
      b.finishedAt = null;
    }
    b.editedAt = DateTime.now();
    _changed();
  }

  void finish(Book b, {int? rating}) {
    _remember();
    if (b.chapters != null && b.chapter < b.chapters!) setChapter(b, b.chapters!);
    b.status = BookStatus.finished;
    b.finishedAt = DateTime.now();
    b.rating = rating ?? b.rating;
    b.editedAt = DateTime.now();
    _changed();
  }

  // -------------------------------------------------- the book's own text

  void _attach(Book b, BookIndex ix) {
    _index[b.id] = ix;
    b.hasText = true;
    b.chapters ??= ix.chapters.length;
    if (_dir != null) {
      final f = File('${_dir!.path}/names_${b.id}.json');
      unawaited(f.writeAsString(ix.toJson(), flush: true).then((_) {}, onError: (Object e) {
        saveError = '$e';
        notifyListeners();
      }));
    }
  }

  void attachText(Book b, BookIndex ix) {
    _attach(b, ix);
    b.chapters = ix.chapters.length;
    b.editedAt = DateTime.now();
    _changed();
  }

  Future<BookIndex?> index(Book b) async {
    if (!b.hasText) return null;
    if (_index[b.id] != null) return _index[b.id];
    try {
      if (b.textAsset != null) {
        final data = await rootBundle.load(b.textAsset!);
        final bytes = data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
        return _index[b.id] = await compute(_buildIndex, (bytes, b.textAsset!));
      }
      final f = File('${_dir!.path}/names_${b.id}.json');
      return _index[b.id] = BookIndex.fromJson(await f.readAsString());
    } catch (_) {
      b.hasText = false;
      _changed();
      return null;
    }
  }

  /// People in the text up to where you are who aren't on the map. Never
  /// looks past [upTo].
  Future<List<Newcomer>> newcomers(Book b, {int from = 1, required int upTo}) async {
    final ix = await index(b);
    if (ix == null) return const [];
    final known = _knownNames(b);
    // Read everything up to here for who is who, then keep whoever turns up
    // from chapter [from] on.
    final all = ix.met(1, upTo);
    final recent = {for (final f in ix.met(from, upTo)) ...{f.name, ...f.alsoCalled}};
    final out = <Newcomer>[];
    for (final f in all) {
      if (![f.name, ...f.alsoCalled].any(recent.contains)) continue;
      if (_isKnown(f, known)) continue;
      var first = from;
      for (var c = 1; c <= upTo && c <= ix.chapters.length; c++) {
        if ([f.name, ...f.alsoCalled].any(ix.chapters[c - 1].names.containsKey)) {
          first = c;
          break;
        }
      }
      out.add(Newcomer(f.name,
          alsoCalled: f.alsoCalled.toList(),
          kind: f.isPlace ? Kind.place : Kind.person,
          count: f.count,
          snippet: f.snippet,
          chapter: first,
          with_: f.with_));
    }
    return out;
  }

  /// The same, from a photographed page or a shared passage.
  List<Newcomer> newcomersIn(Book b, String text) {
    final known = _knownNames(b);
    return [
      for (final f in gather([scanText(text)]))
        if (!_isKnown(f, known))
          Newcomer(f.name,
              alsoCalled: f.alsoCalled.toList(),
              kind: f.isPlace ? Kind.place : Kind.person,
              count: f.count,
              snippet: f.snippet,
              chapter: b.now,
              with_: f.with_)
    ];
  }

  Set<String> _knownNames(Book b) => {
        for (final p in lib.people)
          if (p.world == b.world)
            for (final n in p.allNames) ...{n.toLowerCase(), shortName(n).toLowerCase()}
      };

  bool _isKnown(Found f, Set<String> known) =>
      known.contains(f.name.toLowerCase()) || f.alsoCalled.any((n) => known.contains(n.toLowerCase()));

  /// Puts everyone picked on the map, and ties together the ones who share
  /// scenes: with each other, and with people already there.
  List<Person> addNewcomers(Book b, List<Newcomer> list) {
    _remember();
    final added = <Person>[];
    final byName = <String, Person>{
      for (final p in lib.people)
        if (p.world == b.world)
          for (final n in p.allNames) n: p
    };
    final reach = lib.people.where((p) => p.world == b.world).toList();
    for (final n in list) {
      final p = Person(
        id: newId('p'),
        world: b.world,
        name: n.name,
        aliases: [...n.alsoCalled],
        kind: n.kind,
        bookId: b.id,
        chapter: n.chapter,
      );
      lib.people.add(p);
      added.add(p);
      byName[n.name] = p;
      for (final a in n.alsoCalled) {
        byName.putIfAbsent(a, () => p);
      }
    }
    for (final n in list) {
      final me = byName[n.name]!;
      final others = n.with_.entries.where((e) => byName[e.key] != null).toList()
        ..sort((x, y) => y.value.compareTo(x.value));
      // The few they're most often seen with, not everyone in the room.
      for (final o in others.take(3)) {
        final p = byName[o.key]!;
        if (o.value < 2 && reach.length + list.length > 14) continue;
        if (identical(p, me) || tieBetween(me.id, p.id) != null) continue;
        if (me.kind == Kind.place && p.kind == Kind.place) continue;
        lib.ties.add(Tie(id: newId('t'), a: me.id, b: p.id, states: [
          TieState(bookId: b.id, chapter: n.chapter > p.chapter || p.bookId != b.id ? n.chapter : p.chapter,
              type: TieType.met, label: 'seen with')
        ]));
      }
    }
    arrange(b, save: false);
    _changed();
    return added;
  }

  // -------------------------------------------------------------- people

  Person? named(Book b, String name) {
    final l = name.trim().toLowerCase();
    return lib.people
        .where((p) => p.world == b.world && p.allNames.any((n) => n.toLowerCase() == l))
        .firstOrNull;
  }

  Person addPerson(Book b, String name,
      {Kind kind = Kind.person, String about = '', String group = '', int? chapter, Map<String, int>? look}) {
    final ch = chapter ?? b.now;
    if (ch > b.chapter) setChapter(b, ch);
    final p = Person(
      id: newId('p'),
      world: b.world,
      name: tidyName(name),
      kind: kind,
      about: about.trim(),
      group: group.trim(),
      bookId: b.id,
      chapter: ch,
      look: look,
    );
    lib.people.add(p);
    _changed();
    return p;
  }

  /// Puts a whole list on the map: into [into], or a new book. Whoever is
  /// here already stays as they are, so bringing a list in twice is harmless.
  ({Book book, int people, int ties}) addCastList(CastList l, {Book? into, String? title, int? chapter}) => asOne(() {
        final b = into ??
            addBook(
              title: title ?? l.title,
              author: l.author,
              chapters: l.chapters == null ? null : max(l.chapters!, l.lastChapter),
              chapter: chapter ?? l.lastChapter,
            );
        if (into != null && l.chapters != null && (b.chapters ?? 0) < l.chapters!) b.chapters = l.chapters;
        final mine = <String, Person>{
          for (final p in lib.people)
            if (p.world == b.world)
              for (final n in p.allNames) n.toLowerCase(): p
        };
        final start = DateTime.now();
        var people = 0, ties = 0;
        for (final x in l.people) {
          if (mine.containsKey(x.name.toLowerCase())) continue;
          final p = Person(
            id: newId('p'),
            world: b.world,
            name: x.name,
            about: x.about,
            group: x.group,
            bookId: b.id,
            // Nothing said about when: they've been there from the start.
            chapter: x.chapter ?? 1,
            metAt: start.add(Duration(milliseconds: people)),
          );
          lib.people.add(p);
          mine[x.name.toLowerCase()] = p;
          people++;
        }
        final said = <Tie>{};
        for (final t in l.ties) {
          final a = mine[t.a.toLowerCase()], c = mine[t.b.toLowerCase()];
          if (a == null || c == null || a.id == c.id) continue;
          // They can't be connected before you've met them both.
          final ch = max(1, max(a.bookId == b.id ? a.chapter : 1, c.bookId == b.id ? c.chapter : 1));
          final how = t.label.isEmpty ? defaultLabel(TieType.met) : t.label;
          final had = tieBetween(a.id, c.id);
          if (had == null) {
            final made = Tie(id: newId('t'), a: a.id, b: c.id, states: [TieState(bookId: b.id, chapter: ch, type: tieTypeFor(how), label: how)]);
            lib.ties.add(made);
            said.add(made);
            ties++;
          } else if (said.contains(had)) {
            // A second thing about the same two people is kept as a note.
            lib.notes.add(Note(id: newId('n'), bookId: b.id, chapter: ch, text: '${tieSentence(how, a.name, c.name)}.', people: [a.id, c.id]));
          }
        }
        arrange(b, save: false);
        _changed();
        return (book: b, people: people, ties: ties);
      });

  void updatePerson(Person p, void Function(Person) edit) {
    final g = p.group;
    edit(p);
    p.editedAt = DateTime.now();
    if (g != p.group && !p.pinned) {
      final b = lib.book(p.bookId);
      p.x = p.y = null;
      if (b != null) arrange(b, save: false);
    }
    _changed();
  }

  /// Rename a group everywhere, or empty the name to break it up.
  void renameGroup(Book b, String from, String to) {
    for (final p in lib.people) {
      if (p.world == b.world && p.group == from) {
        p.group = to.trim();
        p.editedAt = DateTime.now();
      }
    }
    _changed();
  }

  void move(Person p, double x, double y) {
    _remember();
    p
      ..x = x
      ..y = y
      ..pinned = true
      ..editedAt = DateTime.now();
    _changed();
  }

  /// Lets go of everyone and lays the map out afresh.
  void tidy(Book b) {
    _remember();
    for (final p in lib.people) {
      if (p.world != b.world) continue;
      p
        ..pinned = false
        ..x = null
        ..y = null;
    }
    arrange(b);
  }

  void deletePerson(Person p) {
    _remember();
    final now = DateTime.now();
    lib.people.remove(p);
    lib.deleted[p.id] = now;
    lib.ties.removeWhere((t) {
      if (!t.touches(p.id)) return false;
      lib.deleted[t.id] = now;
      return true;
    });
    for (final n in [...lib.notes]) {
      if (!n.people.remove(p.id)) continue;
      if (n.people.isEmpty) {
        lib.notes.remove(n);
        lib.deleted[n.id] = now;
      }
    }
    _changed();
  }

  /// "Lizzy" and "Elizabeth" turned out to be one person.
  void merge(Person keep, Person other) {
    _remember();
    for (final n in other.allNames) {
      if (!keep.allNames.any((k) => k.toLowerCase() == n.toLowerCase())) keep.aliases.add(n);
    }
    if (keep.about.isEmpty) {
      keep.about = other.about;
    } else if (other.about.isNotEmpty && !keep.about.contains(other.about)) {
      keep.about = '${keep.about}. ${other.about}';
    }
    if (keep.group.isEmpty) keep.group = other.group;
    if (keep.bookId == other.bookId && other.chapter < keep.chapter) keep.chapter = other.chapter;
    if (keep.diedBook == null) {
      keep.diedBook = other.diedBook;
      keep.diedChapter = other.diedChapter;
    }
    for (final t in [...lib.ties]) {
      if (!t.touches(other.id)) continue;
      final third = t.other(other.id);
      final mine = tieBetween(keep.id, third);
      if (third == keep.id) {
        lib.ties.remove(t);
      } else if (mine != null) {
        // Both knew them: keep the more telling tie.
        if (mine.states.last.type == TieType.met && t.states.last.type != TieType.met) {
          lib.ties.remove(mine);
          if (t.a == other.id) t.a = keep.id;
          if (t.b == other.id) t.b = keep.id;
        } else {
          lib.ties.remove(t);
        }
      } else {
        if (t.a == other.id) t.a = keep.id;
        if (t.b == other.id) t.b = keep.id;
        t.editedAt = DateTime.now();
      }
    }
    for (final n in lib.notes) {
      if (n.people.remove(other.id) && !n.people.contains(keep.id)) n.people.add(keep.id);
    }
    lib.people.remove(other);
    lib.deleted[other.id] = DateTime.now();
    keep.editedAt = DateTime.now();
    _changed();
  }

  // ---------------------------------------------------------------- ties

  Tie? tieBetween(String a, String b) => lib.ties.where((t) => t.joins(a, b)).firstOrNull;

  /// Connects two people, or changes how they're connected from [chapter] on.
  Tie connect(Book b, Person from, Person to, TieType type, String label, {int? chapter, bool replace = false}) {
    final ch = chapter ?? b.now;
    var t = tieBetween(from.id, to.id);
    final state = TieState(bookId: b.id, chapter: ch, type: type, label: label.trim());
    if (t == null) {
      t = Tie(id: newId('t'), a: from.id, b: to.id, states: [state]);
      lib.ties.add(t);
    } else {
      if (t.a != from.id) {
        // Earlier states are worded from the other side: turn them round.
        for (final s in t.states) {
          if (isPhrase(s.label)) continue;
          s.label = switch (s.label) {
            'sister' || 'brother' => 'sibling',
            'mother' || 'father' || 'parent' => 'child',
            'son' || 'daughter' || 'child' => 'parent',
            _ => s.label,
          };
        }
        final x = t.a;
        t.a = t.b;
        t.b = x;
      }
      if (replace || (t.states.last.bookId == b.id && t.states.last.chapter == ch)) t.states.removeLast();
      t.states.add(state);
      t.editedAt = DateTime.now();
    }
    _changed();
    return t;
  }

  void deleteTie(Tie t) {
    _remember();
    lib.ties.remove(t);
    lib.deleted[t.id] = DateTime.now();
    _changed();
  }

  // --------------------------------------------------------------- notes

  Reading read(Book b, String text, {String? subject, String? subjectId}) => understand(
      text, lib.people.where((p) => p.world == b.world),
      subject: subject, subjectId: subjectId);

  /// Saves what was understood: new people, their ties, who died, and the
  /// line itself. Returns everyone involved.
  List<Person> saveReading(Book b, Reading r,
      {String? note, int? chapter, Person? subject, Set<Who> skip = const {}, Set<FoundTie> skipTies = const {}}) {
    final ch = chapter ?? b.now;
    _remember();
    if (ch > b.chapter) setChapter(b, ch);
    final made = <Who, Person>{};
    final aliasOnly = {for (final a in r.aliases) a.name.toLowerCase()};
    for (var i = 0; i < r.people.length; i++) {
      final w = r.people[i];
      if (skip.contains(w)) continue;
      Person? p = w.id != null ? lib.person(w.id) : named(b, w.name);
      if (i == 0 && subject != null) p = subject;
      if (p == null) {
        if (aliasOnly.contains(w.name.toLowerCase())) continue;
        p = Person(id: newId('p'), world: b.world, name: w.name, kind: w.kind, bookId: b.id, chapter: ch);
        lib.people.add(p);
      }
      made[w] = p;
      if (w.group != null && p.group.isEmpty) p.group = w.group!;
      if (w.died && p.diedBook == null) {
        p.diedBook = b.id;
        p.diedChapter = ch;
      }
      p.editedAt = DateTime.now();
    }
    for (final a in r.aliases) {
      final p = made[a.who];
      if (p != null && !p.allNames.any((n) => n.toLowerCase() == a.name.toLowerCase())) p.aliases.add(a.name);
    }
    for (final t in r.ties) {
      final x = made[t.a], y = made[t.b];
      if (x == null || y == null || identical(x, y) || skipTies.contains(t)) continue;
      final old = tieBetween(x.id, y.id);
      // "Vin tells Kelsier" doesn't undo "Kelsier taught Vin".
      if (old != null && t.type == TieType.met) continue;
      connect(b, x, y, t.type, t.label, chapter: ch);
    }
    final everyone = made.values.toSet().toList();
    if (note != null && note.trim().isNotEmpty) {
      lib.notes.add(Note(
          id: newId('n'),
          bookId: b.id,
          chapter: ch,
          text: note.trim().replaceAll(RegExp(r'@(?=\w)'), ''),
          people: [for (final p in everyone) p.id]));
    }
    arrange(b, save: false);
    _changed();
    return everyone;
  }

  void updateNote(Note n, String text, {int? chapter}) {
    final b = lib.book(n.bookId);
    n.text = text.trim();
    n.chapter = chapter ?? n.chapter;
    if (b != null) {
      final ids = {for (final w in read(b, text).people) if (w.id != null) w.id!};
      if (ids.isNotEmpty) n.people = ids.toList();
    }
    n.editedAt = DateTime.now();
    _changed();
  }

  void deleteNote(Note n) {
    _remember();
    lib.notes.remove(n);
    lib.deleted[n.id] = DateTime.now();
    _changed();
  }

  // -------------------------------------------------------------- layout

  /// Finds a place for anyone who doesn't have one yet.
  void arrange(Book b, {bool save = true}) {
    final people = lib.people.where((p) => p.world == b.world).toList();
    final all = Cast(lib, b);
    final spots = [
      for (final p in people)
        Spot(p.id, p.x ?? 0, p.y ?? 0,
            fixed: p.pinned, group: p.group, size: all.weight(p), placed: p.x != null && p.y != null)
    ];
    final pulls = [for (final t in lib.ties) (a: t.a, b: t.b, type: t.states.last.type)];
    final free = !spots.any((s) => s.fixed);
    final fresh = spots.where((s) => !s.placed).length;
    final was = [for (final s in spots) (s.x, s.y, s.placed)];
    settle(spots, pulls);
    // A whole crowd at once, or a new group whose people stood all over the
    // map: lay it out again, keeping people about where they were.
    if (free && spots.length > 3 && (fresh * 2 > spots.length || trespass(spots))) {
      for (var i = 0; i < spots.length; i++) {
        spots[i]
          ..x = was[i].$1
          ..y = was[i].$2
          ..placed = was[i].$3;
      }
      patchwork(spots, pulls, stay: fresh == spots.length ? 0 : .3);
    }
    for (final s in spots) {
      final p = lib.person(s.id)!;
      p.x = s.x;
      p.y = s.y;
    }
    if (save) _changed();
  }

  // ------------------------------------------------------------ settings

  void updateSettings(void Function(Settings) edit) {
    edit(lib.settings);
    _changed();
  }

  // -------------------------------------------------------------- backup

  /// Merges a backup in. The newer edit of anything wins, and things deleted
  /// here stay deleted. Returns how many things changed.
  int importJson(String text) {
    final raw = (jsonDecode(text) as Map).cast<String, Object?>();
    if (raw['app'] != 'syl') throw const FormatException('Not a SYL backup');
    final inc = Library.fromJson(raw);
    if (needsMigration(raw)) migrate(inc);
    _remember();
    var changed = 0;
    for (final d in inc.deleted.entries) {
      final mine = lib.deleted[d.key];
      if (mine == null || d.value.isAfter(mine)) lib.deleted[d.key] = d.value;
    }
    void mergeList<T>(List<T> mine, List<T> theirs, String Function(T) id, DateTime Function(T) at) {
      for (final x in theirs) {
        final d = lib.deleted[id(x)];
        if (d != null && !at(x).isAfter(d)) continue;
        final i = mine.indexWhere((m) => id(m) == id(x));
        if (i < 0) {
          mine.add(x);
          changed++;
        } else if (at(x).isAfter(at(mine[i]))) {
          mine[i] = x;
          changed++;
        }
      }
      mine.removeWhere((x) {
        final d = lib.deleted[id(x)];
        return d != null && !at(x).isAfter(d);
      });
    }

    final had = {for (final b in lib.books) b.id: b.hasText};
    mergeList(lib.books, inc.books, (b) => b.id, (b) => b.editedAt);
    for (final b in lib.books) {
      // A backup doesn't carry the book's text.
      if (b.textAsset == null) b.hasText = had[b.id] ?? false;
    }
    mergeList(lib.people, inc.people, (p) => p.id, (p) => p.editedAt);
    mergeList(lib.ties, inc.ties, (t) => t.id, (t) => t.editedAt);
    mergeList(lib.notes, inc.notes, (n) => n.id, (n) => n.editedAt);
    final seen = {for (final e in lib.events) '${e.bookId}|${e.at.toIso8601String()}'};
    for (final e in inc.events) {
      if (seen.add('${e.bookId}|${e.at.toIso8601String()}')) {
        lib.events.add(e);
        changed++;
      }
    }
    final ids = {for (final p in lib.people) p.id};
    lib.ties.removeWhere((t) => !ids.contains(t.a) || !ids.contains(t.b));
    lib.notes.removeWhere((n) => lib.book(n.bookId) == null);
    for (final b in lib.books) {
      arrange(b, save: false);
    }
    _changed();
    return changed;
  }
}

BookIndex _buildIndex((Uint8List, String) a) => BookIndex.build(readBook(a.$1, a.$2));

/// Reads and indexes a picked file away from the screen's thread.
Future<(BookText, BookIndex)> openBookFile(Uint8List bytes, String name) => compute(_open, (bytes, name));
(BookText, BookIndex) _open((Uint8List, String) a) {
  final t = readBook(a.$1, a.$2);
  return (BookText(title: t.title, author: t.author, chapters: [for (final _ in t.chapters) '']), BookIndex.build(t));
}
