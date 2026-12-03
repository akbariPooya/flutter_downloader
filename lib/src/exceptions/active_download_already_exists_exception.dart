import 'download_manager_exception.dart';
import 'error_codes.dart';

final class ActiveDownloadAlreadyExistsException extends DownloadManagerException {
  const ActiveDownloadAlreadyExistsException({
    required super.task,
    super.stackTrace,
  }) : super(
          code: ErrorCodes.ACTIVE_DOWNLOAD_ALREADY_EXISTS,
          message: 'An active download task already exists for this link.',
        );
}
