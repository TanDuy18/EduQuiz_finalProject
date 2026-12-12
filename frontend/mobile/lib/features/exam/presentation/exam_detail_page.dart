import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:eduquiz/core/widgets/app_back_button.dart';
import 'package:eduquiz/core/widgets/motion_widgets.dart';
import 'package:eduquiz/features/fishing/presentation/fishing_game_screen.dart';
import 'package:eduquiz/features/home/widgets/home_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../data/exams_repository.dart';
import '../data/quiz_play_repository.dart';
import '../widgets/exam_card.dart';
import 'exam_play_page.dart';

enum ExamPlayMode { free, timed, fish }

/// Các mốc thời gian để chọn: đủ giờ của đề, rồi rút ngắn dần (làm tròn 5 phút).
List<int> _timeOptions(int full) {
  if (full <= 5) return [full];
  int r5(num v) => ((v / 5).round() * 5).clamp(5, full).toInt();
  final set = <int>{full, r5(full * 2 / 3), r5(full / 2), r5(full / 3)};
  return set.toList()..sort((a, b) => b.compareTo(a));
}

class ExamDetailPage extends ConsumerWidget {
  const ExamDetailPage({super.key, required this.examId, this.initial});

  final int examId;
  final ExamItem? initial;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fromList = initial;
    if (fromList != null) return _ExamDetailView(exam: fromList);

    final detail = ref.watch(examDetailProvider(examId));
    final exam = detail.value;
    if (exam != null) return _ExamDetailView(exam: exam);

    void back() => context.canPop() ? context.pop() : context.go('/exam');

    return Scaffold(
      backgroundColor: kPageBg,
      body: SafeArea(
        child: Center(
          child: detail.hasError
              ? Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Không tải được thông tin đề.',
                      style: AppTheme.body(
                        size: 14,
                        color: const Color(0xFF676767),
                      ),
                    ),
                    TextButton(
                      onPressed: () => ref.invalidate(examDetailProvider(examId)),
                      child: const Text('Thử lại'),
                    ),
                    TextButton(onPressed: back, child: const Text('Quay lại')),
                  ],
                )
              : const CircularProgressIndicator(),
        ),
      ),
    );
  }
}

/// Đã đổi thành ConsumerStatefulWidget để dùng được ref
class _ExamDetailView extends ConsumerStatefulWidget {
  const _ExamDetailView({required this.exam});

  final ExamItem exam;

  @override
  ConsumerState<_ExamDetailView> createState() => _ExamDetailViewState();
}

class _ExamDetailViewState extends ConsumerState<_ExamDetailView> {
  static const _accent = Color(0xFF0B6FA4);
  static const _grey = Color(0xFF676767);

  ExamPlayMode _mode = ExamPlayMode.free;
  late int _minutes = widget.exam.minutes;
  
  bool _starting = false; // Cờ chống bấm 2 lần

  void _back() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go('/learn');
    }
  }

  // HÀM START MỚI GỌI API
  Future<void> _start(ExamItem exam) async {
    if (_starting) return;
    setState(() => _starting = true);

    // Hiện loading
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );

    try {
      final apiMode = switch (_mode) {
        ExamPlayMode.free => QuizModeApi.practice,
        ExamPlayMode.timed => QuizModeApi.modExam,
        ExamPlayMode.fish => QuizModeApi.practice,
      };

      // Gọi API Backend
      final attempt = await ref.read(quizPlayRepositoryProvider).start(
            exam.id,
            mode: apiMode,
            minutes: _mode == ExamPlayMode.timed ? _minutes : null,
          );

      if (!mounted) return;
      Navigator.of(context).pop(); // Tắt loading

      if (_mode == ExamPlayMode.fish) {
        context.push(
          '/exams/${exam.id}/fishing',
          extra: FishingGameArgs(
            attempt: attempt,
            quizId: exam.id,
            quizTitle: exam.title,
            subject: exam.subject,
          ),
        );
      } else {
        // Chuyển sang màn chơi kèm metadata thật để Result & Report dùng
        context.push(
          '/exams/${exam.id}/play',
          extra: ExamPlayArgs(
            attempt: attempt,
            quizId: exam.id,
            quizTitle: exam.title,
            subject: exam.subject,
            startedAt: DateTime.now(),
          ),
        );
      }
      
    } catch (e) {
      if (!mounted) return;
      Navigator.of(context).pop(); // Tắt loading
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Lỗi: $e')),
      );
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  String get _buttonLabel => switch (_mode) {
        ExamPlayMode.free => 'Bắt đầu luyện tập',
        ExamPlayMode.timed => 'Bắt đầu thi ($_minutes phút)',
        ExamPlayMode.fish => 'Chơi bắn cá',
      };

  Widget _pill(String text, Color bg, Color fg) => DecoratedBox(
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(28),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
          child: Text(text, style: AppTheme.body(size: 12, color: fg, height: 1.2)),
        ),
      );

  Widget _panelTitle(String text, {double size = 15}) => Text(
        text,
        style: AppTheme.heading(
          size: size,
          color: Colors.black,
          fontWeight: FontWeight.w700,
        ),
      );

  TextStyle get _panelText => AppTheme.body(size: 12, color: _grey, height: 1.5);

  Widget _panel(ExamItem exam) {
    switch (_mode) {
      case ExamPlayMode.free:
        return _OptionPanel(
          key: const ValueKey('free'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _panelTitle('Luyện tập'),
              const SizedBox(height: 6),
              Text(
                'Không đếm giờ, làm thong thả.\nĐánh dấu câu để xem lại sau.',
                style: _panelText,
              ),
            ],
          ),
        );

      case ExamPlayMode.timed:
        final full = _minutes == exam.minutes;
        return _OptionPanel(
          key: const ValueKey('timed'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _panelTitle('Thời gian làm bài', size: 13),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final m in _timeOptions(exam.minutes))
                    _TimeChip(
                      label: '$m phút',
                      selected: m == _minutes,
                      onTap: () => setState(() => _minutes = m),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                full
                    ? '${exam.minutes} phút là đúng thời gian của đề.\nHết giờ tự nộp bài.'
                    : 'Rút ngắn còn $_minutes phút (đề gốc ${exam.minutes} phút).\nHết giờ tự nộp bài.',
                style: _panelText,
              ),
            ],
          ),
        );

      case ExamPlayMode.fish:
        return _OptionPanel(
          key: const ValueKey('fish'),
          color: const Color(0xFFE8F7FF),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _panelTitle('Bắn cá'),
                        const SizedBox(width: 8),
                        _pill('Mới', const Color(0xFFFFC973), const Color(0xFF865301)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Bấm vào con cá mang đáp án đúng.\nCó 3 mạng, trả lời đúng liên tiếp để nhân điểm.',
                      style: _panelText,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              const SizedBox(
                width: 90,
                height: 80,
                child: CustomPaint(painter: _FishPainter()),
              ),
            ],
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final exam = widget.exam;
    final style = styleForSubject(exam.subject);

    return Scaffold(
      backgroundColor: kPageBg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: AppBackButton(fallback: '/exam', onTap: _back),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: const Color(0xFFE0F4FF),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      _pill(exam.subject, style.chip, style.chipText),
                      if (exam.popular)
                        _pill(
                          'Phổ biến',
                          const Color(0xFFFFC973),
                          const Color(0xFF865301),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Text(
                    exam.title,
                    style: AppTheme.heading(
                      size: 22,
                      color: Colors.black,
                      fontWeight: FontWeight.w800,
                    ).copyWith(height: 1.25),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        size: 16,
                        color: Color(0xFFFFC107),
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            style: AppTheme.heading(
                              size: 12,
                              color: _grey,
                              fontWeight: FontWeight.w500,
                            ),
                            children: [
                              TextSpan(
                                text: exam.rating,
                                style: const TextStyle(color: Colors.black),
                              ),
                              TextSpan(
                                text:
                                    ' (${exam.ratingCount})  ·  ${exam.plays} lượt làm',
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: _InfoTile(
                    icon: Icons.quiz_outlined,
                    label: 'Số câu',
                    value: '${exam.questions} câu',
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _InfoTile(
                    icon: Icons.timer_outlined,
                    label: 'Thời gian đề',
                    value: '${exam.minutes} phút',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            Text(
              'Chế độ làm bài',
              style: AppTheme.heading(
                size: 16,
                color: Colors.black,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Expanded(
                  child: _ModeTile(
                    selected: _mode == ExamPlayMode.free,
                    icon: Icons.all_inclusive_rounded,
                    label: 'Luyện tập',
                    onTap: () => setState(() => _mode = ExamPlayMode.free),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ModeTile(
                    selected: _mode == ExamPlayMode.timed,
                    icon: Icons.timer_outlined,
                    label: 'Tính giờ',
                    onTap: () => setState(() => _mode = ExamPlayMode.timed),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _ModeTile(
                    selected: _mode == ExamPlayMode.fish,
                    icon: Icons.set_meal_rounded,
                    label: 'Bắn cá',
                    onTap: () => setState(() => _mode = ExamPlayMode.fish),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            AnimatedSize(
              duration: motionDuration(context, 200),
              curve: Curves.easeOut,
              alignment: Alignment.topCenter,
              child: AnimatedSwitcher(
                duration: motionDuration(context, 180),
                child: _panel(exam),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 8, 24, 12),
          child: SizedBox(
            height: 52,
            child: FilledButton(
              // Nút này đã gọi hàm _start mới
              onPressed: _starting ? null : () => _start(exam),
              style: FilledButton.styleFrom(
                backgroundColor: _accent,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              child: _starting 
                ? const SizedBox(
                    width: 24, 
                    height: 24, 
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)
                  )
                : Text(
                    _buttonLabel,
                    style: AppTheme.heading(
                      size: 16,
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
            ),
          ),
        ),
      ),
    );
  }
}

// CÁC WIDGET CON GIỮ NGUYÊN
class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.icon, required this.label, required this.value});

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFEAEAEA)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 22, color: const Color(0xFF0B6FA4)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: AppTheme.body(size: 11, color: const Color(0xFF676767), height: 1.2),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: AppTheme.heading(size: 15, color: Colors.black, fontWeight: FontWeight.w700),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTile extends StatelessWidget {
  const _ModeTile({required this.selected, required this.icon, required this.label, required this.onTap});

  final bool selected;
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  static const _accent = Color(0xFF0B6FA4);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? const Color(0xFFE0F4FF) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(
            color: selected ? _accent : const Color(0xFFEAEAEA),
            width: selected ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 72),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(icon, size: 24, color: selected ? _accent : const Color(0xFF6B7280)),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.heading(
                      size: 13,
                      color: selected ? Colors.black : const Color(0xFF6B7280),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _OptionPanel extends StatelessWidget {
  const _OptionPanel({super.key, required this.child, this.color = Colors.white});

  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFEAEAEA)),
      ),
      child: child,
    );
  }
}

class _TimeChip extends StatelessWidget {
  const _TimeChip({required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: Material(
        color: selected ? const Color(0xFF0B6FA4) : const Color(0xFFF3F4F6),
        borderRadius: BorderRadius.circular(999),
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              label,
              style: AppTheme.body(
                size: 12,
                color: selected ? Colors.white : const Color(0xFF374151),
                height: 1.2,
              ).copyWith(fontWeight: selected ? FontWeight.w700 : null),
            ),
          ),
        ),
      ),
    );
  }
}

class _FishPainter extends CustomPainter {
  const _FishPainter();

  void _fish(Canvas canvas, Offset center, Color color, double scale) {
    final body = Paint()..color = color;
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.scale(scale);
    final tail = Path()
      ..moveTo(-12, 0)
      ..lineTo(-25, -9)
      ..lineTo(-25, 9)
      ..close();
    canvas.drawPath(tail, body);
    canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 32, height: 20), body);
    canvas.drawCircle(const Offset(8, -2), 2.6, Paint()..color = Colors.white);
    canvas.drawCircle(const Offset(8.8, -2), 1.2, Paint()..color = const Color(0xFF111111));
    canvas.restore();
  }

  @override
  void paint(Canvas canvas, Size size) {
    _fish(canvas, Offset(size.width * 0.55, size.height * 0.45), const Color(0xFF73E1FF), 1.1);
    _fish(canvas, Offset(size.width * 0.82, size.height * 0.85), const Color(0xFFFFDA72), 0.8);

    final bubble = Paint()
      ..color = const Color(0xFF7DD3FC)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawCircle(Offset(size.width * 0.26, size.height * 0.22), 4, bubble);
    canvas.drawCircle(Offset(size.width * 0.40, size.height * 0.08), 2.5, bubble);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
