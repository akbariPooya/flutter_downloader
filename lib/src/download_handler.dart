import 'dart:async';
import 'dart:io';

import 'package:downloader/downloader.dart';
import 'package:downloader/src/db/app_database.dart';

// import 'package:flutter/foundation.dart';
import 'package:flutter_downloader/flutter_downloader.dart';

// import 'package:flutter_image_gallery_saver/flutter_image_gallery_saver.dart';
import 'package:media_scanner/media_scanner.dart';
import 'package:path/path.dart' as p;

import 'db/download_entity.dart';
import 'file_resolver.dart';
import 'health_checker.dart';

class DownloadHandler {
  late final DownloadDao _dao;
  late final FileResolver _fileResolver;

  // late final ImageGallerySaver _imageGallerySaver;

  DownloadHandler() {
    // _imageGallerySaver = ImageGallerySaver();
    _dao = DownloadDao(AppDatabase.instance);
    _fileResolver = FileResolver(_dao);
  }

  Future<void> downloadCallback(String taskId, int statusInt, int progress, int? errorCode) async {
    await _dao.updateTask(taskId, progress, statusInt);

    final status = DownloadStatus.fromInt(statusInt);

    if (status == DownloadStatus.complete) {
      await _onDone(taskId);
    }

    if (status == DownloadStatus.canceled) {
      await _onCancel(taskId);
    }

    await Future.delayed(const Duration(seconds: 1));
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

  // Future<void> _onError(String taskId) async {
  //   await _deleteTempFile(taskId);
  // }

  Future<void> _deleteTempFile(String taskId) async {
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

  // Future<void> _saveInGallery(String filePath) async {
  //   try {
  //     await _imageGallerySaver.saveFile(filePath);
  //     debugPrint('File saved successfully!');
  //   } catch (e) {
  //     debugPrint('Error saving file: $e');
  //   }
  // }
}
