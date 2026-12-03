import 'download_manager_exception.dart';
import 'error_codes.dart';

final class NativeDownloadTaskNotFoundException extends DownloadManagerException {
  const NativeDownloadTaskNotFoundException({
    required super.task,
    super.stackTrace,
  }) : super(
          code: ErrorCodes.NATIVE_DOWNLOAD_TASK_NOT_FOUND,
          message: 'Download task was not found in FlutterDownloader tasks.',
        );
}
