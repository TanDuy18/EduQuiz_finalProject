import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:eduquiz/features/auth/providers/auth_controller.dart';
import 'package:eduquiz/features/home/widgets/bottom_nav.dart';
import 'package:eduquiz/features/home/widgets/home_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

class ProfilePage extends ConsumerWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    final user = auth.value;

    return Scaffold(
      backgroundColor: kPageBg,
      bottomNavigationBar: AppBottomNav(
        currentIndex: 4,
        avatarUrl: user?.avatarUrl,
        onTap: (i) {
          if (i != 4) AppBottomNav.goTo(context, i);
        },
      ),
      body: SafeArea(
        bottom: false,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            Text(
              'Cá nhân',
              style: AppTheme.heading(
                size: 30,
                color: kInk,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE5EAF2)),
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: const Color(0xFFE8ECF4),
                    backgroundImage: user?.avatarUrl == null
                        ? null
                        : NetworkImage(user!.avatarUrl!),
                    child: user?.avatarUrl == null
                        ? const Icon(Icons.person_rounded, size: 30, color: kInk)
                        : null,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          user?.name ?? 'Chưa đăng nhập',
                          style: AppTheme.heading(size: 18, color: kInk),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          user?.email ?? 'Đăng nhập để đồng bộ lịch sử và đề thi',
                          style: AppTheme.body(
                            size: 13,
                            color: const Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            _MenuTile(
              icon: Icons.school_rounded,
              color: kLink,
              title: 'Luyện tập',
              subtitle: 'Khám phá bộ đề theo môn học',
              onTap: () => context.go('/learn'),
            ),
            const SizedBox(height: 10),
            _MenuTile(
              icon: Icons.history_rounded,
              color: kIndigo,
              title: 'Lịch sử làm bài',
              subtitle: 'Xem lại điểm số và đáp án các lượt thi',
              onTap: () => context.go('/history'),
            ),
            const SizedBox(height: 24),
            if (user != null)
              OutlinedButton.icon(
                onPressed: () async {
                  await ref.read(authControllerProvider.notifier).signOut();
                  if (context.mounted) context.go('/login');
                },
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(50),
                  foregroundColor: const Color(0xFFE11D48),
                  side: const BorderSide(color: Color(0xFFFECDD3)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                icon: const Icon(Icons.logout_rounded),
                label: const Text('Đăng xuất'),
              )
            else
              FilledButton(
                onPressed: () => context.go('/login'),
                child: const Text('Đăng nhập'),
              ),
          ],
        ),
      ),
    );
  }
}

class _MenuTile extends StatelessWidget {
  const _MenuTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: Color(0xFFE5EAF2)),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: AppTheme.heading(size: 15, color: kInk)),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: AppTheme.body(
                        size: 12,
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
            ],
          ),
        ),
      ),
    );
  }
}
