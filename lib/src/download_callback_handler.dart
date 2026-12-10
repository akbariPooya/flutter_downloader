import 'dart:async';
import 'dart:isolate';
import 'dart:ui';

import 'package:downloader/src/download_handler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_downloader/flutter_downloader.dart';

import 'download_event.dart';

class DownloadEventStreamer {
  static final _controller = StreamController<DownloadEvent>.broadcast();

  static Stream<DownloadEvent> getStream([String? taskId]) {
    if (taskId == null) return _controller.stream;
    return _controller.stream.where((event) => event.taskId == taskId);
  }

  static void addError(Object error, [StackTrace? stackTrace]) {
    _controller.addError(error, stackTrace);
  }

  static void add(DownloadEvent event) {
    _controller.add(event);
  }
}

@pragma('vm:entry-point')
class DownloadCallbackHandler {
  static final ReceivePort _port = ReceivePort();
  static final _handler = DownloadHandler();
  static Future<void> Function(String taskId)? onCancelRequested;

  @pragma('vm:entry-point')
  static void downloadCallback(String id, int status, int progress) {
    WidgetsFlutterBinding.ensureInitialized();

    final SendPort? send = IsolateNameServer.lookupPortByName('downloader_send_port');
    send?.send([id, status, progress]);
  }

  static Future<void> localDownloadCallback(
    String id,
    int status,
    int progress,
    int? errorCode,
  ) async {
    final failed = await _handler.downloadCallback(id, status, progress, errorCode);
    if (failed) return;

    final e = DownloadEvent(
      taskId: id,
      statusInt: status,
      progress: progress / 100,
      errorCode: errorCode,
    );
    DownloadEventStreamer._controller.add(e);
  }

  static Future<void> initialize() async {
    IsolateNameServer.removePortNameMapping('downloader_send_port');
    IsolateNameServer.registerPortWithName(_port.sendPort, 'downloader_send_port');
    FlutterDownloader.registerCallback(downloadCallback);

    _port.listen((event) async {
      final failed = await _handler.downloadCallback(event[0], event[1], event[2], null);
      if (failed) return;

      final e = DownloadEvent(taskId: event[0], statusInt: event[1], progress: event[2] / 100);
      DownloadEventStreamer._controller.add(e);
    });
  }
}
