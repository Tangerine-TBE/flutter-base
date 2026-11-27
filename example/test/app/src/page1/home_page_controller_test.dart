import 'package:common/common/log/a_logger.dart';
import 'package:example/app/src/page1/home_page_controller.dart';
import 'package:example/app_base/model/user_info.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeHomeRepository implements HomeRepository {
  _FakeHomeRepository({this.messages = const ['a', 'b'], this.messagesError});

  final List<String> messages;
  final Object? messagesError;
  int messageCalls = 0;

  @override
  Future<List<String>> fetchMessages() async {
    messageCalls++;
    if (messagesError case final error?) throw error;
    return messages;
  }

  @override
  Future<UserInfo> fetchUserInfo() async =>
      const UserInfo(name: 'Tom', email: 'tom@example.com');
}

ProviderContainer _createContainer(HomeRepository repository) {
  final container = ProviderContainer(
    overrides: [homeRepositoryProvider.overrideWithValue(repository)],
  );
  addTearDown(container.dispose);
  final subscriptions = [
    container.listen(homeMessagesProvider, (_, _) {}),
    container.listen(homeUserInfoProvider, (_, _) {}),
  ];
  addTearDown(() {
    for (final subscription in subscriptions) {
      subscription.close();
    }
  });
  return container;
}

void main() {
  setUpAll(() => installLogger(false));

  test('each state slice owns its own AsyncValue', () async {
    final container = _createContainer(
      _FakeHomeRepository(messages: ['hello']),
    );

    expect(await container.read(homeMessagesProvider.future), ['hello']);
    expect((await container.read(homeUserInfoProvider.future)).name, 'Tom');

    expect(container.read(homeMessagesProvider).isLoading, isFalse);
    expect(container.read(homeUserInfoProvider).isLoading, isFalse);
  });

  test('list can change immediately without a request', () async {
    final repository = _FakeHomeRepository();
    final container = _createContainer(repository);
    await container.read(homeMessagesProvider.future);

    container.read(homeMessagesProvider.notifier).appendLocalMessage();

    expect(container.read(homeMessagesProvider).value?.length, 3);
    expect(repository.messageCalls, 1);
  });

  test('refresh only re-runs the refreshed state', () async {
    final repository = _FakeHomeRepository();
    final container = _createContainer(repository);
    await container.read(homeMessagesProvider.future);
    await container.read(homeUserInfoProvider.future);

    container.read(homeMessagesProvider.notifier).refresh();
    await container.read(homeMessagesProvider.future);

    expect(repository.messageCalls, 2);
  });

  test('errors stay isolated per state', () async {
    final container = _createContainer(
      _FakeHomeRepository(messagesError: StateError('boom')),
    );

    await expectLater(
      container.read(homeMessagesProvider.future),
      throwsStateError,
    );
    expect(container.read(homeMessagesProvider).hasError, isTrue);

    final userInfo = await container.read(homeUserInfoProvider.future);
    expect(userInfo.name, 'Tom');
  });
}
