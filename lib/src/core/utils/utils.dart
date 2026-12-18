sealed class Utils {
  /// Проверить, является ли файл изображением формата JPEG/JPG
  static bool isValidImageFormat(String filePath) {
    final extension = filePath.toLowerCase().split('.').last;
    return extension == 'jpg' || extension == 'jpeg';
  }
}
