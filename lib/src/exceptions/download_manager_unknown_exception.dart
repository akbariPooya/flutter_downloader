import 'package:downloader/downloader.dart';

class DownloadManagerUnknownException extends DownloadManagerException {
  const DownloadManagerUnknownException({required super.task, super.stackTrace})
    : super(code: ErrorCodes.DOWNLOAD_UNKNOW_ERROR, message: 'Unknown error corrected');

  @override
  String toString() {
    return '$runtimeType(code: $code, message: $message)';
  }
}
