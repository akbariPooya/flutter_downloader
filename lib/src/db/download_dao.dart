part of 'download_entity.dart';

class DownloadDao {
  static const table = 'download';

  final AppDatabase _database;

  const DownloadDao(this._database);

  Future<sqlite.Database> get _db async => _database.db;

  Future<List<DownloadEntity>> all({
    bool newestFirst = true,
    bool showHiddenItems = false,
    String? tag,
  }) async {
    final db = await _db;

    final wheres = <String>[];
    final args = <Object?>[];
    final orderBy = newestFirst ? 'createdAt DESC' : 'createdAt ASC';

    if (!showHiddenItems) {
      wheres.add("hidden = 0");
    }

    if (tag != null) {
      wheres.add("tag = ?");
      args.add(tag);
    }

    final where = wheres.isEmpty ? '' : 'WHERE ${wheres.join(" AND ")}';

    final rows = db.select('''
      SELECT *
      FROM $table
      $where
      ORDER BY $orderBy
      ''', args);

    return rows.map(_rowToDownloadEntity).toList();
  }

  Future<DownloadEntity?> get({int? id, String? taskId, String? link, String? path}) async {
    assert(_exactlyOneNotNull([id, taskId, link, path]));

    final db = await _db;

    late final String where;
    late final Object value;

    if (id != null) {
      where = 'id = ?';
      value = id;
    } else if (taskId != null) {
      where = 'taskId = ?';
      value = taskId;
    } else if (link != null) {
      where = 'link = ?';
      value = link;
    } else {
      where = 'filePath = ?';
      value = path!;
    }

    final rows = db.select(
      '''
      SELECT *
      FROM $table
      WHERE $where
      ORDER BY id DESC
      LIMIT 1
      ''',
      [value],
    );

    if (rows.isEmpty) return null;

    return _rowToDownloadEntity(rows.first);
  }

  Future<bool> exists(String link) async {
    final db = await _db;

    final rows = db.select(
      '''
      SELECT id
      FROM $table
      WHERE link = ?
      LIMIT 1
      ''',
      [link.trim()],
    );

    return rows.isNotEmpty;
  }

  Future<int> insert(DownloadEntity entity) async {
    final db = await _db;

    final data = entity.toMap(includeId: false);
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    data['createdAt'] = now;
    data['updatedAt'] = now;

    final columns = data.keys.toList();

    final columnSql = columns.join(', ');
    final placeholders = List.filled(columns.length, '?').join(', ');
    final values = columns.map((key) => data[key]).toList();

    db.execute('''
      INSERT INTO $table ($columnSql)
      VALUES ($placeholders)
      ''', values);

    final id = db.lastInsertRowId;

    if (id > 0) {
      entity._id = id;
    }

    return id;
  }

  Future<int> update(DownloadEntity entity) async {
    if (entity.id == null) {
      throw ArgumentError('Cannot update entity without id');
    }

    final db = await _db;

    final data = entity.toMap(includeId: false);
    data['updatedAt'] = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    final columns = data.keys.toList();

    final setSql = columns.map((column) => '$column = ?').join(', ');
    final values = columns.map((key) => data[key]).toList();

    db.execute(
      '''
      UPDATE $table
      SET $setSql
      WHERE id = ?
      ''',
      [...values, entity.id],
    );

    return _changes(db);
  }

  Future<int> updateTask(String taskId, int progress, int status) async {
    final db = await _db;

    final updatedAt = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    db.execute(
      '''
      UPDATE $table
      SET progress = ?, status = ? , updatedAt = ?
      WHERE taskId = ?
      ''',
      [progress, status, updatedAt, taskId],
    );

    return _changes(db);
  }

  Future<int> delete({int? id, String? link}) async {
    assert(id != null || link != null);
    final db = await _db;

    if (id != null) {
      db.execute(
        '''
        DELETE FROM $table
        WHERE id = ?
        ''',
        [id],
      );
    } else {
      db.execute(
        '''
        DELETE FROM $table
        WHERE link = ?
        ''',
        [link!.trim()],
      );
    }

    return _changes(db);
  }

  Future<int> clear() async {
    final db = await _db;

    db.execute('''
      DELETE FROM $table
      ''');

    return _changes(db);
  }

  Future<List<DownloadEntity>> getCompletedHistory({
    bool showHiddenItems = false,
    String? tag,
  }) async {
    final db = await _db;

    final wheres = <String>[];

    wheres.add("progress = 100");

    if (!showHiddenItems) {
      wheres.add("hidden = 0");
    }

    if (tag != null) {
      wheres.add("tag = '$tag'");
    }

    final rows = db.select('''
      SELECT DISTINCT *
      FROM $table
      WHERE ${wheres.join(' AND ')}
      ORDER BY createdAt DESC
    ''');

    return rows.map(_rowToDownloadEntity).toList();
  }

  static DownloadEntity _rowToDownloadEntity(sqlite.Row row) {
    return DownloadEntity.fromMap(Map<String, dynamic>.from(row));
  }

  static int _changes(sqlite.Database db) {
    final result = db.select('SELECT changes() AS count');
    return result.first['count'] as int;
  }

  static bool _exactlyOneNotNull(List<Object?> values) {
    return values.where((value) => value != null).length == 1;
  }
}
