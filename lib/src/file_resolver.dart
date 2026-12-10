import 'dart:async';
import 'dart:io';

import 'package:android_media_store/android_media_store.dart';
import 'package:downloader/src/utils.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart' as path;

import 'db/download_entity.dart';

class FileResolver {
  final DownloadDao _dao;
  late final AndroidMediaStore mediaStore;

  FileResolver(this._dao) {
    mediaStore = AndroidMediaStore.instance;
  }

  Future<String> resolveFileName(String link, String fileName) async {
    var entity = await _dao.get(link: link);

    if (entity != null) {
      fileName = _nextDuplicateFileName(entity.fileName);
    }
    return fileName;
  }

  Future<String> _saveInApp(File tempFile, DownloadEntity entity) async {
    await _ensureParentDirectoryExists(entity.filePath);

    return await _copy(tempFile, entity.filePath, entity, fileName: entity.fileName);
  }

  Future<String?> _saveInDownlaods(File tempFile, DownloadEntity entity) async {
    if (!(await isSdkEqualOrHigher(29))) {
      await _ensureParentDirectoryExists(entity.filePath);
      return await _copy(tempFile, entity.filePath, entity, fileName: entity.fileName);
    }

    try {
      final targetRelativePath = p.join("Download", entity.relativePath);

      final String? createdUri = await mediaStore.copyMediaFileToRelative(
        tempFile.path,
        entity.fileName,
        relativePath: targetRelativePath,
      );

      if (createdUri == null) {
        return null;
      }

      final filePath = p.join("storage", "emulated", "0", targetRelativePath, entity.fileName);

      return filePath;
    } catch (e) {
      return null;
    }
  }

  Future<void> resolveDownloadedFile(DownloadEntity entity) async {
    final tempFile = await _existingTempFile(entity.fileName);

    if (tempFile == null) return;

    String copiedOnPath;

    if (entity.saveInApp) {
      copiedOnPath = await _saveInApp(tempFile, entity);
    } else {
      final path = await _saveInDownlaods(tempFile, entity);

      if (path == null) return;

      copiedOnPath = path;
    }

    await _updateEntity(entity, copiedOnPath);

    await tempFile.delete();
  }

  Future<File?> _existingTempFile(String fileName) async {
    final tempDir = (await path.getTemporaryDirectory()).path;

    final tempFile = File(p.join(tempDir, fileName));

    return await tempFile.exists() ? tempFile : null;
  }

  Future<void> _ensureParentDirectoryExists(String filePath) async {
    final dir = Directory(p.dirname(filePath));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
  }

  Future<String> _copy(
    File tempFile,
    String filePath,
    DownloadEntity entity, {
    String? fileName,
    bool applyTimestamp = false,
  }) async {
    if (fileName != null) {
      filePath = p.join(p.dirname(filePath), fileName);
    }

    try {
      await tempFile.copy(filePath);
      return filePath;
    } on PathExistsException catch (r) {
      if (r.osError?.errorCode != 17) rethrow;

      if (applyTimestamp) {
        filePath = _appendTimestamp(filePath);
      } else {
        filePath = await _nextDuplicateFilePath(entity);
      }

      return await _copy(tempFile, filePath, entity, fileName: fileName, applyTimestamp: true);
    }
  }

  String _appendTimestamp(String filePath) {
    final basename = p.basenameWithoutExtension(filePath);
    final extension = p.extension(filePath);
    final dir = p.dirname(filePath);
    final now = (DateTime.now().toUtc()).millisecondsSinceEpoch ~/ 1000;
    return p.join(dir, "$basename-$now$extension");
  }

  String _nextDuplicateFileName(String fileName) {
    final extension = p.extension(fileName);
    final baseName = p.basenameWithoutExtension(fileName);

    final match = RegExp(r'^(.*)_\((\d+)\)$').firstMatch(baseName);

    if (match != null) {
      final originalName = match.group(1)!;
      final currentIndex = int.parse(match.group(2)!);
      return '${originalName}_(${currentIndex + 1})$extension';
    }

    return '${baseName}_(2)$extension';
  }

  Future<String> _nextDuplicateFilePath(DownloadEntity entity) async {
    final e = await _dao.get(path: entity.link);
    if (e != null) {
      var fileName = e.fileName;
      fileName = _nextDuplicateFileName(fileName);
      return p.join(p.dirname(entity.filePath), fileName);
    }
    return entity.filePath;
  }

  Future<void> _updateEntity(DownloadEntity entity, String newFilePath) async {
    if (newFilePath == entity.filePath) return;
    entity.filePath = newFilePath;
    await _dao.update(entity);
  }
}
