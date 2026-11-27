import 'dart:convert';

import 'package:common/base/mvvm/repo/api_repository.dart';
import 'package:common/base/mvvm/repo/dio_proxy.dart';
import 'package:common/common/network/dio_client.dart';
import 'package:dio/dio.dart';
import 'package:example/app_base/http/sample_response_parser.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeDioProxy extends DioProxy {
  _FakeDioProxy(this.body);

  final String body;

  @override
  String host = 'https://example.test';

  @override
  String proxy = '';

  @override
  String proxyPort = '';

  @override
  Map<String, dynamic> loadDefaultHeader() => {};

  @override
  List<Interceptor> loadInterceptors() => [];

  @override
  ResponseParser loadResponseParser() => const SampleResponseParser();

  @override
  Future<Response<String>> requestOnFuture({
    required String path,
    Map<String, dynamic>? params,
    Options? options,
    Method method = Method.get,
    CancelToken? cancelToken,
  }) async {
    return Response<String>(
      requestOptions: RequestOptions(path: path),
      data: body,
      statusCode: 200,
    );
  }
}

class _TestRepo extends ApiRepository {
  _TestRepo(this.proxy);

  @override
  DioProxy proxy;
}

void main() {
  test('repository uses the parser provided by DioProxy', () async {
    final repo = _TestRepo(
      _FakeDioProxy(
        jsonEncode({
          'status': 0,
          'message': 'ok',
          'data': {'name': 'Tom'},
        }),
      ),
    );

    final response = await repo.requestOnFuture<Map<String, dynamic>>(
      '/member/personalInformation',
      format: (data) => data as Map<String, dynamic>,
    );

    expect(response.isSuccess, isTrue);
    expect(response.code, 0);
    expect(response.message, 'ok');
    expect(response.data?['name'], 'Tom');
  });

  test('custom status code marks the response as failed', () async {
    final repo = _TestRepo(
      _FakeDioProxy(jsonEncode({'status': 1001, 'message': 'token expired'})),
    );

    final response = await repo.requestOnFuture<dynamic>(
      '/member/personalInformation',
    );

    expect(response.isSuccess, isFalse);
    expect(response.code, 1001);
    expect(response.message, 'token expired');
    expect(response.isEmpty, isTrue);
  });

  test(
    'legacy envelope is no longer understood by the custom parser',
    () async {
      final repo = _TestRepo(
        _FakeDioProxy(jsonEncode({'code': 200, 'msg': 'ok', 'result': 1})),
      );

      final response = await repo.requestOnFuture<dynamic>(
        '/member/personalInformation',
      );

      expect(response.isSuccess, isFalse);
      expect(response.code, -1);
    },
  );
}
