import 'download_manager_exception.dart';
import 'error_codes.dart';

final class DownloadEntityNotFoundException extends DownloadManagerException {
  const DownloadEntityNotFoundException({
    required super.task,
    super.stackTrace,
  }) : super(
          code: ErrorCodes.DOWNLOAD_ENTITY_NOT_FOUND,
          message: 'Download entity was not found in local database.',
        );
}
