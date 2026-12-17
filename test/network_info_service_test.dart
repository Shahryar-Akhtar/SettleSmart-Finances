import 'dart:async';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:homehq/core/services/network_info_service.dart';

void main() {
  group('NetworkInfoService', () {
    test('isNetworkError detects all common network error types', () {
      expect(NetworkInfoService.isNetworkError(const SocketException('failed')), isTrue);
      expect(NetworkInfoService.isNetworkError(TimeoutException('timed out')), isTrue);
      expect(NetworkInfoService.isNetworkError(const HttpException('failed')), isTrue);
      expect(NetworkInfoService.isNetworkError('SocketException: OS Error: Network is unreachable'), isTrue);
      expect(NetworkInfoService.isNetworkError('HandshakeException: Handshake error in client'), isTrue);
      expect(NetworkInfoService.isNetworkError('ClientException: Connection refused'), isTrue);
      expect(NetworkInfoService.isNetworkError('FormatException: Invalid JSON'), isFalse);
      expect(NetworkInfoService.isNetworkError(Exception('Some random user error')), isFalse);
    });

    test('mock status updates lastKnownOnline accurately', () {
      NetworkInfoService.setMockStatus(true);
      expect(NetworkInfoService.lastKnownOnline, isTrue);

      NetworkInfoService.setMockStatus(false);
      expect(NetworkInfoService.lastKnownOnline, isFalse);

      NetworkInfoService.setMockStatus(true);
      expect(NetworkInfoService.lastKnownOnline, isTrue);
    });
  });
}
