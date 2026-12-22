import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import '../models/models.dart';

/// Reads and writes the SYL data folder. Same layout as the Python tools:
///
///   `data/entities/<id>.json`
///   data/relationships.json
///   data/settings.json
///   data/deleted.json   (tombstones for sync, see syl_core.py)
///   data/books.json     (your books, each with its own chapter)
///
/// Where the folder lives:
///  1. the SYL_DATA_DIR environment variable, if set (desktop);
///  2. on Windows, the project's own data folder if it exists, so the app and
///     the `python syl.py ...` tools share one library;
///  3. otherwise a private folder inside the app's documents directory
///     (Android/iOS: data on the phone is separate from the PC copy).
class SylStorage {
  SylStorage._(this.root);

  final Directory root;

  static const String windowsProjectData = r'C:\Users\V\SYL_Project\data';

  /// Opens the library in [dir] (tests).
  static Future<SylStorage> openAt(Directory dir) async {
    final s = SylStorage._(dir);
    await s._entitiesDir.create(recursive: true);
    await s._migrateLooseFiles();
    return s;
  }

  static Future<SylStorage> open() async {
    final env = Platform.environment['SYL_DATA_DIR'];
    Directory dir;
    if (env != null && env.isNotEmpty) {
      dir = Directory(env);
    } else if (Platform.isWindows && Directory(windowsProjectData).existsSync()) {
      dir = Directory(windowsProjectData);
    } else {
      final docs = await getApplicationDocumentsDirectory();
      dir = Directory('${docs.path}${Platform.pathSeparator}syl_data');
    }
    return openAt(dir);
  }

  Directory get _entitiesDir => Directory(_join(root.path, 'entities'));
  File get _relationshipsFile => File(_join(root.path, 'relationships.json'));
  File get _settingsFile => File(_join(root.path, 'settings.json'));
  File get _deletedFile => File(_join(root.path, 'deleted.json'));
  File get _booksFile => File(_join(root.path, 'books.json'));

  static String _join(String a, String b) =>
      a.endsWith(Platform.pathSeparator) ? '$a$b' : '$a${Platform.pathSeparator}$b';

  File _entityFile(String id) {
    if (!RegExp(r'^[A-Za-z0-9_-]+$').hasMatch(id)) {
      throw ArgumentError('Bad entity id: $id');
    }
    return File(_join(_entitiesDir.path, '$id.json'));
  }

  // ---- entities -----------------------------------------------------------

  Future<List<Entity>> loadEntities() async {
    final out = <Entity>[];
    if (!await _entitiesDir.exists()) return out;
    await for (final f in _entitiesDir.list()) {
      if (f is! File || !f.path.endsWith('.json')) continue;
      final id = f.uri.pathSegments.last.replaceAll('.json', '');
      try {
        final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        out.add(Entity.fromJson(j, fallbackId: id));
      } catch (_) {
        await _setAside(f); // one bad file shouldn't hide the whole library
      }
    }
    out.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return out;
  }

  Future<void> saveEntity(Entity e) async {
    await _writeJson(_entityFile(e.id), e.toJson());
  }

  Future<void> deleteEntity(String id) {
    final f = _entityFile(id);
    return _queued(() async {
      if (await f.exists()) await f.delete();
    });
  }

  bool entityExists(String id) => _entityFile(id).existsSync();

  // ---- relationships ------------------------------------------------------

  Future<List<Relationship>> loadRelationships() async {
    if (!await _relationshipsFile.exists()) return [];
    try {
      final list = jsonDecode(await _relationshipsFile.readAsString()) as List;
      return list
          .whereType<Map<String, dynamic>>()
          .map(Relationship.fromJson)
          .where((r) => r.source.isNotEmpty && r.target.isNotEmpty)
          .toList();
    } catch (_) {
      await _setAside(_relationshipsFile);
      return [];
    }
  }

  Future<void> saveRelationships(List<Relationship> rels) =>
      _writeJson(_relationshipsFile, rels.map((r) => r.toJson()).toList());

  // ---- settings -----------------------------------------------------------

  Future<AppSettings> loadSettings() async {
    if (!await _settingsFile.exists()) {
      return AppSettings(
        // On a phone, 127.0.0.1 is the phone itself; the PC's address must be set.
        lmStudioUrl: Platform.isAndroid || Platform.isIOS ? '' : 'http://127.0.0.1:1234',
      );
    }
    try {
      return AppSettings.fromJson(jsonDecode(await _settingsFile.readAsString()) as Map<String, dynamic>);
    } catch (_) {
      await _setAside(_settingsFile);
      return const AppSettings();
    }
  }

  Future<void> saveSettings(AppSettings s) => _writeJson(_settingsFile, s.toJson());

  // ---- books ----------------------------------------------------------------

  /// Null when there is no books file yet (an older library: see LibraryStore.load).
  Future<List<Book>?> loadBooks() async {
    if (!await _booksFile.exists()) return null;
    try {
      final list = jsonDecode(await _booksFile.readAsString()) as List;
      return list.whereType<Map<String, dynamic>>().map(Book.fromJson).where((b) => b.title.isNotEmpty).toList();
    } catch (_) {
      await _setAside(_booksFile);
      return null;
    }
  }

  Future<void> saveBooks(List<Book> books) => _writeJson(_booksFile, books.map((b) => b.toJson()).toList());

  /// Saves a cover photo for a book as `covers/<id>-<time>.<ext>` (a new name
  /// each time, so the new picture shows at once) and returns that name.
  Future<String> saveCover(String bookId, List<int> bytes, String extension) async {
    final dir = Directory(_join(root.path, 'covers'));
    await dir.create(recursive: true);
    final name = 'covers/$bookId-${DateTime.now().millisecondsSinceEpoch}.$extension';
    await File(_join(root.path, name.replaceAll('/', Platform.pathSeparator))).writeAsBytes(bytes);
    return name;
  }

  /// The file for a saved cover name, if it is on this device.
  File? coverFile(String? name) {
    if (name == null || !RegExp(r'^covers/[A-Za-z0-9_.-]+$').hasMatch(name)) return null;
    final f = File(_join(root.path, name.replaceAll('/', Platform.pathSeparator)));
    return f.existsSync() ? f : null;
  }

  Future<void> deleteCover(String? name) async {
    final f = coverFile(name);
    if (f != null) await f.delete();
  }

  // ---- deletions (for sync) ------------------------------------------------

  Future<DeletedLog> loadDeleted() async {
    if (!await _deletedFile.exists()) return DeletedLog();
    try {
      return DeletedLog.fromJson(jsonDecode(await _deletedFile.readAsString()) as Map<String, dynamic>);
    } catch (_) {
      await _setAside(_deletedFile);
      return DeletedLog();
    }
  }

  Future<void> saveDeleted(DeletedLog d) => _writeJson(_deletedFile, d.toJson());

  // ---- sync -----------------------------------------------------------------

  /// Replace the library with what the PC sent back after a sync. The
  /// previous copy is kept in data/_sync_backup/ until the next sync
  /// ([backup] false leaves that copy as it is).
  Future<void> replaceLibrary(List<Entity> entities, List<Relationship> rels, DeletedLog deleted,
      {List<Book>? books, bool backup = true}) async {
    if (backup) await _backUp();
    final keep = <String>{};
    for (final e in entities) {
      await saveEntity(e);
      keep.add('${e.id}.json');
    }
    await for (final f in _entitiesDir.list()) {
      if (f is File && f.path.endsWith('.json') && !keep.contains(f.uri.pathSegments.last)) {
        await f.delete();
      }
    }
    await saveRelationships(rels);
    await saveDeleted(deleted);
    if (books != null) await saveBooks(books);
  }

  Future<void> _backUp() async {
    final backup = Directory(_join(root.path, '_sync_backup'));
    if (await backup.exists()) await backup.delete(recursive: true);
    final backupEntities = Directory(_join(backup.path, 'entities'));
    await backupEntities.create(recursive: true);
    await for (final f in _entitiesDir.list()) {
      if (f is File && f.path.endsWith('.json')) {
        await f.copy(_join(backupEntities.path, f.uri.pathSegments.last));
      }
    }
    for (final f in [_relationshipsFile, _deletedFile, _booksFile]) {
      if (await f.exists()) await f.copy(_join(backup.path, f.uri.pathSegments.last));
    }
  }

  // ---- helpers ------------------------------------------------------------

  /// Files that couldn't be read when the library was opened, by name.
  final List<String> unreadable = [];

  /// Renames a file SYL can't read, so the next save doesn't write over it
  /// and whatever is in it can still be recovered.
  Future<void> _setAside(File f) async {
    unreadable.add(f.uri.pathSegments.last);
    try {
      await f.rename('${f.path}.unreadable-${DateTime.now().millisecondsSinceEpoch}');
    } catch (_) {
      // leave it where it is
    }
  }

  Future<void> _lastWrite = Future.value();

  /// Runs disk changes one at a time, in the order they were asked for. Two
  /// quick taps would otherwise write the same file at once.
  Future<void> _queued(Future<void> Function() change) {
    final done = _lastWrite.then((_) => change());
    _lastWrite = done.catchError((_) {}); // a failed save is reported to its caller, not to the next one
    return done;
  }

  /// Completes once every change asked for so far is on disk.
  Future<void> settled() => _lastWrite;

  Future<void> _writeJson(File f, Object data) {
    final text = const JsonEncoder.withIndent('  ').convert(data); // as it is now, not when its turn comes
    return _queued(() async {
      await f.parent.create(recursive: true);
      final tmp = File('${f.path}.tmp');
      await tmp.writeAsString(text, flush: true);
      await tmp.rename(f.path);
    });
  }

  /// Files the first app version wrote straight into data/ (e.g. "Frodo Baggins.json")
  /// are moved into entities/ under a proper id. The Python `migrate_data.py`
  /// does the full merge on the PC; this only makes sure nothing is lost on a phone.
  Future<void> _migrateLooseFiles() async {
    if (!await root.exists()) return;
    final backup = Directory(_join(root.path, '_old_v1'));
    await for (final f in root.list()) {
      if (f is! File || !f.path.endsWith('.json')) continue;
      final name = f.uri.pathSegments.last;
      if (const {'relationships.json', 'settings.json', 'deleted.json', 'books.json'}.contains(name)) continue;
      try {
        final j = jsonDecode(await f.readAsString()) as Map<String, dynamic>;
        final e = Entity.fromJson(j, fallbackId: name.replaceAll('.json', ''));
        if (!entityExists(e.id)) await saveEntity(e);
        await backup.create(recursive: true);
        await f.rename(_join(backup.path, name));
      } catch (_) {
        // leave anything unreadable where it is
      }
    }
  }
}
