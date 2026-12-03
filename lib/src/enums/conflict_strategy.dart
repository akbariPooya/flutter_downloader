enum ConflictStrategy {
  abort,
  // replace,
  duplicate;

  static ConflictStrategy? tryFromName(String? algorithm) {
    try {
      return fromName(algorithm!);
    } catch (e) {
      return null;
    }
  }

  static ConflictStrategy fromName(String algorithm) {
    for (var value in ConflictStrategy.values) {
      if (value.name == algorithm) {
        return value;
      }
    }

    throw ArgumentError("The $algorithm is not supported");
  }
}
