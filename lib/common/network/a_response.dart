part of network;

/// 請求結果處理
/// 默認按 `{ code, msg, result }` 解析，可通過 [ResponseParser] 自定義
class AResponse<T> {
  AResponse(this.data, {this.code, this.message, bool? success})
    : _success = success;

  T? data;

  int? code;

  String? message;

  /// 自定義解析器可覆蓋成功判定；為空時按 http 2xx 判斷
  final bool? _success;

  // 判空
  bool get isEmpty => data == null;

  // 是否請求成功
  bool get isSuccess =>
      _success ?? (code == 200 || code == 201 || code == 203 || code == 204);

  // 是否需要重新登录
  bool get isUnAuthorized => code == 401 || code == 403;

  /// 兼容舊調用：使用默認解析規則。
  /// 需要自定義規則時，請實現 [ResponseParser] 並在 DioProxy 中返回。
  static Future<AResponse<T>> convert<T>(
    Future<Response<String>> Function() futureTask,
    T? Function(dynamic data)? onResponse,
  ) => const DefaultResponseParser().convert<T>(futureTask, onResponse);

  static Future<Stream<AResponse<T>>> convertStream<T>(
    Future<Response<ResponseBody>> Function() futureTask,
    T? Function(dynamic data)? onResponse,
  ) => const DefaultResponseParser().convertStream<T>(futureTask, onResponse);

  static Stream<AResponse<T>> handleStreamResponse<T>(
    Response<ResponseBody> streamResponse,
    T? Function(dynamic data)? onResponse,
  ) =>
      const DefaultResponseParser().handleStream<T>(streamResponse, onResponse);

  static AResponse<T> handleDioResponse<T>(
    Response<String> dioResponse,
    T? Function(dynamic data)? onResponse,
  ) => const DefaultResponseParser().parse<T>(dioResponse, onResponse);
}
