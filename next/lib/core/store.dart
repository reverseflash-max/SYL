// The one place that changes the library and saves it.

import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';

import 'mentions.dart';
import 'model.dart';
import 'sample.dart';
import 'shield.dart';

/// What saving a note did, so the screen can offer the next step.
class NoteResult {
  NoteResult(this.note, this.created, this.unknown);
  final Note note;

  /// Entries made because the note named them with @.
  final List<Entry> created;

  /// Capitalised words that might be new names: "New here? Bree, Strider".
  final List<String> unknown;
}

class MergeReport {
  int books = 0, notes = 0, entries = 0, events = 0;
  int get total => books + notes + entries + events;
}

class Store extends ChangeNotifier {
  Store({Library? library, this.persist = true})
      : lib = library ?? Library();

  Library lib;
  final bool persist;
  bool loaded = false;

  /// Set when the data file couldn't be read. It is kept beside the new one.
  String? recoveredFrom;

  /// Set when the last save failed (a full disk, say). Cleared by the next
  /// save that works.
  String? saveError;

  File? _file;
  File? _secret;

  /// While you look around the sample library, your own library waits here,
  /// untouched, until you go back to it.
  File? _mine;
  String? _mineInMemory;
  bool sampleMode = false;
  Future<void> _saving = Future.value();

  // ------------------------------------------------------------------ io

  Future<void> load() async {
    if (!persist || kIsWeb) {
      loaded = true;
      notifyListeners();
      return;
    }
    final dir = await getApplicationDocumentsDirectory();
    _file = File('${dir.path}/syl.json');
    _secret = File('${dir.path}/syl_secret.json');
    _mine = File('${dir.path}/syl_mine.json');
    sampleMode = await _mine!.exists();
    var key = '';
    try {
      if (await _secret!.exists()) {
        key = ((jsonDecode(await _secret!.readAsString()) as Map)['ai_key']
                as String?) ??
            '';
      }
    } catch (_) {}
    try {
      if (await _file!.exists()) {
        final raw = await _file!.readAsString();
        lib = Library.fromJson(
            (jsonDecode(raw) as Map).cast<String, Object?>(),
            aiKey: key);
      }
    } catch (_) {
      // Never save over a file we couldn't read. Keep it, start clean.
      final stamp = DateTime.now().millisecondsSinceEpoch;
      final kept = '${_file!.path}.unreadable-$stamp';
      try {
        await _file!.rename(kept);
        recoveredFrom = kept;
      } catch (_) {
        // Can't even move it aside: keep working in memory only, so it is
        // never overwritten.
        recoveredFrom = _file!.path;
        _file = null;
      }
      lib = Library(settings: Settings(aiKey: key));
    }
    loaded = true;
    notifyListeners();
  }

  /// Saves run one after another, each writing a temp file and renaming it
  /// over the old one, so a crash mid-save can't leave half a file.
  void _changed() {
    notifyListeners();
    if (!persist || kIsWeb || _file == null) return;
    final text = const JsonEncoder.withIndent(' ').convert(lib.toJson());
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

  String exportJson() =>
      const JsonEncoder.withIndent(' ').convert(lib.toJson());

  // --------------------------------------------------------------- books

  /// The book you're in the middle of: the most recently opened one you are
  /// reading.
  Book? get currentBook {
    final reading =
        lib.books.where((b) => b.status == BookStatus.reading).toList();
    if (reading.isEmpty) return null;
    reading.sort((a, b) => (b.lastOpenedAt ?? b.addedAt)
        .compareTo(a.lastOpenedAt ?? a.addedAt));
    return reading.first;
  }

  List<Book> booksWith(BookStatus s) {
    final list = lib.books.where((b) => b.status == s).toList();
    if (s == BookStatus.finished) {
      list.sort((a, b) => (b.finishedAt ?? b.addedAt)
          .compareTo(a.finishedAt ?? a.addedAt));
    } else {
      list.sort((a, b) => (b.lastOpenedAt ?? b.addedAt)
          .compareTo(a.lastOpenedAt ?? a.addedAt));
    }
    return list;
  }

  Lens lens(Book b) => Lens(lib, b);

  Book addBook({
    required String title,
    String author = '',
    int? chapters,
    String? series,
    int seriesIndex = 1,
    BookStatus status = BookStatus.reading,
    String? coverUrl,
  }) {
    final b = Book(
      id: newId('b'),
      title: title.trim(),
      author: author.trim(),
      chapters: (chapters ?? 0) > 0 ? chapters : null,
      series: (series?.trim().isEmpty ?? true) ? null : series!.trim(),
      seriesIndex: seriesIndex,
      status: status,
      coverUrl: coverUrl,
      startedAt: status == BookStatus.reading ? DateTime.now() : null,
    );
    lib.books.add(b);
    _changed();
    return b;
  }

  void updateBook(Book b, void Function(Book) edit) {
    final oldWorld = b.world;
    edit(b);
    if ((b.chapters ?? 1) <= 0) b.chapters = null;
    // Moving a book into (or out of) a series takes its Codex along, unless
    // another book still writes into the old one.
    if (b.world != oldWorld && !lib.books.any((x) => x.world == oldWorld)) {
      for (final e in lib.entries) {
        if (e.world == oldWorld) e.world = b.world;
      }
    }
    if (b.chapters != null && b.ribbon > b.chapters!) b.ribbon = b.chapters!;
    _changed();
  }

  /// Deleting a book takes its notes with it, and entries nothing else uses.
  void deleteBook(Book b) {
    final now = DateTime.now();
    lib.books.remove(b);
    lib.deleted[b.id] = now;
    lib.notes.removeWhere((n) {
      if (n.bookId != b.id) return false;
      lib.deleted[n.id] = now;
      return true;
    });
    final stillUsed = {for (final x in lib.books) x.world};
    for (final e in lib.entries) {
      if (e.bookId != b.id || !stillUsed.contains(e.world)) continue;
      // Re-home it on the earliest remaining book of the series.
      final rest = lib.books.where((x) => x.world == e.world).toList()
        ..sort((p, q) => p.seriesIndex.compareTo(q.seriesIndex));
      e.bookId = rest.first.id;
      e.chapter = 1;
    }
    lib.entries.removeWhere((e) {
      if (stillUsed.contains(e.world)) return false;
      lib.deleted[e.id] = now;
      return true;
    });
    _changed();
  }

  /// Opening a book. Returns true when it's been long enough that a
  /// "Previously" recap is worth showing.
  bool openBook(Book b) {
    final last = b.lastOpenedAt;
    b.lastOpenedAt = DateTime.now();
    _changed();
    return last != null &&
        DateTime.now().difference(last) > const Duration(hours: 16);
  }

  /// Moves the ribbon. Forward moves are logged as reading.
  void setRibbon(Book b, int chapter) {
    final max = (b.chapters ?? 0) > 0 ? b.chapters : null;
    final to = chapter.clamp(0, max ?? 99999);
    if (to == b.ribbon) return;
    if (to > b.ribbon) {
      lib.events.add(ReadEvent(bookId: b.id, from: b.ribbon, to: to));
    } else {
      // Moving back undoes reading logged for those chapters today, so a
      // slip of the thumb doesn't count as reading.
      _unlog(b, to);
    }
    if (b.status == BookStatus.upNext) {
      b.status = BookStatus.reading;
      b.startedAt ??= DateTime.now();
    }
    if (b.status == BookStatus.finished && max != null && to < max) {
      b.status = BookStatus.reading;
      b.finishedAt = null;
    }
    b.ribbon = to;
    _changed();
  }

  void _unlog(Book b, int to) {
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

  void finishBook(Book b, {int? rating}) {
    if (b.chapters != null && b.ribbon < b.chapters!) {
      lib.events.add(ReadEvent(bookId: b.id, from: b.ribbon, to: b.chapters!));
      b.ribbon = b.chapters!;
    }
    b.status = BookStatus.finished;
    b.finishedAt = DateTime.now();
    if (rating != null) b.rating = rating;
    _changed();
  }

  // --------------------------------------------------------------- notes

  /// Returns null when there's nothing to save.
  NoteResult? addNote(Book b, String raw, {int? chapter}) {
    if (!hasLetter(stripMarkers(raw))) return null;
    final ch = chapter ?? (b.ribbon == 0 ? 1 : b.ribbon);
    // Writing about chapter 1 of an unstarted book means you've started it.
    if (b.ribbon < ch) setRibbon(b, ch);

    final created = <Entry>[];
    for (final name in explicitNames(raw)) {
      if (_findByName(b.world, name) != null) continue;
      created.add(_newEntry(b, name, EntryKind.person, ch));
    }
    final text = stripMarkers(raw).trim();
    final note = Note(id: newId('n'), bookId: b.id, chapter: ch, text: text);
    lib.notes.add(note);
    _changed();
    final matcher = Lens(lib, b).matcher;
    return NoteResult(note, created, unknownNames(text, matcher));
  }

  void editNote(Note n, {String? text, int? chapter}) {
    if (text != null) n.text = stripMarkers(text).trim();
    if (chapter != null) n.chapter = chapter;
    n.editedAt = DateTime.now();
    _changed();
  }

  /// Returns the entries that had it pinned, so Undo can pin it again.
  List<Entry> deleteNote(Note n) {
    lib.notes.remove(n);
    lib.deleted[n.id] = DateTime.now();
    final unpinned = <Entry>[];
    for (final e in lib.entries) {
      if (e.pinnedNoteId == n.id) {
        e.pinnedNoteId = null;
        unpinned.add(e);
      }
    }
    _changed();
    return unpinned;
  }

  void restoreNote(Note n, [List<Entry> repin = const []]) {
    lib.deleted.remove(n.id);
    if (!lib.notes.contains(n)) lib.notes.add(n);
    for (final e in repin) {
      e.pinnedNoteId ??= n.id;
    }
    _changed();
  }

  // ------------------------------------------------------------- entries

  Entry? _findByName(String world, String name) {
    final l = name.trim().toLowerCase();
    for (final e in lib.entries) {
      if (e.world != world) continue;
      if (e.allNames.any((n) => n.toLowerCase() == l)) return e;
    }
    return null;
  }

  Entry _newEntry(Book b, String name, EntryKind kind, int chapter) {
    final alias = kind == EntryKind.person ? firstNameAlias(name) : null;
    final e = Entry(
      id: newId('e'),
      world: b.world,
      name: name.trim(),
      kind: kind,
      // A first name only becomes an alias if nobody else has it.
      aliases: [
        if (alias != null && _findByName(b.world, alias) == null) alias
      ],
      bookId: b.id,
      chapter: chapter,
    );
    lib.entries.add(e);
    return e;
  }

  Entry addEntry(Book b, String name, EntryKind kind, {int? chapter}) {
    final found = _findByName(b.world, name);
    if (found != null) {
      // Already filed further on (a reread, say). You've met them now, so
      // they are met here. Notes past the ribbon stay folded.
      if (Lens(lib, b).view(found.id) == null) {
        found
          ..bookId = b.id
          ..chapter = chapter ?? (b.ribbon == 0 ? 1 : b.ribbon)
          ..editedAt = DateTime.now();
        _changed();
      }
      return found;
    }
    final e = _newEntry(b, name, kind, chapter ?? (b.ribbon == 0 ? 1 : b.ribbon));
    _changed();
    return e;
  }

  void updateEntry(Entry e, {String? name, EntryKind? kind, List<String>? aliases}) {
    if (name != null && name.trim().isNotEmpty) e.name = name.trim();
    if (kind != null) e.kind = kind;
    if (aliases != null) {
      e.aliases = aliases
          .map((a) => a.trim())
          .where((a) => a.isNotEmpty && a != e.name)
          .toSet()
          .toList();
    }
    e.editedAt = DateTime.now();
    _changed();
  }

  void pin(Entry e, Note? n) {
    e.pinnedNoteId = n?.id;
    e.editedAt = DateTime.now();
    _changed();
  }

  void deleteEntry(Entry e) {
    lib.entries.remove(e);
    lib.deleted[e.id] = DateTime.now();
    _changed();
  }

  // ------------------------------------------------------------ settings

  void updateSettings(void Function(Settings) edit) {
    edit(lib.settings);
    _changed();
  }

  // -------------------------------------------------------------- backup

  /// Merges a backup into this library. Nothing here is lost: the newer edit
  /// of anything wins, and things deleted here stay deleted.
  MergeReport importJson(String text) {
    final raw = (jsonDecode(text) as Map).cast<String, Object?>();
    if (raw['app'] != 'syl') {
      throw const FormatException('Not a SYL backup');
    }
    final incoming = Library.fromJson(raw);
    final r = MergeReport();
    for (final d in incoming.deleted.entries) {
      final mine = lib.deleted[d.key];
      if (mine == null || d.value.isAfter(mine)) lib.deleted[d.key] = d.value;
    }
    bool dead(String id, DateTime edited) {
      final d = lib.deleted[id];
      return d != null && !edited.isAfter(d);
    }

    for (final b in incoming.books) {
      // A deleted book stays deleted: opening it elsewhere isn't an edit.
      if (lib.deleted.containsKey(b.id)) continue;
      final mine = lib.book(b.id);
      if (mine == null) {
        lib.books.add(b);
        r.books++;
      } else if (b.ribbon > mine.ribbon) {
        mine.ribbon = b.ribbon;
        if (b.isFinished) {
          mine.status = BookStatus.finished;
          mine.finishedAt = b.finishedAt;
          mine.rating ??= b.rating;
        }
        r.books++;
      }
    }
    for (final n in incoming.notes) {
      if (dead(n.id, n.editedAt)) continue;
      final mine = lib.note(n.id);
      if (mine == null) {
        lib.notes.add(n);
        r.notes++;
      } else if (n.editedAt.isAfter(mine.editedAt)) {
        mine
          ..text = n.text
          ..chapter = n.chapter
          ..editedAt = n.editedAt;
        r.notes++;
      }
    }
    for (final e in incoming.entries) {
      if (dead(e.id, e.editedAt)) continue;
      final mine = lib.entry(e.id);
      if (mine == null) {
        lib.entries.add(e);
        r.entries++;
      } else if (e.editedAt.isAfter(mine.editedAt)) {
        mine
          ..name = e.name
          ..kind = e.kind
          ..aliases = e.aliases
          ..pinnedNoteId = e.pinnedNoteId
          ..editedAt = e.editedAt;
        r.entries++;
      }
    }
    final seen = {
      for (final e in lib.events) '${e.bookId}|${e.at.toIso8601String()}'
    };
    for (final e in incoming.events) {
      if (seen.add('${e.bookId}|${e.at.toIso8601String()}')) {
        lib.events.add(e);
        r.events++;
      }
    }
    bool gone(String id, DateTime edited) =>
        lib.deleted.containsKey(id) && !edited.isAfter(lib.deleted[id]!);
    lib.notes.removeWhere((n) => gone(n.id, n.editedAt));
    lib.entries.removeWhere((e) => gone(e.id, e.editedAt));
    lib.books.removeWhere((b) => lib.deleted.containsKey(b.id));
    lib.notes.removeWhere((n) => lib.book(n.bookId) == null);
    _changed();
    return r;
  }

  /// Swaps in the sample library and sets yours aside. Nothing of yours is
  /// merged with it or lost.
  Future<void> trySample() async {
    if (!sampleMode) {
      await flush();
      final text = exportJson();
      if (_mine != null) {
        final tmp = File('${_mine!.path}.tmp');
        await tmp.writeAsString(text, flush: true);
        await tmp.rename(_mine!.path);
      } else {
        _mineInMemory = text;
      }
      sampleMode = true;
    }
    replaceLibrary(sampleLibrary());
  }

  /// Throws the sample away and brings your own library back.
  Future<void> leaveSample() async {
    if (!sampleMode) return;
    String? text = _mineInMemory;
    if (_mine != null && await _mine!.exists()) text = await _mine!.readAsString();
    final key = lib.settings.aiKey;
    lib = text == null
        ? Library(settings: Settings(aiKey: key))
        : Library.fromJson((jsonDecode(text) as Map).cast<String, Object?>(), aiKey: key);
    sampleMode = false;
    _changed();
    await flush();
    if (_mine != null && await _mine!.exists()) await _mine!.delete();
    _mineInMemory = null;
    notifyListeners();
  }

  void replaceLibrary(Library l) {
    final key = lib.settings.aiKey;
    lib = l;
    lib.settings.aiKey = key;
    _changed();
  }
}
