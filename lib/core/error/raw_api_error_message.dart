import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:retentio/core/network/api_error_mapper.dart';

/// Extracts a raw API or client error string for cubit/bloc state.
///
/// Transport failures (Dio errors, DNS/socket errors, dropped connections) map
/// to the same short keys as [mapDioExceptionToApiResponse], so
/// [ApiErrorMessages.resolve] shows a friendly network message instead of the
/// exception text.
///
/// UI layers should pass the result to [ApiErrorMessages.resolve].
String rawApiErrorMessage(Object error) {
  if (error is DioException) {
    // A connection reset or closed mid-response arrives as type unknown with
    // the socket error inside and no message.
    final cause = error.error;
    if (error.type == DioExceptionType.unknown &&
        (cause is SocketException || cause is HttpException)) {
      return 'Connect error';
    }
    return mapDioExceptionToApiResponse(error).msg;
  }
  if (error is SocketException) return 'Connect error';
  // Local waits time out too, so a bare timeout is not reported as offline,
  // but it still gets a readable message instead of the exception text.
  if (error is TimeoutException) return 'Unknown error';
  final text = error.toString().trim();
  if (text.startsWith('Exception: ')) {
    return text.substring('Exception: '.length).trim();
  }
  return text;
}
