import 'download_manager_exception.dart';
import 'error_codes.dart';

final class DownloadFileNotDownloadableException extends DownloadManagerException {
  const DownloadFileNotDownloadableException({required super.task, super.stackTrace})
    : super(
        code: ErrorCodes.DOWNLOAD_FILE_NOT_DOWNLOADABLE_FAILED,
        message: 'Not Downloadable task',
      );
}
