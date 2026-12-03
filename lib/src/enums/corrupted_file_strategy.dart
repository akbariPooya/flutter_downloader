enum CorruptedFileStrategy {
  none,
  delete;

  static CorruptedFileStrategy fromName(String algorithm) {
    for (var value in CorruptedFileStrategy.values) {
      if (value.name == algorithm) {
        return value;
      }
    }

    throw ArgumentError("The $algorithm is not supported");
  }
}
