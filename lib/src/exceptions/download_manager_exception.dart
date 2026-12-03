import '../download_manager.dart';

abstract class DownloadManagerException implements Exception {
  final String message;
  final int code;
  final DownloadTask task;
  final StackTrace? stackTrace;

  const DownloadManagerException({
    required this.message,
    required this.code,
    required this.task,
    this.stackTrace,
  });

  @override
  String toString() {
    return '$runtimeType(code: $code, message: $message)';
  }
}
