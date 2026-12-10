import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math';

import 'package:downloader/downloader.dart' hide DownloadedItem;
import 'package:downloader/src/db/app_database.dart';
import 'package:downloader/src/exceptions/download_file_not_downloadable_exception.dart';
import 'package:downloader/src/utils.dart';
import 'package:external_path/external_path.dart';
import 'package:flutter_downloader/flutter_downloader.dart' as fd;
import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart' as path;
import 'package:permission_handler/permission_handler.dart';
import 'package:uuid/uuid.dart';

import 'db/download_entity.dart';
import 'download_callback_handler.dart';
import 'downloaded_item.dart';
import 'exceptions/download_connection_exception.dart';
import 'exceptions/download_manager_unknown_exception.dart';
import 'file_resolver.dart';

part 'download_task.dart';
part 'isolate_downloader.dart';

typedef Downloader = Future<String?> Function(String link, String dir, String fileName);

class DownloadManager {
  late final DownloadDao _dao;
  late final Config config;
  late final FileResolver _fileResolver;
  final Map<String, StreamSubscription> _subscriptions = {};
  final _isolateDownloader = IsolateDownloader();

  bool get isInit => fd.FlutterDownloader.initialized;

  DownloadManager({required this.config});

  Stream<DownloadEvent> getStream([String? taskId]) => DownloadEventStreamer.getStream(taskId);

  Future<void> init() async {
    final db = AppDatabase.instance;
    await db.initialize();
    _dao = DownloadDao(db);
    _fileResolver = FileResolver(_dao);

    await _isolateDownloader.initilize();

    DownloadCallbackHandler.onCancelRequested = _cancel;

    if (!isInit) {
      await fd.FlutterDownloader.initialize(debug: true, ignoreSsl: true);
      DownloadCallbackHandler.initialize();
    }
  }

  Future<void> enqueue(DownloadTask task, {bool showNotification = true}) async {
    return await _start(task, (link, dir, fileName) async {
      return await fd.FlutterDownloader.enqueue(
        url: task.link,
        savedDir: dir,
        fileName: task._fileName,
        showNotification: showNotification,
        openFileFromNotification: false,
        saveInPublicStorage: false,
        requiresStorageNotLow: false,
        allowCellular: true,
      );
    });
  }

  Future<void> start(DownloadTask task) async {
    return _start(task, (link, dir, fileanme) async {
      return _isolateDownloader.start(
        link: task.link,
        direName: dir,
        fileName: task._fileName,
        allowGetTotalSize: task.config.allowGetTotalSize,
      );
    });
  }

  Future<void> _start(DownloadTask task, Downloader downloader) async {
    try {
      if (await isOffline()) {
        _error(DownloadConnectionException(task: task, stackTrace: StackTrace.current));
        return;
      }

      if (!await _preventDuplicate(task.link)) {
        _error(ActiveDownloadAlreadyExistsException(task: task, stackTrace: StackTrace.current));
        return;
      }

      if (task.config.conflictStrategy == ConflictStrategy.abort) {
        if (await isExist(task.link)) {
          task._setStatus(DownloadStatus.complete);
          return;
        }
      }

      if (!task._saveInApp && !(await checkPermissions())) {
        _error(DownloadPermissionDeniedException(task: task, stackTrace: StackTrace.current));
        return;
      }

      task._setStatus(DownloadStatus.initialing);

      task._fileName = await _fileResolver.resolveFileName(task.link, task._fileName);

      final savedDir = await _getSavedFileDir(savedDir: task._savedDir, saveInApp: task._saveInApp);

      task._filePath = p.join(savedDir, task._fileName);

      final totalBytes = await _totalBytes(task);
      if (task.config.allowGetTotalSize && totalBytes == null) {
        return;
      }

      final downloadDir = (await path.getTemporaryDirectory()).path;

      if (await isOffline()) {
        _error(DownloadConnectionException(task: task, stackTrace: StackTrace.current));
        return;
      }

      final taskId = await downloader(task.link, downloadDir, task._fileName);

      if (taskId == null) {
        _error(DownloadEnqueueFailedException(task: task, stackTrace: StackTrace.current));
        return;
      }

      task._taskId = taskId;

      await _insertEntity(
        task: task,
        tempPath: p.join(downloadDir, task._fileName),
        totalBytes: totalBytes,
      );

      _listStream(task);
    } catch (e) {
      if (task._taskId != null) {
        await _cancel(task._taskId!);
      }
      _error(DownloadManagerUnknownException(task: task, stackTrace: StackTrace.current));
    }
  }

  Future<bool> isExist(String url) async {
    final entity = await _dao.get(link: url);
    if (entity == null) return false;

    if (!(await File(entity.filePath).exists())) return false;

    return true;
  }

  Future<void> sync() async {
    final tasks = (await fd.FlutterDownloader.loadTasks()) ?? [];

    for (fd.DownloadTask task in tasks) {
      if ([
        DownloadStatus.complete,
        DownloadStatus.failed,
        DownloadStatus.canceled,
        DownloadStatus.running,
        DownloadStatus.paused,
      ].contains(task.status)) {
        final e = await _dao.get(taskId: task.taskId);
        if (e == null) return;

        await _dao.updateTask(task.taskId, task.progress, task.status.index);

        if (task.status == DownloadStatus.running) {
          final t = DownloadTask(
            link: e.link,
            label: e.label,
            fileName: e.fileName,
            savedDir: "",
            hashFile: e.hashFile,
          );

          t._filePath = e.filePath;

          _listStream(t);
        }
      }
    }
  }

  Future<List<DownloadedItem>> history({
    bool showHiddenItems = false,
    bool onlyCompeleted = false,
    String? tag,
    bool? fileExits,
  }) async {
    late final List<DownloadEntity> entities;

    if (onlyCompeleted) {
      entities = await _dao.getCompletedHistory(showHiddenItems: showHiddenItems, tag: tag);
    } else {
      entities = await _dao.all(showHiddenItems: showHiddenItems, tag: tag);
    }

    if (fileExits != null) {
      for (var i = 0; i < entities.length; i++) {
        final e = entities[i];
        if (!await File(e.filePath).exists()) {
          entities.removeAt(i);
        }
      }
    }

    return entities.map((e) => DownloadedItem.fromEntity(e)).toList();
  }

  Future<void> delete(int id) async {
    final e = await _dao.get(id: id);
    if (e != null) {
      _cancel(e.taskId);
      await _dao.delete(id: id);
      final file = File(e.filePath);
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  Future<void> pause(DownloadTask downloadTask) async {
    if (downloadTask._taskId == null) return;
    _pause(downloadTask._taskId!);
  }

  Future<void> resume(DownloadTask downloadTask) async {
    if (downloadTask._taskId == null) return;
    await fd.FlutterDownloader.resume(taskId: downloadTask._taskId!);
  }

  Future<void> cancel(DownloadTask downloadTask) async {
    if (downloadTask._taskId == null) return;
    _cancel(downloadTask._taskId!);
  }

  Future<void> _cancel(String taskId) async {
    await fd.FlutterDownloader.cancel(taskId: taskId);
    _isolateDownloader.cancel(taskId);
  }

  Future<void> _pause(String taskId) async {
    await fd.FlutterDownloader.pause(taskId: taskId);
    _isolateDownloader.pause(taskId);
  }

  Future<bool> requestPermissions() async {
    if (await isSdkEqualOrHigher(29)) {
      return true;
    }

    return (await Permission.storage.request()).isGranted;
  }

  Future<bool> checkPermissions() async {
    if (await isSdkEqualOrHigher(29)) {
      return true;
    }

    if (!(await Permission.storage.status.isGranted)) {
      return false;
    }

    return true;
  }

  Future<String> _getSavedFileDir({required bool saveInApp, String? savedDir}) async {
    if (savedDir != null && Directory(savedDir).isAbsolute) {
      return savedDir;
    }

    if (saveInApp) {
      final supportDir = (await path.getApplicationSupportDirectory()).path;

      final dir = Directory(p.join(supportDir, 'downloads'));

      if (!(await dir.exists())) {
        await dir.create(recursive: true);
      }

      return p.join(dir.path, savedDir);
    }

    if (Platform.isAndroid) {
      var path = await ExternalPath.getExternalStoragePublicDirectory(
        ExternalPath.DIRECTORY_DOWNLOAD,
      );
      if (config.baseSaveDir != null) {
        path = p.join(path, config.baseSaveDir);
      }

      return p.join(path, savedDir);
    }

    final dir = (await path.getApplicationDocumentsDirectory()).path;

    return p.join(dir, savedDir);
  }

  Future<int?> _getTotalBytes(DownloadTask task) async {
    try {
      final res = await http.head(Uri.parse(task.link));
      final length = res.headers[HttpHeaders.contentLengthHeader];
      return length == null ? -1 : int.parse(length);
    } catch (e) {
      _error(DownloadConnectionException(task: task));
      return null;
    }
  }

  Future<DownloadEntity> _insertEntity({
    required DownloadTask task,
    required String tempPath,
    required int? totalBytes,
  }) async {
    String? relativePath;

    if (task._savedDir?.isNotEmpty ?? false) {
      relativePath = p.join(config.baseSaveDir ?? '', task._savedDir);
    }

    final entity = DownloadEntity(
      status: DownloadStatus.enqueued.index,
      taskId: task._taskId!,
      link: task.link,
      label: task.label,
      filePath: task._filePath,
      relativePath: relativePath,
      totalBytes: totalBytes,
      progress: 0,
      fileName: task._filePath,
      tempPath: tempPath,
      hashFile: task.hashFile,
      saveGallery: task.saveGallery,
      config: task.config,
      createdAt: DateTime.now(),
      hidden: task.hidden,
      tag: task.tag,
      saveInApp: task._saveInApp,
    );

    await _dao.insert(entity);
    return entity;
  }

  void _listStream(DownloadTask task) {
    final stream = DownloadEventStreamer.getStream();
    final subscription = stream.listen(
      (event) async {
        if (event.taskId != task._taskId) return;

        if (event.errorCode != null) {
          task._setError(event.errorCode!);
        }

        task._setEvent(event);

        // Keep failed after an error-driven cancel so UI still shows the error.
        if (!(task.currentStatus.isFailed && event.status.isCanceled)) {
          task._setStatus(event.status);
        }

        task._setProgress(event.progress);

        if (event.status == DownloadStatus.complete) {
          task._downloadedFile = File(task.filePath);
        }
      },
      onError: (e, s) {
        if (e is! DownloadManagerException) return;
        if (e.task._taskId != task._taskId) return;
        task._setError(e.code);
      },
    );

    _subscriptions[task._taskId!] = subscription;
  }

  Future<bool> _preventDuplicate(String link) async {
    final tasks = (await fd.FlutterDownloader.loadTasks()) ?? [];
    for (var task in tasks) {
      if (task.url != link) continue;
      if (task.status == DownloadStatus.enqueued || task.status == DownloadStatus.running) {
        return false;
      }
    }
    return true;
  }

  Future<void> _onError(String taskId) async {
    final entity = await _dao.get(taskId: taskId);

    if (entity == null) return;

    final file = File(entity.tempPath);
    if (await file.exists()) {
      await file.delete();
    }
  }

  void _error(DownloadManagerException error) {
    DownloadEventStreamer.addError(error);
    error.task._setError(error.code);
  }

  Future<File?> file(String link) async {
    final entity = await _dao.get(link: link);

    if (entity == null) return null;

    return File(entity.filePath);
  }

  Future<bool> checkExist(DownloadTask downloadTask) async {
    final exists = await isExist(downloadTask.link);
    if (!exists) return false;

    final entity = (await _dao.get(link: downloadTask.link))!;

    downloadTask._syncByEntity(entity);

    return true;
  }

  Future<int?> _totalBytes(DownloadTask task) async {
    if (!task.config.allowGetTotalSize) return null;

    final totalBytes = await _getTotalBytes(task);

    if (totalBytes == null) {
      _error(DownloadConnectionException(task: task));
      return null;
    }

    if (totalBytes == -1) {
      _error(DownloadFileNotDownloadableException(task: task));
      return null;
    }

    return totalBytes;
  }
}
