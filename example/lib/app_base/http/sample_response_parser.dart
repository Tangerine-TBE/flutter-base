import 'dart:convert';

import 'package:common/common/network/dio_client.dart';
import 'package:dio/dio.dart';

/// example 项目自己的返回报文结构：
/// ```json
/// { "status": 0, "message": "ok", "data": {} }
/// ```
/// status == 0 视为成功，其他值视为业务失败。
///
/// 只要在 `SampleDioProxy.loadResponseParser()` 中返回本类，
/// 整个请求链路（`BaseRepo` / `AResponse`）都会使用这套规则。
class SampleResponseParser extends ResponseParser {
  const SampleResponseParser();

  static const int successStatus = 0;

  @override
  AResponse<T> parse<T>(
    Response<String> response,
    T? Function(dynamic data)? onResponse,
  ) {
    final body = response.data;
    if (body == null || body.isEmpty) {
      return AResponse<T>(
        null,
        code: response.statusCode,
        message: 'Empty response',
        success: false,
      );
    }

    final decoded = jsonDecode(body);
    if (decoded is! Map) {
      final code = response.statusCode;
      return AResponse<T>(
        onResponse?.call(decoded),
        code: code,
        message: response.statusMessage,
        success: code == 200,
      );
    }

    final status = decoded['status'] as int? ?? -1;
    return AResponse<T>(
      onResponse?.call(decoded['data']),
      code: status,
      message: decoded['message'] as String? ?? response.statusMessage,
      success: status == successStatus,
    );
  }

  @override
  AResponse<T> parseError<T>(
    Object error,
    T? Function(dynamic data)? onResponse,
  ) {
    if (error is DioException) {
      final statusCode = error.response?.statusCode;
      return switch (error.type) {
        DioExceptionType.connectionTimeout ||
        DioExceptionType.sendTimeout ||
        DioExceptionType.receiveTimeout => AResponse<T>(
          null,
          code: 408,
          message: 'Request timed out',
          success: false,
        ),
        DioExceptionType.cancel => AResponse<T>(
          null,
          code: -1,
          message: 'Request cancelled',
          success: false,
        ),
        DioExceptionType.badResponse => AResponse<T>(
          null,
          code: statusCode ?? -1,
          message: 'HTTP ${statusCode ?? 'error'}',
          success: false,
        ),
        _ => AResponse<T>(
          null,
          code: -1,
          message: error.message ?? 'Network error',
          success: false,
        ),
      };
    }
    return AResponse<T>(
      null,
      code: -1,
      message: error.toString(),
      success: false,
    );
  }

  @override
  AResponse<T> parseStream<T>(
    Map<String, dynamic> json,
    T? Function(dynamic data)? onResponse,
  ) {
    final status = json['status'] as int? ?? successStatus;
    return AResponse<T>(
      onResponse?.call(json['data'] ?? json),
      code: status,
      message: json['message'] as String? ?? 'streaming',
      success: status == successStatus,
    );
  }
}
