import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:retentio/core/error/raw_api_error_message.dart';
import 'package:retentio/core/error/api_error_messages.dart';
import 'package:retentio/features/auth/data/repositories/auth_repository_impl.dart';

void main() {
  group('rawApiErrorMessage', () {
    test('strips Exception prefix', () {
      expect(rawApiErrorMessage(Exception('Deck not found')), 'Deck not found');
    });

    test('returns AuthRepositoryException message as-is', () {
      expect(
        rawApiErrorMessage(AuthRepositoryException('Invalid credentials')),
        'Invalid credentials',
      );
    });

    test('a bare timeout reads as unexpected, not offline', () {
      final raw = rawApiErrorMessage(TimeoutException('waiting for state'));
      expect(raw, 'Unknown error');
      expect(ApiErrorMessages.isNetworkError(raw), isFalse);
    });

    test('returns plain string errors unchanged', () {
      expect(rawApiErrorMessage('Connect timeout'), 'Connect timeout');
    });

    group('network failures map to network keys', () {
      final options = RequestOptions(path: '/api/decks');
      final cases = <String, Object>{
        'Connect timeout': DioException.connectionTimeout(
          timeout: const Duration(seconds: 8),
          requestOptions: options,
        ),
        'Connect error': DioException.connectionError(
          requestOptions: options,
          reason: 'Failed host lookup: api.retentio.app',
        ),
        'Receive timeout': DioException.receiveTimeout(
          timeout: const Duration(seconds: 8),
          requestOptions: options,
        ),
      };
      cases.forEach((expected, error) {
        test(expected, () {
          final raw = rawApiErrorMessage(error);
          expect(raw, expected);
          expect(ApiErrorMessages.isNetworkError(raw), isTrue);
        });
      });

      test('DNS lookup failure (SocketException)', () {
        final raw = rawApiErrorMessage(
          const SocketException('Failed host lookup: api.retentio.app'),
        );
        expect(ApiErrorMessages.isNetworkError(raw), isTrue);
      });

      for (final cause in [
        const SocketException('Connection reset by peer'),
        const HttpException('Connection closed while receiving data'),
      ]) {
        test('dropped connection (${cause.runtimeType} inside Dio)', () {
          final raw = rawApiErrorMessage(
            DioException(
              requestOptions: options,
              error: cause,
              type: DioExceptionType.unknown,
            ),
          );
          expect(ApiErrorMessages.isNetworkError(raw), isTrue);
        });
      }
    });

    test('a Dio error with a server message keeps that message', () {
      final options = RequestOptions(path: '/api/decks');
      final error = DioException.badResponse(
        statusCode: 404,
        requestOptions: options,
        response: Response(
          requestOptions: options,
          statusCode: 404,
          data: {'msg': 'Deck not found'},
        ),
      );
      expect(rawApiErrorMessage(error), 'Deck not found');
    });
  });
}
