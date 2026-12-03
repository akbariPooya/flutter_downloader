import 'download_manager_exception.dart';
import 'error_codes.dart';

final class DownloadPermissionDeniedException extends DownloadManagerException {
  const DownloadPermissionDeniedException({
    required super.task,
    super.stackTrace,
  }) : super(
          code: ErrorCodes.DOWNLOAD_PERMISSION_DENIED,
          message: 'Required storage/media permissions are not granted.',
        );
}
