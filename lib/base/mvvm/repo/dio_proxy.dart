import 'package:dio/dio.dart' as dio;

import '../../../common/network/dio_client.dart';

/// dio抽象代理
abstract class DioProxy extends DioClient {
  /// app defined api host
  abstract String host;

  /// app defined api proxy
  abstract String proxy;

  /// app defined api proxy port
  abstract String proxyPort;

  /// app defined api default headers
  Map<String, dynamic> loadDefaultHeader();

  /// app defined interceptors
  List<dio.Interceptor> loadInterceptors();

  /// app defined response parser
  /// 默認使用 common 的 `{ code, msg, result }` 解析規則，
  /// 業務項目可覆寫以適配自己的報文結構
  ResponseParser loadResponseParser() => const DefaultResponseParser();

  @override
  DioConfig loadOptions() => DioConfig(
    host: host,
    proxy: proxy,
    proxyPort: proxyPort,
    header: loadDefaultHeader(),
    interceptors: loadInterceptors(),
  );
}
