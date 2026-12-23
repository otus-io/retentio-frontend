import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:retentio/core/network/dio_error_log.dart';
import 'package:retentio/services/apis/api_service.dart';

class ResponseNormalizeInterceptor extends Interceptor {
  /// Request `extra` flag: a 401 is returned to the caller without clearing
  /// the login session.
  static const keepSessionOn401 = 'keep_session_on_401';

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    var data = response.data ?? <String, dynamic>{};
    if (data is String) {
      data = jsonDecode(data);
    }
    handler.next(response..data = data);
  }

  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    logDioError('ResponseNormalizeInterceptor.onError', err);

    if (err.response?.statusCode == 401 &&
        err.requestOptions.extra[keepSessionOn401] != true &&
        !_sentWithOldLogin(err.requestOptions)) {
      ApiService.handle401Unauthorized();
    }

    handler.next(err);
  }

  /// True when the login changed while the request was under way: its
  /// rejection says nothing about the current session.
  bool _sentWithOldLogin(RequestOptions options) {
    final sent = options.headers['Authorization'];
    return sent != null && sent != 'Bearer ${ApiService.authorization}';
  }
}
