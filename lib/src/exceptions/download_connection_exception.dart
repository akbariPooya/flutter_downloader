import 'download_manager_exception.dart';
import 'error_codes.dart';

final class DownloadConnectionException extends DownloadManagerException {


  const DownloadConnectionException({
    required super.task,
    super.stackTrace,
  }) : super(
    code: ErrorCodes.DOWNLOAD_CONNECTION_FAILED,
    message: 'Http Connection Error.',
  );


}
