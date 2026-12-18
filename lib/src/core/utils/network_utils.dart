import 'dart:io';
import 'package:connectivity_plus/connectivity_plus.dart';

class NetworkUtils {
  // Check if device has internet connection
  static Future<bool> hasInternetConnection() async {
    try {
      final connectivityResults = await Connectivity().checkConnectivity();
      if (connectivityResults.isEmpty ||
          connectivityResults.contains(ConnectivityResult.none)) {
        return false;
      }

      // Try to reach a reliable host with timeout
      final result = await InternetAddress.lookup('google.com')
          .timeout(Duration(seconds: 5));
      return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
    } catch (e) {
      // If google.com fails, try a different approach
      try {
        final result = await InternetAddress.lookup('8.8.8.8')
            .timeout(Duration(seconds: 3));
        return result.isNotEmpty && result[0].rawAddress.isNotEmpty;
      } catch (e2) {
        // If both fail, assume we have connection if connectivity shows we do
        final connectivityResults = await Connectivity().checkConnectivity();
        return connectivityResults.isNotEmpty &&
            (connectivityResults.contains(ConnectivityResult.wifi) ||
                connectivityResults.contains(ConnectivityResult.mobile) ||
                connectivityResults.contains(ConnectivityResult.ethernet));
      }
    }
  }

  /// Голые цифры номера без страны-кода — то, что бэк ожидает в
  /// phone_number (без +998, без форматирования). Принимает как
  /// "+998901234567", так и уже голые "901234567".
  static String stripCountryCode(String phone) {
    final digitsOnly = phone.replaceAll(RegExp(r'[^\d]'), '');
    // Местный номер — 9 цифр и сам может начинаться с 998 (оператор 99).
    return digitsOnly.length != 9 && digitsOnly.startsWith('998')
        ? digitsOnly.substring(3)
        : digitsOnly;
  }
}
