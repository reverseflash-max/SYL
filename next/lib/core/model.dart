// The SYL data model: books, the people in them, and the ties between them.
//
// Everything carries the chapter it happened in, so the map can be drawn as
// it stood at any point in the book. A tie is a history ("her master" from
// chapter 2, "her enemy" from chapter 20), because in a good book the
// interesting thing about a relationship is that it changes.

import 'dart:math';

enum BookStatus { reading, upNext, finished }

enum Kind { person, place, thing }

enum TieType { family, love, friend, serves, enemy, met }

final _rand = Random();

String newId(String prefix) {
  final t = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final r = _rand.nextInt(1 << 30).toRadixString(36);
  return '${prefix}_$t$r';
}

T enumByName<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;
int? _int(Object? v) => v is num ? v.toInt() : null;
double? _dbl(Object? v) => v is num ? v.toDouble() : null;

class Book {
  Book({
    required this.id,
    required this.title,
    this.author = '',
    this.chapters,
    this.series,
    this.seriesIndex = 1,
    this.status = BookStatus.reading,
    this.chapter = 0,
    this.hue = 0,
    this.hasText = false,
    this.textAsset,
    this.sample = false,
    this.coverId,
    List<String>? chapterNames,
    this.rating,
    this.finishedAt,
    this.lastOpenedAt,
    DateTime? addedAt,
    DateTime? editedAt,
  })  : chapterNames = chapterNames ?? [],
        addedAt = addedAt ?? DateTime.now(),
        editedAt = editedAt ?? addedAt ?? DateTime.now();

  final String id;
  String title;
  String author;

  /// Chapter count, if known.
  int? chapters;

  /// Books in one series share one cast.
  String? series;
  int seriesIndex;
  BookStatus status;

  /// The last chapter you've read. 0 = not started.
  int chapter;

  /// Which paper the book is printed on (see ui/theme.dart).
  int hue;

  /// True when the book's own text was added, so SYL can read along.
  bool hasText;

  /// A bundled text (the Pride and Prejudice sample).
  String? textAsset;
  bool sample;

  /// The cover's number at Open Library. The picture itself is a file beside
  /// the library.
  int? coverId;

  /// What the chapters are called, if known. An empty name has only a number.
  List<String> chapterNames;
  int? rating;
  DateTime? finishedAt;
  DateTime? lastOpenedAt;
  DateTime addedAt;
  DateTime editedAt;

  /// The cast this book writes into.
  String get world {
    final s = series?.trim().toLowerCase();
    return (s == null || s.isEmpty) ? 'book:$id' : 'series:$s';
  }

  bool get isFinished => status == BookStatus.finished;

  /// What a chapter is called, but only once you've got to it.
  String chapterName(int n) => n <= chapter + 1 && n >= 1 && n <= chapterNames.length ? chapterNames[n - 1] : '';

  /// The chapter new things are pinned to.
  int get now => chapter < 1 ? 1 : chapter;

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'author': author,
        'chapters': chapters,
        'series': series,
        'series_index': seriesIndex,
        'status': status.name,
        'chapter': chapter,
        'hue': hue,
        'has_text': hasText,
        'text_asset': textAsset,
        'sample': sample,
        'cover_id': coverId,
        'chapter_names': chapterNames,
        'rating': rating,
        'finished_at': finishedAt?.toIso8601String(),
        'last_opened_at': lastOpenedAt?.toIso8601String(),
        'added_at': addedAt.toIso8601String(),
        'edited_at': editedAt.toIso8601String(),
      };

  factory Book.fromJson(Map<String, Object?> j) => Book(
        id: j['id'] as String,
        title: (j['title'] as String?) ?? 'Untitled',
        author: (j['author'] as String?) ?? '',
        chapters: _int(j['chapters']),
        series: j['series'] as String?,
        seriesIndex: _int(j['series_index']) ?? 1,
        status: enumByName(BookStatus.values, j['status'], BookStatus.reading),
        // "ribbon" is what SYL 2's first version called it.
        chapter: _int(j['chapter']) ?? _int(j['ribbon']) ?? 0,
        hue: _int(j['hue']) ?? (j['id'] as String).codeUnits.fold(0, (a, b) => a + b),
        hasText: j['has_text'] == true,
        textAsset: j['text_asset'] as String?,
        sample: j['sample'] == true,
        coverId: _int(j['cover_id']),
        chapterNames: [for (final c in (j['chapter_names'] as List?) ?? const []) '$c'],
        rating: _int(j['rating']),
        finishedAt: _date(j['finished_at']),
        lastOpenedAt: _date(j['last_opened_at']),
        addedAt: _date(j['added_at']),
        editedAt: _date(j['edited_at']),
      );
}

/// Someone (or somewhere, or something) on the map.
class Person {
  Person({
    required this.id,
    required this.world,
    required this.name,
    this.kind = Kind.person,
    List<String>? aliases,
    this.about = '',
    this.group = '',
    required this.bookId,
    required this.chapter,
    this.diedBook,
    this.diedChapter,
    Map<String, int>? look,
    this.x,
    this.y,
    this.pinned = false,
    DateTime? metAt,
    DateTime? editedAt,
  })  : aliases = aliases ?? [],
        metAt = metAt ?? editedAt ?? DateTime.now(),
        look = look ?? {},
        editedAt = editedAt ?? DateTime.now();

  final String id;
  String world;
  String name;
  Kind kind;
  List<String> aliases;

  /// Who they are, in the reader's words. Also what their portrait is drawn
  /// from: "old wizard with a grey beard" gets exactly that.
  String about;

  /// House, crew, family, side. Groups share a patch of the map.
  String group;
  String bookId;
  int chapter;
  String? diedBook;
  int? diedChapter;

  /// Parts of the portrait picked by hand. Everything else comes from the
  /// words. See looks.dart.
  Map<String, int> look;

  /// Where they stand on the map. Kept, so the map stays where you left it.
  double? x, y;

  /// The evening they were put on the map, for the year's group photo.
  DateTime metAt;

  /// Dragged by hand: never moved again by the layout.
  bool pinned;
  DateTime editedAt;

  Iterable<String> get allNames sync* {
    yield name;
    yield* aliases;
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'world': world,
        'name': name,
        'kind': kind.name,
        'aliases': aliases,
        'about': about,
        'group': group,
        'book_id': bookId,
        'chapter': chapter,
        'died_book': diedBook,
        'died_chapter': diedChapter,
        'look': look,
        'x': x,
        'y': y,
        'pinned': pinned,
        'met_at': metAt.toIso8601String(),
        'edited_at': editedAt.toIso8601String(),
      };

  factory Person.fromJson(Map<String, Object?> j) => Person(
        id: j['id'] as String,
        world: j['world'] as String,
        name: (j['name'] as String?) ?? '?',
        kind: j['kind'] == 'idea'
            ? Kind.thing
            : enumByName(Kind.values, j['kind'], Kind.person),
        aliases: [
          for (final a in (j['aliases'] as List?) ?? const [])
            if (a is String && a.trim().isNotEmpty) a
        ],
        about: (j['about'] as String?) ?? '',
        group: (j['group'] as String?) ?? '',
        bookId: (j['book_id'] as String?) ?? '',
        chapter: _int(j['chapter']) ?? 1,
        diedBook: j['died_book'] as String?,
        diedChapter: _int(j['died_chapter']),
        look: {
          for (final e in ((j['look'] as Map?) ?? const {}).entries)
            if (e.value is num) e.key as String: (e.value as num).toInt()
        },
        x: _dbl(j['x']),
        y: _dbl(j['y']),
        pinned: j['pinned'] == true,
        metAt: _date(j['met_at']),
        editedAt: _date(j['edited_at']),
      );
}

/// What a tie was, from one chapter on.
class TieState {
  TieState({
    required this.bookId,
    required this.chapter,
    required this.type,
    this.label = '',
  });
  String bookId;
  int chapter;
  TieType type;

  /// Read as "a is b's [label]" (sister, apprentice) or, for a verb, as
  /// "a [label] b" (hates, betrayed).
  String label;

  Map<String, Object?> toJson() => {
        'book_id': bookId,
        'chapter': chapter,
        'type': type.name,
        'label': label,
      };

  factory TieState.fromJson(Map<String, Object?> j) => TieState(
        bookId: (j['book_id'] as String?) ?? '',
        chapter: _int(j['chapter']) ?? 1,
        type: enumByName(TieType.values, j['type'], TieType.met),
        label: (j['label'] as String?) ?? '',
      );
}

class Tie {
  Tie({
    required this.id,
    required this.a,
    required this.b,
    required this.states,
    DateTime? editedAt,
  }) : editedAt = editedAt ?? DateTime.now();

  final String id;
  String a, b;

  /// In story order, oldest first.
  List<TieState> states;
  DateTime editedAt;

  bool joins(String p, String q) => (a == p && b == q) || (a == q && b == p);
  bool touches(String p) => a == p || b == p;
  String other(String p) => a == p ? b : a;

  Map<String, Object?> toJson() => {
        'id': id,
        'a': a,
        'b': b,
        'states': [for (final s in states) s.toJson()],
        'edited_at': editedAt.toIso8601String(),
      };

  factory Tie.fromJson(Map<String, Object?> j) => Tie(
        id: j['id'] as String,
        a: j['a'] as String,
        b: j['b'] as String,
        states: [
          for (final s in (j['states'] as List?) ?? const [])
            if (s is Map) TieState.fromJson(s.cast<String, Object?>())
        ],
        editedAt: _date(j['edited_at']),
      );
}

/// Something that happened, in a line. Files itself under everyone it names.
class Note {
  Note({
    required this.id,
    required this.bookId,
    required this.chapter,
    required this.text,
    List<String>? people,
    DateTime? createdAt,
    DateTime? editedAt,
  })  : people = people ?? [],
        createdAt = createdAt ?? DateTime.now(),
        editedAt = editedAt ?? createdAt ?? DateTime.now();

  final String id;
  String bookId;
  int chapter;
  String text;
  List<String> people;
  final DateTime createdAt;
  DateTime editedAt;

  Map<String, Object?> toJson() => {
        'id': id,
        'book_id': bookId,
        'chapter': chapter,
        'text': text,
        'people': people,
        'created_at': createdAt.toIso8601String(),
        'edited_at': editedAt.toIso8601String(),
      };

  factory Note.fromJson(Map<String, Object?> j) => Note(
        id: j['id'] as String,
        bookId: j['book_id'] as String,
        chapter: _int(j['chapter']) ?? 1,
        text: (j['text'] as String?) ?? '',
        people: [
          for (final p in (j['people'] as List?) ?? const [])
            if (p is String) p
        ],
        createdAt: _date(j['created_at']),
        editedAt: _date(j['edited_at']),
      );
}

/// Written each time you move on a chapter. The year in
/// reading is counted from these, so there is nothing to log.
class ReadEvent {
  ReadEvent({required this.bookId, required this.from, required this.to, DateTime? at})
      : at = at ?? DateTime.now();
  final String bookId;
  final int from;
  final int to;
  final DateTime at;
  int get chapters => max(0, to - from);

  Map<String, Object?> toJson() =>
      {'book_id': bookId, 'from': from, 'to': to, 'at': at.toIso8601String()};

  factory ReadEvent.fromJson(Map<String, Object?> j) => ReadEvent(
        bookId: j['book_id'] as String,
        from: _int(j['from']) ?? 0,
        to: _int(j['to']) ?? 0,
        at: _date(j['at']),
      );
}

enum Dark { auto, always, never }

class Settings {
  Settings({
    this.dark = Dark.auto,
    this.samplesAdded = false,
    this.aiEnabled = false,
    this.aiUrl = '',
    this.aiKey = '',
    this.aiModel = '',
  });

  Dark dark;

  /// The sample books are put on the shelf once. Removing them is final.
  bool samplesAdded;

  /// Off unless you switch it on and point it at a server.
  bool aiEnabled;
  String aiUrl;
  String aiKey;
  String aiModel;

  bool get aiReady => aiEnabled && aiUrl.trim().isNotEmpty;

  Map<String, Object?> toJson() => {
        'dark': dark.name,
        'samples_added': samplesAdded,
        'ai_enabled': aiEnabled,
        'ai_url': aiUrl,
        // The key stays on this phone: it is never written into a backup.
        'ai_model': aiModel,
      };

  factory Settings.fromJson(Map<String, Object?> j, {String key = ''}) => Settings(
        dark: switch (j['theme']) {
          'ink' => Dark.always,
          'paper' => Dark.never,
          _ => enumByName(Dark.values, j['dark'], Dark.auto),
        },
        samplesAdded: j['samples_added'] == true,
        aiEnabled: j['ai_enabled'] == true,
        aiUrl: (j['ai_url'] as String?) ?? '',
        aiKey: key,
        aiModel: (j['ai_model'] as String?) ?? '',
      );
}

class Library {
  Library({
    List<Book>? books,
    List<Person>? people,
    List<Tie>? ties,
    List<Note>? notes,
    List<ReadEvent>? events,
    Map<String, DateTime>? deleted,
    Settings? settings,
  })  : books = books ?? [],
        people = people ?? [],
        ties = ties ?? [],
        notes = notes ?? [],
        events = events ?? [],
        deleted = deleted ?? {},
        settings = settings ?? Settings();

  static const schema = 3;

  final List<Book> books;
  final List<Person> people;
  final List<Tie> ties;
  final List<Note> notes;
  final List<ReadEvent> events;

  /// id -> when it was deleted, so importing an older backup can't bring a
  /// deleted thing back.
  final Map<String, DateTime> deleted;
  Settings settings;

  Book? book(String? id) => books.where((b) => b.id == id).firstOrNull;
  Person? person(String? id) => people.where((p) => p.id == id).firstOrNull;
  Tie? tie(String id) => ties.where((t) => t.id == id).firstOrNull;
  Note? note(String id) => notes.where((n) => n.id == id).firstOrNull;

  Map<String, Object?> toJson() => {
        'app': 'syl',
        'schema': schema,
        'saved_at': DateTime.now().toIso8601String(),
        'settings': settings.toJson(),
        'books': [for (final b in books) b.toJson()],
        'people': [for (final e in people) e.toJson()],
        'ties': [for (final t in ties) t.toJson()],
        'notes': [for (final n in notes) n.toJson()],
        'events': [for (final e in events) e.toJson()],
        'deleted': {for (final d in deleted.entries) d.key: d.value.toIso8601String()},
      };

  factory Library.fromJson(Map<String, Object?> j, {String aiKey = ''}) {
    List<Map<String, Object?>> list(String k) => [
          for (final x in (j[k] as List?) ?? const [])
            if (x is Map) x.cast<String, Object?>()
        ];
    return Library(
      settings: Settings.fromJson(((j['settings'] as Map?) ?? const {}).cast<String, Object?>(),
          key: aiKey),
      books: list('books').map(Book.fromJson).toList(),
      people: [...list('people'), ...list('entries')].map(Person.fromJson).toList(),
      ties: list('ties').map(Tie.fromJson).where((t) => t.states.isNotEmpty).toList(),
      notes: list('notes').map(Note.fromJson).toList(),
      events: list('events').map(ReadEvent.fromJson).toList(),
      deleted: {
        for (final d in ((j['deleted'] as Map?) ?? const {}).entries)
          if (d.value is String && DateTime.tryParse(d.value as String) != null)
            d.key as String: DateTime.parse(d.value as String)
      },
    );
  }
}
