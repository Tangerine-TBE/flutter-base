import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../app_base/model/user_info.dart';
import '../../../app_base/mvvm/base_controller.dart';

/// 数据源接口：页面不关心实现，测试或替换实现都通过 provider 覆盖
abstract interface class HomeRepository {
  Future<List<String>> fetchMessages();

  Future<UserInfo> fetchUserInfo();
}

class DemoHomeRepository implements HomeRepository {
  @override
  Future<List<String>> fetchMessages() async {
    await Future<void>.delayed(const Duration(milliseconds: 250));
    return ['Riverpod 页面的状态是相互独立的', '列表刷新不影响 UserInfo'];
  }

  @override
  Future<UserInfo> fetchUserInfo() async {
    await Future<void>.delayed(const Duration(milliseconds: 150));
    return const UserInfo(name: 'Tom', email: 'tom@example.com');
  }
}

final homeRepositoryProvider = Provider<HomeRepository>(
  (ref) => DemoHomeRepository(),
);

/// 列表状态：元素类型由页面决定。
/// 换成对象集合时只需要 `BaseListController<UserInfo>`，
/// 在 `AsyncNotifierProvider` 里把状态类型改成 `List<UserInfo>` 即可。
final homeMessagesProvider =
    AsyncNotifierProvider.autoDispose<HomeMessagesController, List<String>>(
      HomeMessagesController.new,
    );

/// 对象状态：与列表状态完全独立，各自的 loading / error / 刷新互不影响
final homeUserInfoProvider =
    AsyncNotifierProvider.autoDispose<HomeUserInfoController, UserInfo>(
      HomeUserInfoController.new,
    );

class HomeMessagesController extends BaseListController<String> {
  @override
  Future<List<String>> build() =>
      ref.watch(homeRepositoryProvider).fetchMessages();

  /// 本地变更：不请求接口，UI 立即刷新
  void appendLocalMessage() {
    append('本地消息 ${DateTime.now().second}');
  }
}

class HomeUserInfoController extends BaseController<UserInfo> {
  @override
  Future<UserInfo> build() => ref.watch(homeRepositoryProvider).fetchUserInfo();
}
