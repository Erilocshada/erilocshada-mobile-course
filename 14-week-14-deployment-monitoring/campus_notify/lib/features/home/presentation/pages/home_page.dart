import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../auth/presentation/providers/auth_providers.dart';
import '../../../../core/analytics.dart';
import '../../../push/domain/repositories/push_repository.dart';
import '../../../push/presentation/providers/push_providers.dart';
import '../../../../routes.dart';

class HomePage extends ConsumerStatefulWidget {
  const HomePage({super.key});

  @override
  ConsumerState<HomePage> createState() => _HomePageState();
}

class _HomePageState extends ConsumerState<HomePage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Campus Notify'),
        actions: [
          IconButton(
            onPressed: () async {
              await ref.read(authProvider.notifier).logout();
            },
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(
                Icons.notifications_active,
                size: 80,
                color: Colors.blue,
              ),
              const SizedBox(height: 16),
              const Text(
                'Selamat Datang!',
                style: TextStyle(fontSize: 26, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              const Text(
                'Campus Notification App',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 24),

              // Card Pengumuman
              Card(
                key: const ValueKey('home-announcement'),
                child: ListTile(
                  leading: const Icon(Icons.campaign),
                  title: const Text('Pengumuman Kampus'),
                  subtitle: const Text('Lihat pengumuman #1'),
                  trailing: const Icon(Icons.arrow_forward_ios),
                  onTap: () {
                    // Telemetry non-sensitif (jobsheet 14): aksi buka
                    // pengumuman, TANPA id konten/pengguna.
                    logBetaEvent(
                      'announcement_opened',
                      parameters: {'screen_name': 'home'},
                    );
                    // push (bukan go): halaman detail adalah sub-layar yang
                    // harus punya back — skenario profiling bolak-balik daftar.
                    context.push(
                      RoutePaths.pengumumanDetail.replaceFirst(':id', '1'),
                    );
                  },
                ),
              ),

              const SizedBox(height: 16),

              // Card Asisten AI (fitur minggu 10)
              Card(
                key: const ValueKey('home-ai'),
                child: ListTile(
                  leading: const Icon(Icons.smart_toy),
                  title: const Text('Asisten AI Kampus'),
                  subtitle: const Text('Tanya jadwal, pengumuman, notifikasi'),
                  trailing: const Icon(Icons.arrow_forward_ios),
                  onTap: () {
                    context.push(RoutePaths.aiChat);
                  },
                ),
              ),

              const SizedBox(height: 16),

              // Switch Topic Subscription ('pengumuman-kampus') — widget
              // terpisah (optimasi minggu 11): setState toggle hanya
              // me-rebuild tile ini, bukan seluruh halaman.
              const _TopicSubscriptionTile(),
            ],
          ),
        ),
      ),
    );
  }
}

class _TopicSubscriptionTile extends ConsumerStatefulWidget {
  const _TopicSubscriptionTile();

  @override
  ConsumerState<_TopicSubscriptionTile> createState() =>
      _TopicSubscriptionTileState();
}

class _TopicSubscriptionTileState
    extends ConsumerState<_TopicSubscriptionTile> {
  bool _isSubscribed = true;

  Future<void> _toggle(bool value) async {
    setState(() => _isSubscribed = value);

    // Hanya bergantung pada KONTRAK domain, bukan PushService/Firebase.
    final pushRepository = ref.read(pushRepositoryProvider);
    if (value) {
      await pushRepository.subscribeTopic(PushTopics.kampus);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Berhasil subscribe pengumuman-kampus')),
        );
      }
    } else {
      await pushRepository.unsubscribeTopic(PushTopics.kampus);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Berhasil unsubscribe pengumuman-kampus'),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return SwitchListTile(
      title: const Text('Topik Pengumuman Kampus'),
      subtitle: Text(
        _isSubscribed
            ? 'Terdaftar di topik pengumuman-kampus'
            : 'Tidak terdaftar',
      ),
      value: _isSubscribed,
      onChanged: _toggle,
    );
  }
}
