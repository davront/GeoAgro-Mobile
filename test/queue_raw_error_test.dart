import 'package:agro_employee_public/src/core/queue/upload_queue_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('сырые тексты Dio/dart:io не доходят до экрана', () {
    for (final m in [
      'Unexpected error: SocketException',
      'DioException [connection error]: The connection errored',
      'Connection refused',
      "Failed host lookup: 'api.geoagro.uz'",
      'Connection closed before full header was received',
      'The request connection took longer than 0:00:30 and it was aborted. '
          'timed out',
      'HandshakeException: Handshake error in client',
      '<html><body>502 Bad Gateway</body></html>',
    ]) {
      expect(UploadQueueService.isRawError(m), isTrue, reason: m);
    }
    for (final m in [
      'Serverda xatolik yuz berdi.',
      'Internet bilan boğlanib bölmadi.',
      'Bu INN bilan fermer allaqachon mavjud',
    ]) {
      expect(UploadQueueService.isRawError(m), isFalse, reason: m);
    }
  });
}
