// SYL data models. The JSON shape is shared with the Python tools
// (see syl_core.py in the project root): snake_case keys, schema_version 2.
//
// Parsing is deliberately forgiving: it also reads the older camelCase files
// the first version of this app wrote, so nothing silently disappears.

const int kSchemaVersion = 2;
const List<String> kEntityTypes = ['Character', 'Location', 'Item', 'Lore', 'Other'];

T? _pick<T>(Map<String, dynamic> j, List<String> keys) {
  for (final k in keys) {
    final v = j[k];
    if (v != null && v is T) return v;
  }
  return null;
}

String _str(Map<String, dynamic> j, List<String> keys, [String fallback = '']) {
  for (final k in keys) {
    final v = j[k];
    if (v != null) return v.toString();
  }
  return fallback;
}

/// "Chapter 3", "3", 3, null -> int
int parseChapter(Object? v, [int fallback = 1]) {
  if (v is int) return v;
  if (v is double) return v.toInt();
  if (v is String) {
    final m = RegExp(r'\d+').firstMatch(v);
    if (m != null) return int.parse(m.group(0)!);
  }
  return fallback;
}

String normalizeType(Object? v) {
  if (v is! String || v.trim().isEmpty) return 'Other';
  final s = v.trim().toLowerCase();
  for (final t in kEntityTypes) {
    if (s == t.toLowerCase() || s == '${t.toLowerCase()}s') return t;
  }
  if (s == 'place' || s == 'places') return 'Location';
  return 'Other';
}

String nowIso() {
  final n = DateTime.now();
  return DateTime(n.year, n.month, n.day, n.hour, n.minute, n.second).toIso8601String().split('.').first;
}

String slugify(String name) {
  final s = name
      .toLowerCase()
      .replaceAll(RegExp(r'[àáâãäå]'), 'a')
      .replaceAll(RegExp(r'[èéêë]'), 'e')
      .replaceAll(RegExp(r'[ìíîï]'), 'i')
      .replaceAll(RegExp(r'[òóôõö]'), 'o')
      .replaceAll(RegExp(r'[ùúûü]'), 'u')
      .replaceAll(RegExp(r'[ýÿ]'), 'y')
      .replaceAll('ç', 'c')
      .replaceAll('ñ', 'n')
      .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
      .replaceAll(RegExp(r'^-+|-+$'), '');
  return s.isEmpty ? 'entity' : s;
}

/// First words that don't identify anyone: "The One Ring" must not match every
/// "the", nor "Lord Ruler" every lord. Same list as syl_core.TITLE_WORDS.
const kTitleWords = {
  'the', 'lord', 'lady', 'king', 'queen', 'prince', 'princess', 'sir', 'ser', 'dame', 'master', 'mistress',
  'captain', 'commander', 'general', 'emperor', 'empress', 'duke', 'duchess', 'count', 'countess', 'baron',
  'father', 'mother', 'brother', 'sister', 'uncle', 'aunt', 'old', 'young', 'great', 'high', 'doctor',
  'mount', 'house', 'black', 'white', 'red', 'grey', 'green', 'blue',
};

bool isQid(String? v) => v != null && RegExp(r'^Q\d+$').hasMatch(v.trim());

class Fact {
  final String id;
  final String text;
  final int chapter;
  final String timestamp;
  final String source;

  const Fact({
    required this.id,
    required this.text,
    required this.chapter,
    required this.timestamp,
    this.source = 'user',
  });

  factory Fact.create(String text, int chapter) => Fact(
        id: 'f_${DateTime.now().microsecondsSinceEpoch.toRadixString(16)}',
        text: text.trim(),
        chapter: chapter,
        timestamp: nowIso(),
      );

  factory Fact.fromJson(Map<String, dynamic> j) => Fact(
        id: _str(j, ['id'], 'f_${j.hashCode.toRadixString(16)}'),
        text: _str(j, ['text']).trim(),
        chapter: parseChapter(j['chapter']),
        timestamp: _str(j, ['timestamp'], nowIso()).replaceFirst(' ', 'T'),
        source: _str(j, ['source'], 'user'),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'text': text,
        'chapter': chapter,
        'timestamp': timestamp,
        'source': source,
      };

  /// The same fact (same id, so a sync keeps the edit) with new words or chapter.
  Fact copyWith({String? text, int? chapter}) => Fact(
        id: id,
        text: text?.trim() ?? this.text,
        chapter: chapter ?? this.chapter,
        timestamp: timestamp,
        source: source,
      );
}

class Lore {
  final String description;
  final String biography;
  final List<String> tags;
  final String? generatedAt;
  final String? model;
  final int? spoilerLimitChapter;

  const Lore({
    this.description = '',
    this.biography = '',
    this.tags = const [],
    this.generatedAt,
    this.model,
    this.spoilerLimitChapter,
  });

  bool get isEmpty => biography.trim().isEmpty && description.trim().isEmpty;

  factory Lore.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const Lore();
    final rawTags = _pick<List>(j, ['lore_tags', 'loreTags']) ?? const [];
    return Lore(
      description: _str(j, ['description']),
      biography: _str(j, ['biography']),
      tags: rawTags.map((e) => e.toString()).toList(),
      generatedAt: _pick<String>(j, ['generated_at']),
      model: _pick<String>(j, ['model']),
      spoilerLimitChapter: j['spoiler_limit_chapter'] == null ? null : parseChapter(j['spoiler_limit_chapter']),
    );
  }

  Map<String, dynamic> toJson() => {
        'description': description,
        'biography': biography,
        'lore_tags': tags,
        'generated_at': generatedAt,
        'model': model,
        'spoiler_limit_chapter': spoilerLimitChapter,
      };
}

class ExternalData {
  final String? wikidataId;
  final String description;
  final List<String> aliases;
  final List<String> instanceOf;

  /// Spoiler-safe details from Wikidata, as "Label: value" lines.
  final List<String> safeFacts;

  const ExternalData({
    this.wikidataId,
    this.description = '',
    this.aliases = const [],
    this.instanceOf = const [],
    this.safeFacts = const [],
  });

  factory ExternalData.fromJson(Map<String, dynamic>? j) {
    if (j == null) return const ExternalData();
    final id = _pick<String>(j, ['wikidata_id', 'wikidataId']);
    return ExternalData(
      wikidataId: isQid(id) ? id : null,
      description: _str(j, ['description']),
      aliases: (_pick<List>(j, ['aliases']) ?? const []).map((e) => e.toString()).toList(),
      instanceOf: (_pick<List>(j, ['instance_of']) ?? const []).map((e) => e.toString()).toList(),
      safeFacts: (_pick<List>(j, ['safe_facts']) ?? const []).map((e) => e.toString()).toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'wikidata_id': wikidataId,
        'description': description,
        'aliases': aliases,
        'instance_of': instanceOf,
        'safe_facts': safeFacts,
      };
}

class EntityMeta {
  final String firstSeen;
  final String lastUpdated;
  final String status;
  final String source;

  const EntityMeta({
    required this.firstSeen,
    required this.lastUpdated,
    this.status = 'active',
    this.source = 'manual',
  });

  factory EntityMeta.fresh(String source) {
    final now = nowIso();
    return EntityMeta(firstSeen: now.substring(0, 10), lastUpdated: now, source: source);
  }

  factory EntityMeta.fromJson(Map<String, dynamic>? j) {
    if (j == null) return EntityMeta.fresh('manual');
    final first = _str(j, ['first_seen', 'firstSeen'], nowIso());
    return EntityMeta(
      firstSeen: first.length >= 10 ? first.substring(0, 10) : first,
      lastUpdated: _str(j, ['last_updated', 'lastUpdated'], nowIso()),
      status: _str(j, ['status'], 'active').toLowerCase(),
      source: _str(j, ['source'], 'manual'),
    );
  }

  Map<String, dynamic> toJson() => {
        'first_seen': firstSeen,
        'last_updated': lastUpdated,
        'status': status,
        'source': source,
      };
}

class Entity {
  final String id;
  final String name;
  final String type;
  final String? book;
  final int discoveryChapter;
  final List<Fact> facts;
  final Lore lore;
  final ExternalData external;
  final EntityMeta meta;

  const Entity({
    required this.id,
    required this.name,
    required this.type,
    this.book,
    this.discoveryChapter = 1,
    this.facts = const [],
    this.lore = const Lore(),
    this.external = const ExternalData(),
    required this.meta,
  });

  factory Entity.create({
    required String name,
    String type = 'Other',
    String? book,
    int discoveryChapter = 1,
    String? wikidataId,
    String source = 'manual',
  }) {
    return Entity(
      id: wikidataId ?? slugify(name),
      name: name.trim(),
      type: normalizeType(type),
      book: (book == null || book.trim().isEmpty) ? null : book.trim(),
      discoveryChapter: discoveryChapter,
      external: ExternalData(wikidataId: wikidataId),
      meta: EntityMeta.fresh(source),
    );
  }

  factory Entity.fromJson(Map<String, dynamic> j, {String? fallbackId}) {
    final ext = ExternalData.fromJson(_pick<Map<String, dynamic>>(j, ['external_data', 'externalData']));
    final name = _str(j, ['name'], fallbackId ?? 'Unnamed').trim();
    final factsRaw = _pick<List>(j, ['user_captured_facts', 'userCapturedFacts']) ?? const [];
    final facts = factsRaw
        .whereType<Map<String, dynamic>>()
        .map(Fact.fromJson)
        .where((f) => f.text.isNotEmpty)
        .toList()
      ..sort((a, b) => a.chapter != b.chapter ? a.chapter.compareTo(b.chapter) : a.timestamp.compareTo(b.timestamp));
    return Entity(
      id: _pick<String>(j, ['id']) ?? ext.wikidataId ?? (isQid(fallbackId) ? fallbackId! : slugify(name)),
      name: name,
      type: normalizeType(j['type']),
      book: _pick<String>(j, ['book']),
      discoveryChapter: parseChapter(j['discovery_chapter'] ?? j['discoveryChapter']),
      facts: facts,
      lore: Lore.fromJson(_pick<Map<String, dynamic>>(j, ['ai_lore_enhancement', 'aiLoreEnhancement'])),
      external: ext,
      meta: EntityMeta.fromJson(_pick<Map<String, dynamic>>(j, ['metadata'])),
    );
  }

  Map<String, dynamic> toJson() => {
        'schema_version': kSchemaVersion,
        'id': id,
        'name': name,
        'type': type,
        'book': book,
        'discovery_chapter': discoveryChapter,
        'user_captured_facts': facts.map((f) => f.toJson()).toList(),
        'ai_lore_enhancement': lore.toJson(),
        'external_data': external.toJson(),
        'metadata': meta.toJson(),
      };

  Entity copyWith({
    String? name,
    String? type,
    String? book,
    bool clearBook = false,
    int? discoveryChapter,
    List<Fact>? facts,
    Lore? lore,
    ExternalData? external,
    EntityMeta? meta,
  }) {
    return Entity(
      id: id,
      name: name ?? this.name,
      type: type ?? this.type,
      book: clearBook ? null : (book ?? this.book),
      discoveryChapter: discoveryChapter ?? this.discoveryChapter,
      facts: facts ?? this.facts,
      lore: lore ?? this.lore,
      external: external ?? this.external,
      meta: meta ?? this.meta,
    );
  }

  /// Facts the reader is allowed to see with the spoiler shield at [cap].
  List<Fact> visibleFacts(int? cap) => cap == null ? facts : facts.where((f) => f.chapter <= cap).toList();

  /// Every name this entity is known by (for finding mentions in facts).
  /// People also go by their first name ("Samwise"), but a place or thing
  /// doesn't: "Minas" could be Tirith or Morgul.
  List<String> get names {
    final first = name.split(' ').first;
    final byFirst = (type == 'Character' || type == 'Other') && !kTitleWords.contains(first.toLowerCase());
    return {name, if (byFirst) first, ...external.aliases}.where((n) => n.trim().length >= 3).toList();
  }

  /// Finds any of [names] as a whole word. `\b` only knows English letters, so
  /// it would miss "Éowyn" and "Manwë"; this checks for letters in any language.
  RegExp? get mentionPattern {
    final all = names;
    if (all.isEmpty) return null;
    return RegExp('(?<![\\p{L}\\p{M}\\p{N}_])(?:${all.map(RegExp.escape).join('|')})(?![\\p{L}\\p{M}\\p{N}_])',
        caseSensitive: false, unicode: true);
  }

  /// Whether this entry first appears after chapter [cap], so even its name
  /// would be a spoiler.
  bool isPast(int? cap) => cap != null && discoveryChapter > cap;

  /// The AI lore, if the reader is allowed to see it with the shield at [cap]:
  /// lore written from later chapters stays hidden (you moved back, or it was
  /// written on the PC). Older lore with no chapter noted counts as written
  /// from every fact.
  Lore visibleLore(int? cap) {
    if (cap == null || lore.isEmpty && lore.tags.isEmpty) return lore;
    final from = lore.spoilerLimitChapter ?? facts.fold<int>(0, (m, f) => f.chapter > m ? f.chapter : m);
    return from > cap ? const Lore() : lore;
  }

  String get initial => name.isEmpty ? '?' : String.fromCharCode(name.runes.first).toUpperCase();
}

class Relationship {
  final String source;
  final String target;
  final String type;
  final String description;
  final int? chapter;
  final String createdAt;

  const Relationship({
    required this.source,
    required this.target,
    required this.type,
    this.description = '',
    this.chapter,
    required this.createdAt,
  });

  factory Relationship.fromJson(Map<String, dynamic> j) => Relationship(
        source: _str(j, ['source', 'sourceEntityId']),
        target: _str(j, ['target', 'targetEntityId']),
        type: _str(j, ['type', 'relationType'], 'Related to'),
        description: _str(j, ['description']),
        chapter: j['chapter'] == null ? null : parseChapter(j['chapter']),
        createdAt: _str(j, ['created_at'], nowIso()).replaceFirst(' ', 'T'),
      );

  Map<String, dynamic> toJson() => {
        'source': source,
        'target': target,
        'type': type,
        'description': description,
        'chapter': chapter,
        'created_at': createdAt,
      };

  /// Same key as syl_core.relationship_key: "source|target|type".
  String get key => '$source|$target|${type.trim().toLowerCase()}';

  bool involves(String id) => source == id || target == id;
  String other(String id) => source == id ? target : source;
}

/// Whether two book titles name the same book: capitals and stray spaces
/// don't count ("mistborn" is "Mistborn").
bool sameTitle(String? a, String? b) => a != null && b != null && a.trim().toLowerCase() == b.trim().toLowerCase();

/// A book you're reading, have read or want to read (data/books.json).
/// Entries point at a book by its title ([Entity.book]). Each book keeps its
/// own chapter, and that is the spoiler shield for the entries in it.
class Book {
  final String id;
  final String title;
  final String author;

  /// How many chapters the book has, if known (for progress).
  final int? totalChapters;

  /// Chapter titles from Open Library, if it had them: [chapterNames][0] is chapter 1.
  final List<String> chapterNames;

  /// Read up to this chapter. Nothing later is shown or sent to the AI.
  /// Null means the shield is off for this book.
  final int? chapter;

  /// 'reading', 'finished' or 'want'.
  final String status;

  /// 0.5 to 5 stars in half stars, once you've rated it.
  final double? rating;
  final String? openLibraryKey;

  /// Open Library cover id: the image is [coverUrl].
  final int? coverId;

  /// A cover photo you chose, saved in the data folder (e.g. covers/lotr-1712.jpg).
  /// It stays on the device it was chosen on; elsewhere the Open Library cover shows.
  final String? coverFile;

  /// The days you read this book, oldest first (see [ReadingDay]).
  final List<ReadingDay> readingLog;

  /// The day you marked it finished (YYYY-MM-DD), if you did in this version.
  final String? finishedAt;
  final String updatedAt;

  const Book({
    required this.id,
    required this.title,
    this.author = '',
    this.totalChapters,
    this.chapterNames = const [],
    this.chapter,
    this.status = 'reading',
    this.rating,
    this.openLibraryKey,
    this.coverId,
    this.coverFile,
    this.readingLog = const [],
    this.finishedAt,
    this.updatedAt = '',
  });

  String? get coverUrl => coverId == null ? null : 'https://covers.openlibrary.org/b/id/$coverId-M.jpg';

  static const statuses = ['reading', 'want', 'finished'];

  /// The name of chapter [c], if Open Library had it.
  String? chapterName(int c) => c >= 1 && c <= chapterNames.length ? chapterNames[c - 1] : null;

  factory Book.fromJson(Map<String, dynamic> j) {
    final title = _str(j, ['title']).trim();
    final status = _str(j, ['status'], 'reading');
    final rating = j['rating'] is num ? ((j['rating'] as num) * 2).round() / 2 : null;
    final total = j['total_chapters'] is num ? (j['total_chapters'] as num).toInt() : null;
    return Book(
      id: _str(j, ['id'], slugify(title)),
      title: title,
      author: _str(j, ['author']),
      totalChapters: total != null && total > 0 ? total : null,
      chapterNames: (_pick<List>(j, ['chapter_names']) ?? const []).map((e) => e.toString()).toList(),
      chapter: j['chapter'] == null ? null : parseChapter(j['chapter']),
      status: statuses.contains(status) ? status : 'reading',
      rating: rating != null && rating >= 0.5 && rating <= 5 ? rating : null,
      openLibraryKey: _pick<String>(j, ['open_library_key']),
      coverId: j['cover_id'] is num ? (j['cover_id'] as num).toInt() : null,
      coverFile: _pick<String>(j, ['cover_file']),
      readingLog: ReadingDay.listFromJson(j['reading_log']),
      finishedAt: isDayKey(j['finished_at']) ? j['finished_at'] as String : null,
      updatedAt: _str(j, ['updated_at']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'author': author,
        'total_chapters': totalChapters,
        'chapter_names': chapterNames,
        'chapter': chapter,
        'status': status,
        // Whole stars stay whole numbers (4, not 4.0), as older versions wrote them.
        'rating': rating != null && rating! % 1 == 0 ? rating!.toInt() : rating,
        'open_library_key': openLibraryKey,
        'cover_id': coverId,
        'cover_file': coverFile,
        'reading_log': [for (final d in readingLog) d.toJson()],
        'finished_at': finishedAt,
        'updated_at': updatedAt,
      };

  Book copyWith({
    String? title,
    String? author,
    int? totalChapters,
    bool clearTotal = false,
    List<String>? chapterNames,
    int? chapter,
    bool clearChapter = false,
    String? status,
    double? rating,
    bool clearRating = false,
    String? openLibraryKey,
    int? coverId,
    String? coverFile,
    bool clearCoverFile = false,
    List<ReadingDay>? readingLog,
    String? finishedAt,
    bool clearFinishedAt = false,
    String? updatedAt,
  }) =>
      Book(
        id: id,
        title: title ?? this.title,
        author: author ?? this.author,
        totalChapters: clearTotal ? null : (totalChapters ?? this.totalChapters),
        chapterNames: chapterNames ?? this.chapterNames,
        chapter: clearChapter ? null : (chapter ?? this.chapter),
        status: status ?? this.status,
        rating: clearRating ? null : (rating ?? this.rating),
        openLibraryKey: openLibraryKey ?? this.openLibraryKey,
        coverId: coverId ?? this.coverId,
        coverFile: clearCoverFile ? null : (coverFile ?? this.coverFile),
        readingLog: readingLog ?? this.readingLog,
        finishedAt: clearFinishedAt ? null : (finishedAt ?? this.finishedAt),
        updatedAt: updatedAt ?? this.updatedAt,
      );

  /// The log entry for [day] (YYYY-MM-DD), if you read this book that day.
  ReadingDay? readOn(String day) => readingLog.where((d) => d.date == day).firstOrNull;
}

/// A day as YYYY-MM-DD in local time, the key the reading log uses.
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

bool isDayKey(Object? v) => v is String && RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(v) && DateTime.tryParse(v) != null;

/// One day you read a book (books.json `reading_log`). [chapters] is how many
/// chapters you moved on that day; [marked] means you tapped "I read today",
/// so the day counts even if you didn't finish a chapter.
class ReadingDay {
  final String date;
  final int chapters;
  final bool marked;

  const ReadingDay(this.date, {this.chapters = 0, this.marked = false});

  /// Every valid entry, one per day (two for one day become one), oldest first.
  static List<ReadingDay> listFromJson(Object? raw) {
    final byDate = <String, ReadingDay>{};
    for (final j in raw is List ? raw : const []) {
      if (j is! Map || !isDayKey(j['date'])) continue;
      final d = ReadingDay(
        j['date'] as String,
        chapters: j['chapters'] is num ? (j['chapters'] as num).toInt().clamp(0, 9999) : 0,
        marked: j['marked'] == true,
      );
      final had = byDate[d.date];
      byDate[d.date] = had == null ? d : had.merge(d);
    }
    return byDate.values.toList()..sort((a, b) => a.date.compareTo(b.date));
  }

  /// The same day logged in two places (e.g. phone and PC): the most chapters, marked if either was.
  ReadingDay merge(ReadingDay o) =>
      ReadingDay(date, chapters: chapters > o.chapters ? chapters : o.chapters, marked: marked || o.marked);

  ReadingDay copyWith({int? chapters, bool? marked}) =>
      ReadingDay(date, chapters: chapters ?? this.chapters, marked: marked ?? this.marked);

  Map<String, dynamic> toJson() => {'date': date, 'chapters': chapters, if (marked) 'marked': true};

  @override
  bool operator ==(Object other) => other is ReadingDay && other.date == date && other.chapters == chapters && other.marked == marked;

  @override
  int get hashCode => Object.hash(date, chapters, marked);
}

/// data/deleted.json: what was deleted and when, so a sync with the PC
/// doesn't bring it back. Keys: entity id, fact id, [Relationship.key], book id.
class DeletedLog {
  final Map<String, String> entities;
  final Map<String, String> facts;
  final Map<String, String> relationships;
  final Map<String, String> books;

  DeletedLog({
    Map<String, String>? entities,
    Map<String, String>? facts,
    Map<String, String>? relationships,
    Map<String, String>? books,
  })  : entities = entities ?? {},
        facts = facts ?? {},
        relationships = relationships ?? {},
        books = books ?? {};

  static Map<String, String> _map(Object? v) =>
      v is Map ? {for (final e in v.entries) e.key.toString(): e.value.toString()} : {};

  factory DeletedLog.fromJson(Map<String, dynamic> j) => DeletedLog(
        entities: _map(j['entities']),
        facts: _map(j['facts']),
        relationships: _map(j['relationships']),
        books: _map(j['books']),
      );

  Map<String, dynamic> toJson() => {
        'entities': entities,
        'facts': facts,
        'relationships': relationships,
        'books': books,
      };
}

class AppSettings {
  final String? currentBook;
  final int? spoilerChapter;
  final String lmStudioUrl;
  final String lmModel;

  /// The PC running `python syl.py serve`, e.g. http://192.168.1.20:8765.
  final String syncUrl;

  /// Pairing code printed by `syl.py serve`.
  final String syncCode;

  /// 'system' (follow the phone), 'light' or 'dark'.
  final String appearance;

  /// Books you removed whose entries are still here: lowercase title to the
  /// chapter you'd reached, so their spoiler shield stays up.
  final Map<String, int?> removedBooks;

  /// How many books you mean to finish this year, if you set a goal.
  final int? readingGoal;

  const AppSettings({
    this.currentBook,
    this.spoilerChapter,
    this.lmStudioUrl = 'http://127.0.0.1:1234',
    this.lmModel = '',
    this.syncUrl = '',
    this.syncCode = '',
    this.appearance = 'system',
    this.readingGoal,
    this.removedBooks = const {},
  });

  factory AppSettings.fromJson(Map<String, dynamic> j) => AppSettings(
        currentBook: _pick<String>(j, ['current_book']),
        spoilerChapter: j['spoiler_chapter'] == null ? null : parseChapter(j['spoiler_chapter']),
        lmStudioUrl: _str(j, ['lm_studio_url'], 'http://127.0.0.1:1234'),
        lmModel: _str(j, ['lm_model']),
        syncUrl: _str(j, ['sync_url']),
        syncCode: _str(j, ['sync_code']),
        appearance: _str(j, ['appearance'], 'system'),
        readingGoal: j['reading_goal'] is num && (j['reading_goal'] as num) > 0 ? (j['reading_goal'] as num).toInt() : null,
        removedBooks: j['removed_books'] is Map
            ? {
                for (final e in (j['removed_books'] as Map).entries)
                  e.key.toString(): e.value == null ? null : parseChapter(e.value),
              }
            : const {},
      );

  Map<String, dynamic> toJson() => {
        'current_book': currentBook,
        'spoiler_chapter': spoilerChapter,
        'lm_studio_url': lmStudioUrl,
        'lm_model': lmModel,
        'sync_url': syncUrl,
        'sync_code': syncCode,
        'appearance': appearance,
        'reading_goal': readingGoal,
        'removed_books': removedBooks,
      };

  AppSettings copyWith({
    String? currentBook,
    bool clearBook = false,
    int? spoilerChapter,
    bool clearSpoiler = false,
    String? lmStudioUrl,
    String? lmModel,
    String? syncUrl,
    String? syncCode,
    String? appearance,
    int? readingGoal,
    bool clearGoal = false,
    Map<String, int?>? removedBooks,
  }) =>
      AppSettings(
        currentBook: clearBook ? null : (currentBook ?? this.currentBook),
        spoilerChapter: clearSpoiler ? null : (spoilerChapter ?? this.spoilerChapter),
        lmStudioUrl: lmStudioUrl ?? this.lmStudioUrl,
        lmModel: lmModel ?? this.lmModel,
        syncUrl: syncUrl ?? this.syncUrl,
        syncCode: syncCode ?? this.syncCode,
        appearance: appearance ?? this.appearance,
        readingGoal: clearGoal ? null : (readingGoal ?? this.readingGoal),
        removedBooks: removedBooks ?? this.removedBooks,
      );
}
