class DownloadConfig {
  static late UsefulPath paths;
}

class UsefulPath {
  String applicationCacheDirectory;
  String applicationDocumentsDirectory;
  String applicationSupportDirectory;
  String temporaryDirectory;

  UsefulPath({
    required this.applicationCacheDirectory,
    required this.applicationDocumentsDirectory,
    required this.applicationSupportDirectory,
    required this.temporaryDirectory,
  });
}
