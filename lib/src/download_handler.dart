import 'dart:async';
import 'dart:io';

import 'package:downloader/downloader.dart';
import 'package:downloader/src/db/app_database.dart';
import 'package:flutter_downloader/flutter_downloader.dart';
import 'package:media_scanner/media_scanner.dart';
import 'package:path/path.dart' as p;

import 'db/download_entity.dart';
import 'download_callback_handler.dart';
import 'file_resolver.dart';
import 'health_checker.dart';

class DownloadHandler {
  late final DownloadDao _dao;
  late final FileResolver _fileResolver;

  DownloadHandler() {
    _dao = DownloadDao(AppDatabase.instance);
    _fileResolver = FileResolver(_dao);
  }

  /// Returns `true` when a failure was already emitted and the original status must not be forwarded.
  Future<bool> downloadCallback(
    String taskId,
    int statusInt,
    int progress,
    int? errorCode,
  ) async {
    await _dao.updateTask(taskId, progress, statusInt);

    final status = DownloadStatus.fromInt(statusInt);

    try {
      switch (status) {
        case DownloadStatus.complete:
          await _onDone(taskId);
          break;

        case DownloadStatus.canceled:
          await _onCancel(taskId);
          break;

        case DownloadStatus.failed:
          await _onError(taskId);
          break;
        default:
          break;
      }
    } catch (_) {
      await _fail(taskId, progress);
      return true;
    }

    return false;
  }

  Future<void> _fail(String taskId, int progress) async {
    await _dao.updateTask(taskId, progress, DownloadStatus.failed.index);

    final cancel = DownloadCallbackHandler.onCancelRequested;
    if (cancel != null) {
      try {
        await cancel(taskId);
      } catch (_) {}
    } else {
      try {
        await FlutterDownloader.cancel(taskId: taskId);
      } catch (_) {}
    }

    DownloadEventStreamer.add(
      DownloadEvent(
        taskId: taskId,
        statusInt: DownloadStatus.failed.index,
        progress: progress / 100,
        errorCode: ErrorCodes.DOWNLOAD_UNKNOW_ERROR,
      ),
    );
    await _onError(taskId);
  }

  Future<void> _onDone(String taskId) async {
    final entity = await _dao.get(taskId: taskId);

    if (entity == null) {
      await _deleteTempFile(taskId);
      return;
    }

    await _fileResolver.resolveDownloadedFile(entity);

    final isHealth = await _healthCheck(entity);

    if (!isHealth) {
      if (entity.config?.corruptedFileStrategy == CorruptedFileStrategy.delete) {
        await File(entity.filePath).delete();
        return;
      }
    }

    await MediaScanner.loadMedia(path: entity.filePath);
  }

  Future<void> _onCancel(String taskId) async {
    final entity = await _dao.get(taskId: taskId);

    if (entity == null) {
      await _deleteTempFile(taskId);
    }
  }

  Future<bool> _healthCheck(DownloadEntity? entity) async {
    if (entity == null) return false;

    if (!(await File(entity.filePath).exists())) {
      return false;
    }

    final healthChecker = HealthChecker(entity);

    final strategy = entity.config?.healthCheckStrategy;

    if (strategy == null) return true;

    final allowGetTotalSize = entity.config?.allowGetTotalSize ?? true;

    if (strategy == HealthCheckStrategy.checkSize) {
      if (!allowGetTotalSize) return true;
      return await healthChecker.checkSize();
    }

    if (strategy == HealthCheckStrategy.checkHashFile) {
      return await healthChecker.checkHashFile(hashAlg: HashAlgorithm.md5);
    }

    if (strategy == HealthCheckStrategy.both) {
      var result = await healthChecker.checkHashFile();
      if (!allowGetTotalSize) {
        return result;
      }
      return result && await healthChecker.checkSize();
    }

    throw UnsupportedError("The $strategy is not supported yet");
  }

  Future<void> _onError(String taskId) async {
    await _deleteTempFile(taskId);
  }

  Future<void> _deleteTempFile(String taskId) async {
    final entity = await _dao.get(taskId: taskId);
    if (entity != null) {
      final tempFile = File(entity.tempPath);
      if (await tempFile.exists()) {
        await tempFile.delete();
      }
      return;
    }

    final tasks = (await FlutterDownloader.loadTasks()) ?? [];

    for (var task in tasks) {
      if (task.taskId == taskId) {
        final file = File(p.join(task.savedDir, task.filename));
        if (await file.exists()) {
          await file.delete();
        }
        break;
      }
    }
  }
}
