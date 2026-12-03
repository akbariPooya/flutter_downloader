import 'package:downloader/downloader.dart';

class TaskConfig {
  final HealthCheckStrategy? healthCheckStrategy;
  final ConflictStrategy conflictStrategy;
  final CorruptedFileStrategy corruptedFileStrategy;
  final HashAlgorithm? hashAlgorithm;
  final bool allowGetTotalSize;

  TaskConfig({
    this.healthCheckStrategy,
    this.corruptedFileStrategy = CorruptedFileStrategy.delete,
    this.conflictStrategy = ConflictStrategy.duplicate,
    this.hashAlgorithm,
    this.allowGetTotalSize = true,
  });

  static TaskConfig getDefault() {
    return TaskConfig(
      healthCheckStrategy: null,
      corruptedFileStrategy: CorruptedFileStrategy.delete,
      conflictStrategy: ConflictStrategy.duplicate,
      hashAlgorithm: null,
      allowGetTotalSize: true,
    );
  }

  Map toMap() {
    return {
      "conflictStrategy": conflictStrategy.name,
      "healthCheckStrategy": healthCheckStrategy?.name,
      "corruptedFileStrategy": corruptedFileStrategy.name,
      "hashAlgorithm": hashAlgorithm?.name,
      "allowGetTotalSize": allowGetTotalSize,
    };
  }
}
