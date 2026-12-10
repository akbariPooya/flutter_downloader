import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart' as path;
import 'package:sqlite3/sqlite3.dart';

class AppDatabase {
  AppDatabase._();

  static final AppDatabase instance = AppDatabase._();

  Database? _db;
  Future<Database>? _opening;

  static const dbName = 'download.db';
  static const dbVersion = 3;

  Future<void> initialize() async {
    final db = await _open();
    db.dispose();
  }

  Future<Database> get db async {
    final existing = _db;
    if (existing != null) return existing;

    _opening ??= _open();
    _db = await _opening!;
    return _db!;
  }

  Future<Database> _open() async {
    final appDir = (await path.getApplicationDocumentsDirectory()).parent.path;
    // final appDir = Directory(DownloadConfig.paths.applicationDocumentsDirectory).parent.path;
    final basePath = p.join(appDir, 'databases');
    final db = sqlite3.open(p.join(basePath, dbName));

    try {
      _configure(db);
      _initialize(db);
      return db;
    } catch (_) {
      db.dispose();
      rethrow;
    }
  }

  void _configure(Database db) {
    db.execute('PRAGMA foreign_keys = ON;');
  }

  void _initialize(Database db) {
    final currentVersion = _getUserVersion(db);

    if (currentVersion == 0) {
      db.execute('BEGIN;');

      try {
        _createSchema(db);
        _setUserVersion(db, dbVersion);

        db.execute('COMMIT;');
      } catch (_) {
        db.execute('ROLLBACK;');
        rethrow;
      }

      return;
    }

    if (currentVersion < dbVersion) {
      db.execute('BEGIN;');

      try {
        _migrate(db, currentVersion, dbVersion);
        _setUserVersion(db, dbVersion);

        db.execute('COMMIT;');
      } catch (_) {
        db.execute('ROLLBACK;');
        rethrow;
      }
    }

    if (currentVersion > dbVersion) {
      throw StateError('Database version $currentVersion is newer than app version $dbVersion.');
    }
  }

  int _getUserVersion(Database db) {
    final result = db.select('PRAGMA user_version;');
    return result.first.values.first as int;
  }

  void _setUserVersion(Database db, int version) {
    db.execute('PRAGMA user_version = $version;');
  }

  Future<void> close() async {
    final db0 = _db;

    _db = null;
    _opening = null;

    db0?.dispose();
  }

  void _createSchema(Database db) {
    db.execute('''
      CREATE TABLE IF NOT EXISTS download (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        taskId TEXT,
        label TEXT,
        link TEXT NOT NULL,
        fileName TEXT NOT NULL,
        filePath TEXT NOT NULL,
        relativePath TEXT,
        progress REAL NOT NULL DEFAULT 0,
        saveInApp INTEGER NOT NULL,
        saveGallery INTEGER NOT NULL DEFAULT 0,
        status INTEGER NOT NULL DEFAULT 0,
        totalBytes INTEGER,
        hidden INTEGER NOT NULL DEFAULT 0,
        tag TEXT,
        hashFile TEXT,
        config TEXT,
        updatedAt INTEGER,
        tempPath TEXT,
        createdAt INTEGER NOT NULL
      );
    ''');

    db.execute('CREATE INDEX IF NOT EXISTS idx_download_createdAt ON download(createdAt DESC);');
    db.execute('CREATE INDEX IF NOT EXISTS idx_download_completed ON download(totalBytes);');
  }

  void _migrate(Database db, int oldV, int newV) {
    if (newV >= 3) {
      db.execute('''
          ALTER TABLE download
          ADD COLUMN fileName TEXT;
      ''');
    }

    if (newV >= 2 && oldV < 2) {
      db.execute('''
          ALTER TABLE download
          ADD COLUMN relativePath TEXT;
      ''');

      db.execute('''
          ALTER TABLE download
          ADD COLUMN saveInApp INTEGER NOT NULL DEFAULT 0;
      ''');
    }
  }
}
