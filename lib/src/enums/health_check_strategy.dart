enum HealthCheckStrategy {
  checkSize,
  checkHashFile,
  both,
  none;


  static HealthCheckStrategy? tryFromName(String? algorithm) {
    try {
      return fromName(algorithm!);
    } catch (e) {
      return null;
    }
  }


  static HealthCheckStrategy fromName(String algorithm) {
    for (var value in HealthCheckStrategy.values) {
      if (value.name == algorithm) {
        return value;
      }
    }

    throw ArgumentError("The $algorithm is not supported");
  }

}
