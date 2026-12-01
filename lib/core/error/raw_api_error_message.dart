import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:retentio/core/network/api_error_mapper.dart';

/// Extracts a raw API or client error string for cubit/bloc state.
///
/// Transport failures (Dio errors, DNS/socket errors, timeouts) map to the same
/// short keys as [mapDioExceptionToApiResponse], so [ApiErrorMessages.resolve]
/// shows a friendly network message instead of the exception text.
///
/// UI layers should pass the result to [ApiErrorMessages.resolve].
String rawApiErrorMessage(Object error) {
  if (error is DioException) return mapDioExceptionToApiResponse(error).msg;
  if (error is SocketException) return 'Connect error';
  if (error is TimeoutException) return 'Connect timeout';
  final text = error.toString().trim();
  if (text.startsWith('Exception: ')) {
    return text.substring('Exception: '.length).trim();
  }
  return text;
}
