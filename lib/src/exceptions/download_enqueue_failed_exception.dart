import 'download_manager_exception.dart';
import 'error_codes.dart';

final class DownloadEnqueueFailedException extends DownloadManagerException {


  const DownloadEnqueueFailedException({
    required super.task,
    super.stackTrace,
  }) : super(
    code: ErrorCodes.DOWNLOAD_ENQUEUE_FAILED,
    message: 'Failed to enqueue download task.',
  );


}
