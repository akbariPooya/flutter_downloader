enum HashAlgorithm {
  sha256,
  sha1,
  sha512,
  md5;

  static HashAlgorithm? tryFromName(String? algorithm) {
    try {
      return fromName(algorithm!);
    } catch (e) {
      return null;
    }
  }

  static HashAlgorithm fromName(String algorithm) {
    for (var alog in HashAlgorithm.values) {
      if (alog.name == algorithm) {
        return alog;
      }
    }

    throw ArgumentError("The $algorithm is not supported");
  }
}
