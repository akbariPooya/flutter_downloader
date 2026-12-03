import 'package:downloader/downloader.dart';
import 'package:downloader/src/db/download_entity.dart';
import 'package:path/path.dart' as p;

class DownloadedItem {
  late final int _id;
  final double progress;
  final DownloadStatus status;
  final String? label;
  final String link;
  final String? tag;
  final int? totalBytes;
  final String filePath;
  final DateTime createdAt;
  final DateTime? updatedAt;

  String get fileName => p.basename(filePath);

  int get id => _id;

  DownloadedItem._({
    required int id,
    required this.label,
    required this.status,
    required this.link,
    required this.tag,
    required this.progress,
    required this.totalBytes,
    required this.filePath,
    required this.createdAt,
    required this.updatedAt,
  }) {
    _id = id;
  }

  factory DownloadedItem.fromEntity(DownloadEntity entity) {
    return DownloadedItem._(
      id: entity.id!,
      status: entity.status,
      label: entity.label,
      link: entity.link,
      tag: entity.tag,
      filePath: entity.filePath,
      progress: entity.progress,
      totalBytes: entity.totalBytes,
      createdAt: entity.createdAt,
      updatedAt: entity.updatedAt,
    );
  }

  bool get isCompleted => progress == 100;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DownloadEntity &&
          runtimeType == other.runtimeType &&
          id == other.id &&
          progress == other.progress &&
          status == other.status &&
          label == other.label &&
          link == other.link &&
          tag == other.tag &&
          totalBytes == other.totalBytes &&
          filePath == other.filePath &&
          createdAt == other.createdAt &&
          updatedAt == other.updatedAt;

  @override
  int get hashCode =>
      _id.hashCode ^
      progress.hashCode ^
      status.hashCode ^
      label.hashCode ^
      link.hashCode ^
      tag.hashCode ^
      totalBytes.hashCode ^
      filePath.hashCode ^
      createdAt.hashCode ^
      updatedAt.hashCode;
}
