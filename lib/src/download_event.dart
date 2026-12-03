import 'enums/download_status.dart';

class DownloadEvent {
  final String taskId;
  late final DownloadStatus status;
  final double progress;
  final int? errorCode;

  DownloadEvent({
    required this.taskId,
    required int statusInt,
    required this.progress,
    this.errorCode,
  }) {
    status = DownloadStatus.fromInt(statusInt);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DownloadEvent &&
          runtimeType == other.runtimeType &&
          taskId == other.taskId &&
          status == other.status &&
          progress == other.progress;

  @override
  int get hashCode => taskId.hashCode ^ status.hashCode ^ progress.hashCode ;
}
