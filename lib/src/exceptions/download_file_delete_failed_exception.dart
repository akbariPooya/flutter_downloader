import 'download_manager_exception.dart';
import 'error_codes.dart';

final class DownloadFileDeleteFailedException extends DownloadManagerException {
  const DownloadFileDeleteFailedException({
    required super.task,
    super.stackTrace,
  }) : super(
          code: ErrorCodes.DOWNLOAD_FILE_DELETE_FAILED,
          message: 'Failed to delete download file.',
        );
}
