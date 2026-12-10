part of 'download_manager.dart';

Future<void> downloadIsolateEntry(SendPort mainSendPort) async {
  final receivePort = ReceivePort();
  mainSendPort.send(receivePort.sendPort);
  int timeout = 120; //secconds
  bool deleteIfTimeout = true;
  final timeoutTimers = <String, Timer>{};

  // ─────────────────────────────
  // State
  // ─────────────────────────────
  final runningTasks = <String>[];

  final subscriptions = <String, StreamSubscription>{};
  final files = <String, File>{};
  final sinks = <String, IOSink>{};

  final progresses = <String, int>{};
  final lastReportedTime = <String, int>{};

  // ─────────────────────────────
  // Helper: send update to main isolate
  // ─────────────────────────────
  void emit(String taskId, DownloadStatus status, int progress, [int? errorCode]) {
    mainSendPort.send(
      jsonEncode({
        'taskId': taskId,
        'status': status.index,
        'progress': progress,
        'errorCode': errorCode,
      }),
    );
  }

  // ─────────────────────────────
  // Cleanup state for a task
  // ─────────────────────────────
  void cleanup(String taskId) {
    files.remove(taskId);
    sinks.remove(taskId);
    subscriptions.remove(taskId);
    progresses.remove(taskId);
    lastReportedTime.remove(taskId);
    runningTasks.remove(taskId);
    timeoutTimers[taskId]?.cancel();
  }

  // ─────────────────────────────
  // File sink handling
  // ─────────────────────────────
  Future<IOSink> createSink(File file, bool resume, int? totalBytes) async {
    if (!await file.exists()) {
      return file.openWrite(mode: FileMode.write);
    }

    final shouldAppend = resume && totalBytes != null && totalBytes > await file.length();

    if (shouldAppend) {
      return file.openWrite(mode: FileMode.append);
    }

    await file.delete();
    return file.openWrite(mode: FileMode.write);
  }

  // ─────────────────────────────
  // HTTP metadata
  // ─────────────────────────────
  Future<int?> getTotalBytes(String url) async {
    try {
      final res = await http.head(Uri.parse(url));
      final length = res.headers[HttpHeaders.contentLengthHeader];
      return int.tryParse(length ?? '');
    } catch (e) {
      return -1;
    }
  }

  // ─────────────────────────────
  // return ErrorCode
  // ─────────────────────────────
  int getErrorCode(Object e) {
    if (e is HttpException) {
      return ErrorCodes.DOWNLOAD_CONNECTION_FAILED;
    }
    return ErrorCodes.DOWNLOAD_UNKNOW_ERROR;
  }

  // ─────────────────────────────
  // Timeout
  // ─────────────────────────────
  void startTimeoutCheker(String taskId) {
    timeoutTimers[taskId]?.cancel();
    timeoutTimers[taskId] = Timer(Duration(seconds: timeout), () async {
      sinks[taskId]?.close();
      subscriptions[taskId]?.cancel();
      if (deleteIfTimeout) {
        await files[taskId]?.delete();
      }
      cleanup(taskId);
      emit(taskId, DownloadStatus.failed, progresses[taskId] ?? 0);
    });
  }

  Future<int?> handleTotalBytes(bool allowGetTotalSize, String taskId, String link) async {
    if (!allowGetTotalSize) return null;

    final totalBytes = await getTotalBytes(link);

    if (totalBytes == null) {
      emit(taskId, DownloadStatus.failed, 0, ErrorCodes.DOWNLOAD_FILE_NOT_DOWNLOADABLE_FAILED);
      cleanup(taskId);
      return null;
    }

    if (totalBytes == -1) {
      emit(taskId, DownloadStatus.failed, 0, ErrorCodes.DOWNLOAD_CONNECTION_FAILED);
      cleanup(taskId);
      return null;
    }

    return totalBytes;
  }

  // ─────────────────────────────
  // Download logic
  // ─────────────────────────────
  Future<void> download({
    required String link,
    required String taskId,
    required String fileName,
    required String dirName,
    required bool allowGetTotalSize,
    required bool resume,
  }) async {
    int downloadedBytes = 0;
    progresses[taskId] = 0;

    emit(taskId, DownloadStatus.running, 0);

    try {
      final totalBytes = await handleTotalBytes(allowGetTotalSize, taskId, link);
      if (allowGetTotalSize && totalBytes == null) {
        return;
      }

      final file = File(p.join(dirName, fileName));
      files[taskId] = file;

      final sink = await createSink(file, resume, totalBytes);
      sinks[taskId] = sink;

      final request = await HttpClient().getUrl(Uri.parse(link));

      if (resume) {
        downloadedBytes = await file.length();
        request.headers.set(HttpHeaders.rangeHeader, 'bytes=$downloadedBytes-');
      }

      final response = await request.close();

      if (resume && response.statusCode != HttpStatus.partialContent) {
        emit(taskId, DownloadStatus.failed, 0);
        cleanup(taskId);
        return;
      }

      subscriptions[taskId] = response.listen(
        (chunk) {
          sink.add(chunk);

          downloadedBytes += chunk.length;

          late final int progress;
          if (totalBytes == null) {
            progress = 0;
          } else {
            progress = min(100, ((downloadedBytes / totalBytes) * 100).toInt());
          }

          progresses[taskId] = progress;

          final now = DateTime.now().millisecondsSinceEpoch;
          final last = lastReportedTime[taskId] ?? 0;

          if (now - last > 300) {
            lastReportedTime[taskId] = now;
            emit(taskId, DownloadStatus.running, progress);
          }

          startTimeoutCheker(taskId);
        },
        onError: (e, s) async {
          await sink.flush();
          await sink.close();
          emit(taskId, DownloadStatus.failed, progresses[taskId] ?? 0, getErrorCode(e));
          cleanup(taskId);
        },
        onDone: () async {
          await sink.flush();
          await sink.close();
          progresses[taskId] = 100;
          emit(taskId, DownloadStatus.complete, 100);
          cleanup(taskId);
        },
        cancelOnError: true,
      );
    } catch (e) {
      await sinks[taskId]?.flush();
      await sinks[taskId]?.close();
      emit(taskId, DownloadStatus.failed, progresses[taskId] ?? 0, getErrorCode(e));
      cleanup(taskId);
    }
  }

  // ─────────────────────────────
  // Task control
  // ─────────────────────────────
  Future<void> cancel(String taskId) async {
    await subscriptions[taskId]?.cancel();
    sinks[taskId]?.close();
    await files[taskId]?.delete();

    emit(taskId, DownloadStatus.canceled, progresses[taskId] ?? 0);
    cleanup(taskId);
  }

  void pause(String taskId) {
    sinks[taskId]?.close();
    subscriptions[taskId]?.cancel();

    emit(taskId, DownloadStatus.paused, progresses[taskId] ?? 0);
    cleanup(taskId);
  }

  // ─────────────────────────────
  // Message handler
  // ─────────────────────────────
  receivePort.listen((data) async {
    if (data is SendPort) {
      mainSendPort = data;
      return;
    }

    final msg = jsonDecode(data);
    final action = msg['action'];
    final taskId = msg['taskId'];

    switch (action) {
      case 'pause':
        pause(taskId);
        break;

      case 'pauseAll':
        for (final id in List.from(runningTasks)) {
          pause(id);
        }
        break;

      case 'cancel':
        cancel(taskId);
        break;

      case 'cancelAll':
        for (final id in List.from(runningTasks)) {
          cancel(id);
        }
        break;

      case 'start':
        final id = msg['taskId'];
        runningTasks.add(id);

        await download(
          link: msg['link'],
          taskId: id,
          fileName: msg['fileName'],
          dirName: msg['direName'],
          resume: msg['resume'],
          allowGetTotalSize: msg['allowGetTotalSize'],
        );
        break;
    }
  });
}

class IsolateDownloader {
  late SendPort _isolateSendPort;
  final Completer<void> _ready = Completer();

  Future<void> initilize() async {
    final receivePort = ReceivePort();

    await Isolate.spawn(downloadIsolateEntry, receivePort.sendPort);

    receivePort.listen((data) {
      if (data is SendPort) {
        _isolateSendPort = data;
        _ready.complete();
        return;
      }

      final signal = jsonDecode(data);
      _listener(signal['taskId'], signal['status'], signal['progress'], signal['errorCode']);
    });

    await _ready.future;
  }

  String? start({
    required String link,
    required String fileName,
    required String direName,
    required bool allowGetTotalSize,
  }) {
    return _start(
      link: link,
      fileName: fileName,
      direName: direName,
      resume: false,
      allowGetTotalSize: allowGetTotalSize,
    );
  }

  String? resume({
    required String link,
    required String fileName,
    required String direName,
    required bool allowGetTotalSize,
  }) {
    return _start(
      link: link,
      fileName: fileName,
      direName: direName,
      resume: true,
      allowGetTotalSize: allowGetTotalSize,
    );
  }

  String? _start({
    required String link,
    required String fileName,
    required String direName,
    required bool resume,
    required bool allowGetTotalSize,
  }) {
    if (!_ready.isCompleted) return null;

    final taskId = const Uuid().v4();

    _isolateSendPort.send(
      jsonEncode({
        'action': 'start',
        'link': link,
        'taskId': taskId,
        'fileName': fileName,
        'direName': direName,
        'resume': resume,
        'allowGetTotalSize': allowGetTotalSize,
      }),
    );

    return taskId;
  }

  void sentToIsolate(String action, [Map<String, dynamic>? params]) {
    if (!_ready.isCompleted) return;

    final map = <String, dynamic>{'action': action};

    if (params != null) {
      map.addAll(params);
    }

    _isolateSendPort.send(jsonEncode(map));
  }

  void pauseAll() {
    sentToIsolate('pauseAll');
  }

  void pause(String taskId) {
    sentToIsolate('pause', {'taskId': taskId});
  }

  void cancelAll() {
    sentToIsolate('cancelAll');
  }

  void cancel(String taskId) {
    sentToIsolate('cancel', {'taskId': taskId});
  }

  void _listener(String id, int status, int progress, int? errorCode) {
    DownloadCallbackHandler.localDownloadCallback(id, status, progress, errorCode);
  }
}
