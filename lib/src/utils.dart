import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:device_info_plus/device_info_plus.dart';

Future<bool> isSdkEqualOrHigher(int sdk) async {
  if (Platform.isIOS) return false;

  final deviceInfo = DeviceInfoPlugin();
  final androidInfo = await deviceInfo.androidInfo;

  return androidInfo.version.sdkInt >= sdk;
}

Future<bool> isOffline() async {
  final connectivityResult = await Connectivity().checkConnectivity();

  return connectivityResult == ConnectivityResult.none;
}
