import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'home_page_controller.dart';

/// 一个页面组合多个状态：列表状态 + 对象状态，
/// 每个状态各自 loading / error / 刷新，互不影响。
class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('GoRouter + Riverpod MVVM')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [
          _SectionHeader('UserInfo 对象请求'),
          _UserInfoCard(),
          SizedBox(height: 24),
          _SectionHeader('List<String> 列表刷新'),
          _MessagesCard(),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(title, style: Theme.of(context).textTheme.titleMedium),
    );
  }
}

class _UserInfoCard extends ConsumerWidget {
  const _UserInfoCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userInfo = ref.watch(homeUserInfoProvider);
    final controller = ref.read(homeUserInfoProvider.notifier);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: userInfo.when(
          data: (user) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (userInfo.isLoading)
                const Padding(
                  padding: EdgeInsets.only(bottom: 12),
                  child: LinearProgressIndicator(),
                ),
              Text('${user.name} · ${user.email}'),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: controller.refresh,
                child: const Text('刷新 UserInfo'),
              ),
            ],
          ),
          loading: () => const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: CircularProgressIndicator()),
          ),
          error: (error, stackTrace) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$error',
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
              const SizedBox(height: 8),
              OutlinedButton(
                onPressed: controller.refresh,
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessagesCard extends ConsumerWidget {
  const _MessagesCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final messages = ref.watch(homeMessagesProvider);
    final controller = ref.read(homeMessagesProvider.notifier);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 刷新时旧列表仍在展示，这里叠加一个进度条
            if (messages.isLoading) const LinearProgressIndicator(),
            messages.when(
              data: (items) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (items.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: Text('暂无数据'),
                    )
                  else
                    ...items.map(
                      (item) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.message_outlined),
                        title: Text(item),
                      ),
                    ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: [
                      OutlinedButton(
                        onPressed: controller.refresh,
                        child: const Text('刷新列表'),
                      ),
                      OutlinedButton(
                        onPressed: controller.appendLocalMessage,
                        child: const Text('本地追加'),
                      ),
                    ],
                  ),
                ],
              ),
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (error, stackTrace) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '$error',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: controller.refresh,
                    child: const Text('重试'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
