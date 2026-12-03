import 'enums/corrupted_file_strategy.dart';
import 'enums/health_check_strategy.dart';

class Config {
  final HealthCheckStrategy healthCheckStrategy;
  final CorruptedFileStrategy corruptedFileStrategy;
  final String? baseSaveDir;

  Config({
    this.healthCheckStrategy = HealthCheckStrategy.checkSize,
    this.corruptedFileStrategy = CorruptedFileStrategy.delete,
    this.baseSaveDir,
  });
}
