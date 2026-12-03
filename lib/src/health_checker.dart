import 'dart:io';

import 'package:crypto/crypto.dart' as crypto;

import 'db/download_entity.dart';
import 'enums/hash_algorithm.dart';

class HealthChecker {
  final DownloadEntity entity;

  HealthChecker(this.entity);

  Future<bool> checkSize() async {
    final file = File(entity.filePath);

    return await file.length() == entity.totalBytes;
  }

  Future<bool> checkHashFile({HashAlgorithm hashAlg = HashAlgorithm.sha256}) async {
    if (entity.hashFile == null) return false;

    final file = File(entity.filePath);

    late String hash;

    switch (hashAlg) {
      case HashAlgorithm.sha1:
        hash = await _createHash(crypto.sha1, file);
        break;
      case HashAlgorithm.sha256:
        hash = await _createHash(crypto.sha256, file);
        break;
      case HashAlgorithm.sha512:
        hash = await _createHash(crypto.sha512, file);
        break;
      case HashAlgorithm.md5:
        hash = await _createHash(crypto.md5, file);
        break;
    }

    return hash.toLowerCase() == entity.hashFile!.toLowerCase();
  }

  Future<String> _createHash(crypto.Hash hash, File file) async {
    return (await hash.bind(file.openRead()).first).toString();
  }
}
