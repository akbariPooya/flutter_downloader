import 'dart:convert';

import 'package:downloader/downloader.dart';
import 'package:path/path.dart' as p;
import 'package:sqlite3/sqlite3.dart' as sqlite;

import 'app_database.dart';

part 'download_dao.dart';

class DownloadEntity {
  late int? _id;
  final String taskId;
  double progress;
  late DownloadStatus status;
  String? label;
  String? tag;
  String link;
  int? totalBytes;
  String filePath;
  String? _fileName;
  String tempPath;
  String? relativePath;
  bool saveGallery;
  bool saveInApp;
  bool hidden;
  String? hashFile;
  DateTime createdAt;
  DateTime? updatedAt;
  TaskConfig? config;

  String get fileName => _fileName ?? p.basename(filePath);

  int? get id => _id;

  DownloadEntity({
    int? id,
    required this.taskId,
    this.label,
    required int status,
    required this.link,
    required this.progress,
    required this.totalBytes,
    required this.filePath,
    required this.tempPath,
    required this.saveInApp,
    String? fileName,
    this.relativePath,
    this.saveGallery = false,
    this.hidden = true,
    this.tag,
    this.hashFile,
    this.config,
    required this.createdAt,
    this.updatedAt,
  }) {
    _id = id;
    this.status = DownloadStatus.fromInt(status);

    if (fileName != null) {
      _fileName = fileName.replaceAll(' ', '-');
    }
  }

  DownloadEntity copyWith({
    int? id,
    String? taskId,
    String? label,
    String? fileName,
    String? link,
    int? totalBytes,
    double? progress,
    int? status,
    String? tag,
    String? filePath,
    String? tempPath,
    String? hashFile,
    String? relativePath,
    bool? saveInApp,
    bool? saveGallery,
    TaskConfig? config,
    bool? hidden,
    DateTime? createdAt,
    DateTime? updatedAt,
  }) {
    return DownloadEntity(
      id: id ?? this.id,
      taskId: taskId ?? this.taskId,
      label: label ?? this.label,
      link: link ?? this.link,
      tag: tag ?? this.tag,
      status: status ?? this.status.index,
      progress: progress ?? this.progress,
      totalBytes: totalBytes ?? this.totalBytes,
      fileName: fileName ?? this.fileName,
      tempPath: tempPath ?? this.tempPath,
      filePath: filePath ?? this.filePath,
      relativePath: relativePath ?? this.relativePath,
      hidden: hidden ?? this.hidden,
      saveInApp: saveInApp ?? this.saveInApp,
      saveGallery: saveGallery ?? this.saveGallery,
      hashFile: hashFile ?? this.hashFile,
      config: config ?? this.config,
      createdAt: createdAt ?? this.createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  factory DownloadEntity.fromMap(Map<String, Object?> map) {
    final createdAtRaw = map['createdAt'];

    if (createdAtRaw == null) {
      throw StateError('download.createdAt is NULL (schema/data corrupted)');
    }

    return DownloadEntity(
      id: map['id'] as int?,
      status: map['status'] as int,
      taskId: map['taskId'] as String,
      label: (map['label'] as String?)?.trim(),
      link: (map['link'] as String).trim(),
      tag: (map['tag'] as String?)?.trim(),
      relativePath: (map['relativePath'] as String?)?.trim(),
      fileName: (map['fileName'] as String).trim(),
      filePath: (map['filePath'] as String).trim(),
      tempPath: (map['tempPath'] as String).trim(),
      progress: (map['progress'] as double?) ?? 0,
      totalBytes: (map['totalBytes'] as int?) ?? 0,
      saveInApp: _intToBool(map['saveInApp']),
      saveGallery: _intToBool(map['saveGallery']),
      hidden: _intToBool(map['hidden']),
      hashFile: map['hashFile'] as String?,
      config: map['config'] != null ? _taskConfigFromJson(map['config'] as String) : null,
      createdAt: _fromEpochSeconds(createdAtRaw as int),
      updatedAt: map['updatedAt'] is int ? _fromEpochSeconds(map['updatedAt'] as int) : null,
    );
  }

  Map<String, Object?> toMap({bool includeId = true}) {
    return <String, Object?>{
      if (includeId) 'id': id,
      'taskId': taskId,
      'label': label?.trim(),
      'link': link.trim(),
      'fileName': fileName.trim(),
      'filePath': filePath.trim(),
      'tempPath': tempPath.trim(),
      'progress': progress,
      'status': status.index,
      'relativePath': relativePath,
      'saveInApp': saveInApp,
      'saveGallery': saveGallery,
      'totalBytes': totalBytes,
      'hidden': _boolToInt(hidden),
      'hashFile': hashFile,
      'tag': tag,
      'config': config == null ? null : jsonEncode(config?.toMap()),
      'createdAt': _toEpochSeconds(createdAt),
      'updatedAt': updatedAt == null ? null : _toEpochSeconds(updatedAt!),
    };
  }

  bool get isCompleted {
    if (config != null && config!.allowGetTotalSize) return progress == 100;

    return totalBytes! > 0 && progress == 100;
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DownloadEntity &&
          runtimeType == other.runtimeType &&
          _id == other._id &&
          taskId == other.taskId &&
          progress == other.progress &&
          status == other.status &&
          label == other.label &&
          link == other.link &&
          totalBytes == other.totalBytes &&
          filePath == other.filePath &&
          hidden == other.hidden &&
          hashFile == other.hashFile &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode =>
      _id.hashCode ^
      taskId.hashCode ^
      progress.hashCode ^
      status.hashCode ^
      label.hashCode ^
      link.hashCode ^
      totalBytes.hashCode ^
      filePath.hashCode ^
      hidden.hashCode ^
      hashFile.hashCode ^
      createdAt.hashCode ^
      updatedAt.hashCode;

  static TaskConfig _taskConfigFromJson(String taskConfig) {
    final map = jsonDecode(taskConfig);

    late final HealthCheckStrategy? healthCheckStrategy;

    if (map['healthCheckStrategy'] != null) {
      healthCheckStrategy = HealthCheckStrategy.tryFromName(map['healthCheckStrategy']);
    }

    return TaskConfig(
      healthCheckStrategy: healthCheckStrategy,
      hashAlgorithm: HashAlgorithm.tryFromName(map['hashAlgorithm']),
      conflictStrategy: ConflictStrategy.fromName(map['conflictStrategy']),
      corruptedFileStrategy: CorruptedFileStrategy.fromName(map['corruptedFileStrategy']),
      allowGetTotalSize: map['allowGetTotalSize'] == 1,
    );
  }
}

int _toEpochSeconds(DateTime dt) => dt.millisecondsSinceEpoch ~/ 1000;

DateTime _fromEpochSeconds(int s) => DateTime.fromMillisecondsSinceEpoch(s * 1000);

int _boolToInt(bool v) => v ? 1 : 0;

bool _intToBool(Object? v) {
  if (v is int) return v != 0;
  if (v is bool) return v;
  return false;
}
