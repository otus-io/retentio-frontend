import 'package:dio/dio.dart';
import 'package:retentio/utils/log.dart';

/// Returns a log-safe representation of a request or response body: passwords
/// and tokens are masked, long strings are summarized by length and binary
/// [ResponseBody] payloads are omitted, so large or non-text bodies never get
/// dumped in full.
Object loggableResponseData(dynamic data) {
  if (data == null) return 'null';
  if (data is Map || data is List) return _trimForLog(data)!;
  if (data is String) {
    final n = data.length;
    return n > 256 ? 'String(length=$n)' : data;
  }
  if (data is ResponseBody) {
    return 'ResponseBody (binary, omitted)';
  }
  return '${data.runtimeType}';
}

/// Items of a list kept in the log. Printing a deck's every card stalls the app.
const int _maxLoggedItems = 3;

const _secretKeys = {'password', 'new_password', 'token', 'reset_token'};

/// [value] with secrets masked and long lists cut to their first items and a
/// count of the rest, at any depth.
Object? _trimForLog(Object? value) {
  if (value is Map) {
    return {
      for (final e in value.entries)
        '${e.key}': _secretKeys.contains(e.key) && e.value != null
            ? '<redacted>'
            : _trimForLog(e.value),
      // Elsewhere `code` is a status, not the emailed sign-up code.
      if (value case {'signup_id': _, 'code': _}) 'code': '<redacted>',
    };
  }
  if (value is List) {
    return [
      for (final item in value.take(_maxLoggedItems)) _trimForLog(item),
      if (value.length > _maxLoggedItems)
        '... ${value.length - _maxLoggedItems} more',
    ];
  }
  return value;
}

/// Builds a compact, scannable error map from a [DioException] that surfaces the
/// HTTP status code and the server-provided `msg`/`message` so the exact failure
/// (e.g. a specific 400) is visible without parsing the full DioException text.
Map<String, Object?> buildDioErrorLog(DioException err) {
  final response = err.response;
  final data = response?.data;

  String? serverMsg;
  if (data is Map) {
    serverMsg = (data['msg'] ?? data['message'])?.toString();
  } else if (data is String && data.isNotEmpty) {
    serverMsg = data;
  }

  return {
    'method': err.requestOptions.method,
    'url': err.requestOptions.uri.toString(),
    'dio_type': err.type.name,
    'cause': (err.error ?? err.message)?.toString(),
    'status_code': response?.statusCode,
    'server_msg': serverMsg,
    'response_body': loggableResponseData(data),
  };
}

void logDioError(String source, DioException err) {
  logger.e({source: buildDioErrorLog(err)});
}
