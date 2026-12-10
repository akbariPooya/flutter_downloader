part of 'download_manager.dart';

class DownloadTask {
  final String link;
  final String? label;
  final String? hashFile;
  late final TaskConfig config;
  final bool saveGallery;
  final bool hidden;
  final String? tag;

  int? _messageCode;
  double _progress = 0;
  File? _downloadedFile;

  // String? _messageMessage;
  String? _taskId;
  late final bool _saveInApp;
  late String _filePath;
  late String _fileName;
  late final String? _savedDir;

  String get filePath => _filePath;

  int? get messageCode => _messageCode;

  File? get downloadedFile => _downloadedFile;

  // String? get messageMessage => _messageMessage;

  final _progressController = StreamController<double>.broadcast();
  final _eventController = StreamController<DownloadEvent>.broadcast();
  final _statusController = StreamController<DownloadStatus>.broadcast();

  Stream<DownloadStatus> get statusStream => _statusController.stream;

  Stream<double> get progressStream => _progressController.stream;

  Stream<DownloadEvent> get event => _eventController.stream;

  DownloadStatus _status = DownloadStatus.undefined;

  DownloadStatus get currentStatus => _status;

  double get currentProgress => _progress;

  DownloadTask({
    required this.link,
    this.hashFile,
    this.label,
    String? fileName,
    String? savedDir,
    bool saveInApp = false,
    this.saveGallery = false,
    this.hidden = false,
    this.tag,
    TaskConfig? config,
  }) {
    _setStatus(DownloadStatus.idle);
    this.config = config ?? TaskConfig.getDefault();
    _saveInApp = saveInApp;

    // _fileName = _getFileNameFromLink(link);
    // if (fileName != null && fileName.trim().isNotEmpty) {
    //   _fileName = _sanitizeFileName(fileName, fallbackExtension: p.extension(_fileName));
    // }

    _fileName = fileName ?? _getFileNameFromLink(link);

    _savedDir = savedDir;
  }

  String _getFileNameFromLink(String url) {
    return Uri.decodeFull(url).split('/').last;
  }

  void dispose() {
    _statusController.close();
  }

  void _setStatus(DownloadStatus status) {
    _status = status;
    _statusController.add(_status);
  }

  void _setProgress(double progress) {
    _progress = progress;
    _progressController.add(_progress);
  }

  void _setEvent(DownloadEvent event) {
    _eventController.add(event);
  }

  bool _checkOwnError(DownloadManagerException e) {
    return e.task == this;
  }

  void _setError(int errorCode) {
    _messageCode = errorCode;
    _setStatus(DownloadStatus.failed);
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is DownloadTask &&
          runtimeType == other.runtimeType &&
          link == other.link &&
          label == other.label &&
          hashFile == other.hashFile &&
          config == other.config &&
          _taskId == other._taskId &&
          _saveInApp == other._saveInApp &&
          _filePath == other._filePath &&
          _fileName == other._fileName &&
          _savedDir == other._savedDir;

  @override
  int get hashCode =>
      link.hashCode ^
      label.hashCode ^
      hashFile.hashCode ^
      config.hashCode ^
      _taskId.hashCode ^
      _saveInApp.hashCode ^
      _filePath.hashCode ^
      _fileName.hashCode ^
      _savedDir.hashCode;

  void _syncByEntity(DownloadEntity entity) {
    _downloadedFile = File(entity.filePath);
    _taskId = entity.taskId;
    _fileName = entity.fileName;
    _filePath = entity.filePath;
    _setStatus(DownloadStatus.complete);
    _setProgress(1.0);
    _setEvent(
      DownloadEvent(
        taskId: entity.taskId,
        statusInt: entity.status.index,
        progress: entity.progress,
      ),
    );
  }

  String _sanitizeFileName(String fileName, {String? fallbackExtension}) {
    var name = fileName.trim();

    name = name.replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1F]'), '');

    name = name.replaceAll(RegExp(r'\s+'), '-');

    final existingExt = p.extension(name);

    if (existingExt.isEmpty && fallbackExtension != null && fallbackExtension.isNotEmpty) {
      final extWithDot =
          fallbackExtension.startsWith('.') ? fallbackExtension : '.$fallbackExtension';
      name = '$name$extWithDot';
    }

    return name;
  }
}
