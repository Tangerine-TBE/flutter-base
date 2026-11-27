import 'dart:async';

import 'package:common/base/mvvm/vm/base_view_model.dart';
import 'package:common/common/log/a_logger.dart';
import 'package:common/common/network/dio_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// 页面 Controller 基类。
///
/// 状态直接使用 Riverpod 的 [AsyncValue]：
/// loading / error / data 由框架承载，业务数据由子类自己定义，
/// 不需要再额外包一层 State 类。
abstract class BaseController<T> extends AsyncNotifier<T> with BaseViewModel {
  T? _lastValue;

  @override
  FutureOr<T> build();

  /// 最近一次可用的数据，loading / error 期间仍能拿到上一次的值。
  T? get currentValue {
    if (state.hasValue) _lastValue = state.value;
    return _lastValue;
  }

  /// 重新执行 build()：loading 期间 Riverpod 会保留上一次的数据，
  /// UI 可以继续展示旧数据并叠加刷新指示器
  void refresh() => ref.invalidateSelf();

  /// 更新数据并通知 UI
  void setData(T value) {
    _lastValue = value;
    state = AsyncData<T>(value);
  }

  /// 异步任务模板：自动 loading -> AsyncData / AsyncError
  Future<T?> launch(
    Future<T> Function() task, {
    bool enableLoading = true,
  }) async {
    if (enableLoading) showLoading();
    try {
      final value = await task();
      setData(value);
      return value;
    } catch (error, stackTrace) {
      logE('$runtimeType.launch() failed: $error\n$stackTrace');
      state = AsyncError<T>(error, stackTrace);
      return null;
    }
  }

  /// 复用 BaseViewModel 的 AResponse 请求模板；
  /// 返回类型与状态类型一致时，结果会自动写入 state。
  @override
  Future<R?> apiLaunch<R>(
    Future<AResponse<R>> Function() futureTask, {
    bool enableLoading = true,
  }) async {
    final data = await super.apiLaunch(
      futureTask,
      enableLoading: enableLoading,
    );
    if (data is T) setData(data);
    return data;
  }

  @override
  void showLoading({bool userInteraction = true}) {
    state = AsyncValue<T>.loading();
  }

  /// AsyncValue 没有 empty 语义，空数据由页面根据 data 自行判断
  @override
  void showEmpty() {}

  @override
  void showError(String? message) {
    state = AsyncError<T>(
      message ?? 'Something went wrong.',
      StackTrace.current,
    );
  }

  @override
  void handleServerError(String? message) {
    logE(message);
    showError(message);
  }

  @override
  void handleUnAuthorizedError(String? message) {
    showError(message ?? 'Please sign in again.');
  }

  /// 数据/错误会直接覆盖 state（见 [launch]、[apiLaunch]），无需手动收起 loading
  @override
  void dismiss() {}

  @override
  void resetShow() {}
}

/// 列表型页面状态：元素类型由页面决定（String 集合、对象集合都适用）。
///
/// 一个页面可以有多个 Controller，各自持有独立的 [AsyncValue]，
/// 例如「消息列表」和「UserInfo」互不影响。
abstract class BaseListController<E> extends BaseController<List<E>> {
  /// 本地追加一项并立即通知 UI（乐观更新，不发请求）
  void append(E item) {
    setData([...currentValue ?? <E>[], item]);
  }

  /// 本地整体替换并立即通知 UI
  void replaceAll(Iterable<E> items) {
    setData(items.toList(growable: false));
  }
}
