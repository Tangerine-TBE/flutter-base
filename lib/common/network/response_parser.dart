part of network;

/// 網絡響應解析器。
///
/// 把"報文結構"從請求流程裡抽出來，業務項目可以自行實現一套解析規則：
/// ```dart
/// class MyParser extends ResponseParser {
///   @override
///   AResponse<T> parse<T>(Response<String> response, T? Function(dynamic) onResponse) { ... }
/// }
/// ```
/// 然後在 `DioProxy.loadResponseParser()` 中返回它即可。
///
/// 默認規則見 [DefaultResponseParser]（`{ code, msg, result }`）。
abstract class ResponseParser {
  const ResponseParser();

  /// 單次請求的報文 -> [AResponse]
  AResponse<T> parse<T>(
    Response<String> response,
    T? Function(dynamic data)? onResponse,
  );

  /// 請求異常（超時、斷網、HTTP 錯誤等）-> [AResponse]
  AResponse<T> parseError<T>(
    Object error,
    T? Function(dynamic data)? onResponse,
  );

  /// 流式請求中的單個 JSON 對象 -> [AResponse]
  AResponse<T> parseStream<T>(
    Map<String, dynamic> json,
    T? Function(dynamic data)? onResponse,
  );

  /// 請求模板：成功走 [parse]，異常走 [parseError]
  Future<AResponse<T>> convert<T>(
    Future<Response<String>> Function() futureTask,
    T? Function(dynamic data)? onResponse,
  ) async {
    try {
      return parse<T>(await futureTask(), onResponse);
    } catch (error) {
      logger.e("---- Response.convert() ====> catch request error: $error");
      return parseError<T>(error, onResponse);
    }
  }

  /// 流式請求模板：異常同樣交給 [parseError]
  Future<Stream<AResponse<T>>> convertStream<T>(
    Future<Response<ResponseBody>> Function() futureTask,
    T? Function(dynamic data)? onResponse,
  ) async {
    try {
      return handleStream<T>(await futureTask(), onResponse);
    } catch (error) {
      logger.e("---- Response.convert() ====> catch request error: $error");
      return Stream.value(parseError<T>(error, onResponse));
    }
  }

  /// 流式響應包裝：start -> streaming -> done / error / timeout
  Stream<AResponse<T>> handleStream<T>(
    Response<ResponseBody> streamResponse,
    T? Function(dynamic data)? onResponse,
  ) {
    // 用于标记是否已经发送过 start
    bool hasSentStart = false;

    // 1. 原始流 -> JSON -> AResponse
    final dataStream = streamResponse.data!.stream
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(_jsonObjectDecoder())
        .map((json) => parseStream<T>(json, onResponse))
        .timeout(
          const Duration(seconds: 15),
          onTimeout: (sink) {
            sink.add(AResponse<T>(null, code: 504, message: "timeout"));
            sink.close();
          },
        );

    // 2. 包装成完整生命周期
    return dataStream.transform(
      StreamTransformer<AResponse<T>, AResponse<T>>.fromHandlers(
        handleData: (data, sink) {
          // 第一次收到数据 -> 先发 start
          if (!hasSentStart) {
            hasSentStart = true;
            sink.add(AResponse<T>(null, code: 200, message: "start"));
          }
          sink.add(data);
        },
        handleError: (err, stack, sink) {
          sink.add(AResponse<T>(null, code: 500, message: "error"));
          sink.close();
        },
        handleDone: (sink) {
          sink.add(AResponse<T>(null, code: 200, message: "done"));
          sink.close();
        },
      ),
    );
  }

  static StreamTransformer<String, Map<String, dynamic>> _jsonObjectDecoder() {
    String buffer = '';
    int depth = 0;
    bool inString = false;
    bool escaped = false;

    return StreamTransformer.fromHandlers(
      handleData: (String chunk, EventSink<Map<String, dynamic>> sink) {
        for (int i = 0; i < chunk.length; i++) {
          final String char = chunk[i];
          buffer += char;

          if (escaped) {
            escaped = false;
            continue;
          }

          if (char == '\\') {
            escaped = true;
            continue;
          }

          if (char == '"') {
            inString = !inString;
          }

          if (!inString) {
            if (char == '{' || char == '[') {
              depth++;
            } else if (char == '}' || char == ']') {
              depth--;
            }
          }

          if (!inString && depth == 0 && buffer.trim().isNotEmpty) {
            try {
              final dynamic json = jsonDecode(buffer.trim());
              if (json is Map<String, dynamic>) {
                sink.add(json);
              } else {
                sink.addError(
                  FormatException(
                    'Stream result is not a JSON object: ${buffer.trim()}',
                  ),
                );
              }
            } catch (error, stack) {
              sink.addError(error, stack);
            }
            buffer = '';
          }
        }
      },
      handleDone: (EventSink<Map<String, dynamic>> sink) {
        if (buffer.trim().isNotEmpty) {
          try {
            final dynamic json = jsonDecode(buffer.trim());
            if (json is Map<String, dynamic>) {
              sink.add(json);
            } else {
              sink.addError(
                FormatException(
                  'Stream result is not a JSON object: ${buffer.trim()}',
                ),
              );
            }
          } catch (error, stack) {
            sink.addError(error, stack);
          }
        }
        sink.close();
      },
    );
  }
}

/// 默認解析規則，針對 `{ code, msg, result }` 結構。
/// 保持與歷史行為一致。
class DefaultResponseParser extends ResponseParser {
  const DefaultResponseParser();

  @override
  AResponse<T> parse<T>(
    Response<String> dioResponse,
    T? Function(dynamic data)? onResponse,
  ) {
    dynamic map;
    if (dioResponse.data?.isNotEmpty == true) {
      map = jsonDecode(dioResponse.data!);
    } else {
      map = jsonDecode('{}');
    }
    var status = dioResponse.statusMessage;
    var code = dioResponse.statusCode;
    var result = map;
    if (map is Map) {
      status = map["msg"] ?? dioResponse.statusMessage;
      code = map["code"] ?? dioResponse.statusCode;
      result = map["result"] ?? map; // data 可能是List 或 Object 或 基本數據類型（bool）
    }
    logger.w(
      ("---> header status code: ${dioResponse.statusCode}, message: ${dioResponse.statusMessage}"),
    );
    logger.i(
      "---> response: code[$code], || "
      "msg:[$code] || ,\n "
      "${const JsonEncoder.withIndent('  ').convert(result)}",
    );
    return AResponse<T>(onResponse?.call(result), code: code, message: status);
  }

  @override
  AResponse<T> parseError<T>(
    Object error,
    T? Function(dynamic data)? onResponse,
  ) {
    if (error is DioException) {
      int code = 0;
      String msg = "";

      switch (error.type) {
        case DioExceptionType.cancel:
          msg = "請求取消";
          break;
        case DioExceptionType.connectionTimeout:
          code = timeOut;
          msg = "連接超時";
          break;
        case DioExceptionType.sendTimeout:
          code = timeOut;
          msg = "請求超時";
          break;
        case DioExceptionType.receiveTimeout:
          code = timeOut;
          msg = "響應超時";
          break;
        case DioExceptionType.badResponse:
          if (error.response != null) {
            if (error.response?.statusCode != null) {
              if (error.response?.statusCode == 401) {
                code = 401;
                msg = "认证错误";
              } else {
                String? data = error.response!.data;
                if (data != null && data.isNotEmpty) {
                  Map<String, dynamic> map = jsonDecode(error.response!.data!);
                  if (map['detail'] is List) {
                    msg = 'ok';
                  } else if (map['detail'] is String) {
                    msg = map['detail'] ?? '響應报文异常';
                  } else {
                    msg = 'ok';
                  }
                  break;
                }
              }
            }
          } else {
            msg = "響應报文异常";
          }
          break;
        case DioExceptionType.unknown:
          code = timeOut;
          msg = "網絡異常";
          break;
        default:
          break;
      }
      return AResponse<T>(null, code: code, message: msg);
    }
    return AResponse<T>(null, message: error.toString());
  }

  @override
  AResponse<T> parseStream<T>(
    Map<String, dynamic> json,
    T? Function(dynamic data)? onResponse,
  ) {
    return AResponse<T>(
      onResponse?.call(json),
      code: 200,
      message: "streaming",
    );
  }
}
