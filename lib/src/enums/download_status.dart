enum DownloadStatus {
  undefined,
  enqueued,
  running,
  complete,
  failed,
  canceled,
  paused,
  initialing,
  idle;

  bool get isUndefined => this == DownloadStatus.undefined;

  bool get isEnqueued => this == DownloadStatus.enqueued;

  bool get isRunning => this == DownloadStatus.running;

  bool get isComplete => this == DownloadStatus.complete;

  bool get isFailed => this == DownloadStatus.failed;

  bool get isCanceled => this == DownloadStatus.canceled;

  bool get isPaused => this == DownloadStatus.paused;

  bool get isInitialing => this == DownloadStatus.initialing;

  bool get isIdle => this == DownloadStatus.idle;

  bool get isDownloading => isEnqueued || isInitialing || isRunning;

  bool get isFinished => isComplete || isFailed || isCanceled;

  bool get canStart => isUndefined || isFailed || isCanceled || isIdle;

  bool get canPause => isRunning || isInitialing;

  bool get canResume => isPaused;

  bool get canRetry => isFailed || isCanceled;

  bool get hasProgress => isRunning || isInitialing;

  factory DownloadStatus.fromInt(int value) {
    switch (value) {
      case 0:
        return DownloadStatus.undefined;
      case 1:
        return DownloadStatus.enqueued;
      case 2:
        return DownloadStatus.running;
      case 3:
        return DownloadStatus.complete;
      case 4:
        return DownloadStatus.failed;
      case 5:
        return DownloadStatus.canceled;
      case 6:
        return DownloadStatus.paused;
      case 7:
        return DownloadStatus.initialing;
      case 8:
        return DownloadStatus.idle;
      default:
        throw ArgumentError('Invalid value: $value');
    }
  }
}
