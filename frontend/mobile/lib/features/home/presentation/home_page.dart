import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:eduquiz/core/widgets/motion_widgets.dart';
import 'package:eduquiz/features/auth/providers/auth_controller.dart';
import 'package:eduquiz/features/exam/data/exams_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/home_repository.dart';
import '../widgets/bottom_nav.dart';
import '../widgets/hero_carousel.dart';
import '../widgets/home_sections.dart';
import '../widgets/home_theme.dart';

class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final avatar = ref.watch(authControllerProvider).value?.avatarUrl;
    final continueItems =
        ref.watch(continueItemsProvider).value ?? const <ContinueItem>[];
    final featuredExam = ref
        .watch(examsProvider((subject: '', keyword: '', page: 0)))
        .value
        ?.items
        .firstOrNull;

    final slides = [
      HeroSlide(
        tag: kHeroSlides[0].tag,
        title: kHeroSlides[0].title,
        cta: kHeroSlides[0].cta,
        colors: kHeroSlides[0].colors,
        tagBg: kHeroSlides[0].tagBg,
        tagFg: kHeroSlides[0].tagFg,
        onTap: () => context.go('/learn'),
      ),
      HeroSlide(
        tag: kHeroSlides[1].tag,
        title: kHeroSlides[1].title,
        cta: kHeroSlides[1].cta,
        colors: kHeroSlides[1].colors,
        tagBg: kHeroSlides[1].tagBg,
        tagFg: kHeroSlides[1].tagFg,
        onTap: () => context.go('/history'),
      ),
      HeroSlide(
        tag: kHeroSlides[2].tag,
        title: kHeroSlides[2].title,
        cta: kHeroSlides[2].cta,
        colors: kHeroSlides[2].colors,
        tagBg: kHeroSlides[2].tagBg,
        tagFg: kHeroSlides[2].tagFg,
        onTap: () => context.go('/exam'),
      ),
    ];

    return Scaffold(
      backgroundColor: kPageBg,
      bottomNavigationBar: AppBottomNav(
        currentIndex: 0,
        avatarUrl: avatar,
        onTap: (i) {
          if (i != 0) AppBottomNav.goTo(context, i);
        },
      ),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(continueItemsProvider);
            ref.invalidate(examsProvider((subject: '', keyword: '', page: 0)));
          },
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
            children: [
              const _Header(),
              const SizedBox(height: 24),
              StaggeredFadeSlide(
                index: 0,
                child: HeroCarousel(slides: slides),
              ),
              const SizedBox(height: 8),
              StaggeredFadeSlide(
                index: 1,
                child: ModeCards(
                  onPractice: () => context.go('/learn'),
                  onExam: () => context.go('/exam'),
                ),
              ),
              const SizedBox(height: 28),
              SectionTitle(
                icon: Icons.format_list_bulleted_rounded,
                iconColor: const Color(0xFFE8604C),
                title: 'Danh mục',
                action: 'Xem tất cả',
                onAction: () => context.go('/learn'),
              ),
              const SizedBox(height: 12),
              CategoryRow(
                onSelected: (cat) => context.go(
                  '/learn?subject=${Uri.encodeQueryComponent(cat.label)}',
                ),
              ),
              if (continueItems.isNotEmpty) ...[
                const SizedBox(height: 28),
                SectionTitle(
                  icon: Icons.sync_rounded,
                  iconColor: kInk,
                  title: 'Tiếp tục học',
                  action: 'Lịch sử',
                  onAction: () => context.go('/history'),
                ),
                const SizedBox(height: 12),
                ContinueList(
                  items: continueItems,
                  onTap: (item) {
                    if (item.quizId != null && item.quizId! > 0) {
                      context.push('/exams/${item.quizId}');
                    } else {
                      context.go('/history');
                    }
                  },
                ),
              ],
              const SizedBox(height: 28),
              SectionTitle(
                icon: Icons.star_rounded,
                iconColor: const Color(0xFFFFC107),
                title: 'Đề thi nổi bật',
                action: 'Xem thêm',
                onAction: () => context.go('/exam'),
              ),
              const SizedBox(height: 12),
              if (featuredExam != null)
                StaggeredFadeSlide(
                  index: 2,
                  child: FeaturedQuizCard(
                    title: featuredExam.title,
                    meta:
                        '${featuredExam.subject} · ${featuredExam.questions} câu · ${featuredExam.minutes} phút',
                    onTap: () => context.push(
                      '/exams/${featuredExam.id}',
                      extra: featuredExam,
                    ),
                  ),
                )
              else
                FeaturedQuizCard(
                  title: 'Khám phá kho đề luyện tập',
                  meta: 'Chọn môn học và bắt đầu làm bài ngay hôm nay',
                  onTap: () => context.go('/learn'),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: 'Edu',
              style: AppTheme.heading(
                size: 28,
                color: const Color(0xFF413F3F),
                fontWeight: FontWeight.w700,
              ),
            ),
            TextSpan(
              text: 'Quiz',
              style: AppTheme.heading(
                size: 28,
                color: const Color(0xFFA3AEF7),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
      const Spacer(),
      IconButton(
        onPressed: () {},
        tooltip: 'Thông báo',
        icon: Stack(
          clipBehavior: Clip.none,
          children: [
            const Icon(
              Icons.notifications_rounded,
              size: 30,
              color: Color(0xFFFFC107),
            ),
            Positioned(
              right: 1,
              top: 0,
              child: Container(
                width: 9,
                height: 9,
                decoration: const BoxDecoration(
                  color: Color(0xFFFF7A1A),
                  shape: BoxShape.circle,
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
