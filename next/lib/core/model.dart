// The whole SYL data model.
//
// One idea holds it together: everything you write is a Note, pinned to a
// place in a book (book + chapter). The Codex (people, places, things) is not
// typed in separately. It is built from the names your notes mention, so a
// single line like "Strider turns out to be Aragorn" files itself under both.
//
// The spoiler shield is then one comparison: a note's Place against the
// Ribbon (where you are). See shield.dart.

import 'dart:math';

enum BookStatus { reading, upNext, finished }

enum EntryKind { person, place, thing, idea }

extension EntryKindText on EntryKind {
  String get label => switch (this) {
        EntryKind.person => 'Person',
        EntryKind.place => 'Place',
        EntryKind.thing => 'Thing',
        EntryKind.idea => 'Idea',
      };
  String get plural => switch (this) {
        EntryKind.person => 'People',
        EntryKind.place => 'Places',
        EntryKind.thing => 'Things',
        EntryKind.idea => 'Ideas',
      };
}

final _rand = Random();

String newId(String prefix) {
  final t = DateTime.now().microsecondsSinceEpoch.toRadixString(36);
  final r = _rand.nextInt(1 << 30).toRadixString(36);
  return '${prefix}_$t$r';
}

T _enumByName<T extends Enum>(List<T> values, Object? name, T fallback) {
  for (final v in values) {
    if (v.name == name) return v;
  }
  return fallback;
}

DateTime? _date(Object? v) => v is String ? DateTime.tryParse(v) : null;

class Book {
  Book({
    required this.id,
    required this.title,
    this.author = '',
    this.chapters,
    this.series,
    this.seriesIndex = 1,
    this.status = BookStatus.reading,
    this.ribbon = 0,
    this.coverUrl,
    this.rating,
    this.startedAt,
    this.finishedAt,
    this.lastOpenedAt,
    DateTime? addedAt,
  }) : addedAt = addedAt ?? DateTime.now();

  final String id;
  String title;
  String author;

  /// Chapter count, if known. Null means "we don't know yet".
  int? chapters;

  /// Books in the same series share one Codex, and the shield knows their
  /// order, so a reread of book 1 can't show notes from book 2.
  String? series;
  int seriesIndex;

  BookStatus status;

  /// The ribbon: the last chapter you have read. 0 = not started.
  int ribbon;

  String? coverUrl;
  int? rating; // 1..5
  DateTime? startedAt;
  DateTime? finishedAt;
  DateTime? lastOpenedAt;
  DateTime addedAt;

  /// The Codex this book writes into.
  String get world {
    final s = series?.trim().toLowerCase();
    return (s == null || s.isEmpty) ? 'book:$id' : 'series:$s';
  }

  bool get isFinished => status == BookStatus.finished;

  double get progress {
    if (isFinished) return 1;
    final c = chapters;
    if (c == null || c <= 0) return 0;
    return (ribbon / c).clamp(0, 1).toDouble();
  }

  Map<String, Object?> toJson() => {
        'id': id,
        'title': title,
        'author': author,
        'chapters': chapters,
        'series': series,
        'series_index': seriesIndex,
        'status': status.name,
        'ribbon': ribbon,
        'cover_url': coverUrl,
        'rating': rating,
        'started_at': startedAt?.toIso8601String(),
        'finished_at': finishedAt?.toIso8601String(),
        'last_opened_at': lastOpenedAt?.toIso8601String(),
        'added_at': addedAt.toIso8601String(),
      };

  factory Book.fromJson(Map<String, Object?> j) => Book(
        id: j['id'] as String,
        title: (j['title'] as String?) ?? 'Untitled',
        author: (j['author'] as String?) ?? '',
        chapters: (j['chapters'] as num?)?.toInt(),
        series: j['series'] as String?,
        seriesIndex: (j['series_index'] as num?)?.toInt() ?? 1,
        status: _enumByName(BookStatus.values, j['status'], BookStatus.reading),
        ribbon: (j['ribbon'] as num?)?.toInt() ?? 0,
        coverUrl: j['cover_url'] as String?,
        rating: (j['rating'] as num?)?.toInt(),
        startedAt: _date(j['started_at']),
        finishedAt: _date(j['finished_at']),
        lastOpenedAt: _date(j['last_opened_at']),
        addedAt: _date(j['added_at']),
      );
}

class Note {
  Note({
    required this.id,
    required this.bookId,
    required this.chapter,
    required this.text,
    DateTime? createdAt,
    DateTime? editedAt,
  })  : createdAt = createdAt ?? DateTime.now(),
        editedAt = editedAt ?? createdAt ?? DateTime.now();

  final String id;
  String bookId;
  int chapter;
  String text;
  final DateTime createdAt;
  DateTime editedAt;

  Map<String, Object?> toJson() => {
        'id': id,
        'book_id': bookId,
        'chapter': chapter,
        'text': text,
        'created_at': createdAt.toIso8601String(),
        'edited_at': editedAt.toIso8601String(),
      };

  factory Note.fromJson(Map<String, Object?> j) => Note(
        id: j['id'] as String,
        bookId: j['book_id'] as String,
        chapter: (j['chapter'] as num?)?.toInt() ?? 1,
        text: (j['text'] as String?) ?? '',
        createdAt: _date(j['created_at']),
        editedAt: _date(j['edited_at']),
      );
}

class Entry {
  Entry({
    required this.id,
    required this.world,
    required this.name,
    this.kind = EntryKind.person,
    List<String>? aliases,
    required this.bookId,
    required this.chapter,
    this.pinnedNoteId,
    DateTime? editedAt,
  })  : aliases = aliases ?? [],
        editedAt = editedAt ?? DateTime.now();

  final String id;
  final String world;
  String name;
  EntryKind kind;
  List<String> aliases;

  /// Where the entry was first written down. An entry is hidden while this
  /// place is past the ribbon and no visible note mentions it.
  String bookId;
  int chapter;

  /// The note you chose as "who is this, in a line".
  String? pinnedNoteId;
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
        'book_id': bookId,
        'chapter': chapter,
        'pinned_note_id': pinnedNoteId,
        'edited_at': editedAt.toIso8601String(),
      };

  factory Entry.fromJson(Map<String, Object?> j) => Entry(
        id: j['id'] as String,
        world: j['world'] as String,
        name: (j['name'] as String?) ?? '?',
        kind: _enumByName(EntryKind.values, j['kind'], EntryKind.person),
        aliases: [
          for (final a in (j['aliases'] as List?) ?? const [])
            if (a is String && a.trim().isNotEmpty) a
        ],
        bookId: (j['book_id'] as String?) ?? '',
        chapter: (j['chapter'] as num?)?.toInt() ?? 1,
        pinnedNoteId: j['pinned_note_id'] as String?,
        editedAt: _date(j['edited_at']),
      );
}

/// Written each time the ribbon moves forward. The reading log, nights read
/// and the year page all come from these, so there is no separate logging.
class ReadEvent {
  ReadEvent({
    required this.bookId,
    required this.from,
    required this.to,
    DateTime? at,
  }) : at = at ?? DateTime.now();

  final String bookId;
  final int from;
  final int to;
  final DateTime at;

  int get chapters => max(0, to - from);

  Map<String, Object?> toJson() => {
        'book_id': bookId,
        'from': from,
        'to': to,
        'at': at.toIso8601String(),
      };

  factory ReadEvent.fromJson(Map<String, Object?> j) => ReadEvent(
        bookId: j['book_id'] as String,
        from: (j['from'] as num?)?.toInt() ?? 0,
        to: (j['to'] as num?)?.toInt() ?? 0,
        at: _date(j['at']),
      );
}

enum ThemeChoice { system, ink, paper }

class Settings {
  Settings({
    this.theme = ThemeChoice.system,
    this.yearGoal = 12,
    this.aiEnabled = false,
    this.aiUrl = '',
    this.aiKey = '',
    this.aiModel = '',
  });

  ThemeChoice theme;
  int yearGoal;

  /// AI is off unless you switch it on and give it an endpoint. SYL is
  /// complete without it.
  bool aiEnabled;
  String aiUrl;
  String aiKey;
  String aiModel;

  bool get aiReady => aiEnabled && aiUrl.trim().isNotEmpty;

  Map<String, Object?> toJson() => {
        'theme': theme.name,
        'year_goal': yearGoal,
        'ai_enabled': aiEnabled,
        'ai_url': aiUrl,
        // The key stays on this device: it is never written into a backup.
        'ai_model': aiModel,
      };

  factory Settings.fromJson(Map<String, Object?> j, {String key = ''}) =>
      Settings(
        theme: _enumByName(ThemeChoice.values, j['theme'], ThemeChoice.system),
        yearGoal: (j['year_goal'] as num?)?.toInt() ?? 12,
        aiEnabled: j['ai_enabled'] == true,
        aiUrl: (j['ai_url'] as String?) ?? '',
        aiKey: key,
        aiModel: (j['ai_model'] as String?) ?? '',
      );
}

/// Everything, as one document. One file is easy to back up, easy to merge,
/// and fast enough for tens of thousands of notes.
class Library {
  Library({
    List<Book>? books,
    List<Note>? notes,
    List<Entry>? entries,
    List<ReadEvent>? events,
    Map<String, DateTime>? deleted,
    Settings? settings,
  })  : books = books ?? [],
        notes = notes ?? [],
        entries = entries ?? [],
        events = events ?? [],
        deleted = deleted ?? {},
        settings = settings ?? Settings();

  static const schema = 1;

  final List<Book> books;
  final List<Note> notes;
  final List<Entry> entries;
  final List<ReadEvent> events;

  /// id -> when it was deleted, so importing an older backup can't bring a
  /// deleted note back.
  final Map<String, DateTime> deleted;
  Settings settings;

  Book? book(String id) {
    for (final b in books) {
      if (b.id == id) return b;
    }
    return null;
  }

  Entry? entry(String id) {
    for (final e in entries) {
      if (e.id == id) return e;
    }
    return null;
  }

  Note? note(String id) {
    for (final n in notes) {
      if (n.id == id) return n;
    }
    return null;
  }

  Map<String, Object?> toJson() => {
        'app': 'syl',
        'schema': schema,
        'saved_at': DateTime.now().toIso8601String(),
        'settings': settings.toJson(),
        'books': [for (final b in books) b.toJson()],
        'notes': [for (final n in notes) n.toJson()],
        'entries': [for (final e in entries) e.toJson()],
        'events': [for (final e in events) e.toJson()],
        'deleted': {
          for (final d in deleted.entries) d.key: d.value.toIso8601String()
        },
      };

  factory Library.fromJson(Map<String, Object?> j, {String aiKey = ''}) {
    List<Map<String, Object?>> list(String k) => [
          for (final x in (j[k] as List?) ?? const [])
            if (x is Map) x.cast<String, Object?>()
        ];
    return Library(
      settings: Settings.fromJson(
          ((j['settings'] as Map?) ?? const {}).cast<String, Object?>(),
          key: aiKey),
      books: list('books').map(Book.fromJson).toList(),
      notes: list('notes').map(Note.fromJson).toList(),
      entries: list('entries').map(Entry.fromJson).toList(),
      events: list('events').map(ReadEvent.fromJson).toList(),
      deleted: {
        for (final d in ((j['deleted'] as Map?) ?? const {}).entries)
          if (d.value is String && DateTime.tryParse(d.value as String) != null)
            d.key as String: DateTime.parse(d.value as String)
      },
    );
  }
}
