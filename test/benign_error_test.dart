import 'dart:io';

import 'package:agro_employee_public/src/core/setting/runner.dart';
import 'package:dio/dio.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final req = RequestOptions(path: '/');

  test('сетевые и ожидаемые ошибки окружения — benign', () {
    expect(isBenignError(const SocketException('reset by peer')), isTrue);
    expect(isBenignError(const HttpException('Connection closed')), isTrue);
    expect(
        isBenignError(DioException(
            requestOptions: req, type: DioExceptionType.connectionError)),
        isTrue);
    expect(
        isBenignError(PlatformException(
            code: 'firebase_remote_config',
            message: 'Unable to connect to the server')),
        isTrue);
    expect(isBenignError(PlatformException(code: 'camera_access_denied')),
        isTrue);
    expect(
        isBenignError(PlatformException(
            code: 'Invalid markerId',
            message: 'hideInfoWindow called with invalid markerId')),
        isTrue);
  });

  test('null-check только из _handleContextMenuOnScroll', () {
    Object? nullCheck() {
      try {
        Object? v;
        return v!;
      } catch (e) {
        return e;
      }
    }

    final e = nullCheck()!;
    expect(
        isBenignError(
            e,
            StackTrace.fromString(
                '#0 EditableTextState._handleContextMenuOnScroll')),
        isTrue);
    expect(isBenignError(e, StackTrace.fromString('#0 EditVM.save')), isFalse);
  });

  test('настоящие баги остаются fatal', () {
    expect(isBenignError(StateError('ref after unmount')), isFalse);
    expect(isBenignError(PlatformException(code: 'already_active')), isFalse);
    expect(
        isBenignError(DioException(
            requestOptions: req,
            type: DioExceptionType.badResponse,
            response: Response(requestOptions: req, statusCode: 500))),
        isFalse);
    expect(
        isBenignError(
            const PathNotFoundException('/cache/x.jpg', OSError('', 2))),
        isFalse);
  });
}
