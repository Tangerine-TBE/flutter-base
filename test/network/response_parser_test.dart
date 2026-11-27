import 'dart:convert';

import 'package:common/common/network/dio_client.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

Response<String> _response(
  Object body, {
  int statusCode = 200,
  String? statusMessage,
}) {
  return Response<String>(
    requestOptions: RequestOptions(path: '/test'),
    data: jsonEncode(body),
    statusCode: statusCode,
    statusMessage: statusMessage,
  );
}

void main() {
  test('default parser keeps the code/msg/result rule', () {
    const parser = DefaultResponseParser();

    final result = parser.parse<Map<String, dynamic>>(
      _response({
        'code': 200,
        'msg': 'ok',
        'result': {'name': 'Tom'},
      }),
      (data) => data as Map<String, dynamic>,
    );

    expect(result.code, 200);
    expect(result.message, 'ok');
    expect(result.data?['name'], 'Tom');
    expect(result.isSuccess, isTrue);
  });

  test('legacy AResponse.convert still uses the default rule', () async {
    final result = await AResponse.convert<dynamic>(
      () async => _response({'code': 500, 'msg': 'boom'}),
      null,
    );

    expect(result.isSuccess, isFalse);
    expect(result.code, 500);
    expect(result.message, 'boom');
  });

  test('parser can override success detection', () {
    final result = AResponse<int>(1, code: 0, message: 'ok', success: true);

    expect(result.isSuccess, isTrue);
    expect(AResponse<int>(1, code: 0).isSuccess, isFalse);
  });
}
