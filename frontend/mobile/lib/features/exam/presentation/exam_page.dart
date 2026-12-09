import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:eduquiz/features/auth/providers/auth_controller.dart';
import 'package:eduquiz/features/home/widgets/bottom_nav.dart';
import 'package:eduquiz/features/home/widgets/home_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/exams_repository.dart';
import '../widgets/exam_card.dart';

/// Nhãn hiển thị trên chip -> mã nhóm môn gửi lên server (khớp enum SubjectGroup).
/// Mã rỗng = không lọc ('Tất cả').
const _subjects = <String, String>{
  'Tất cả': '',
  'Toán': 'TOAN',
  'Ngữ văn': 'NGU_VAN',
  'Hoá học': 'HOA_HOC',
  'Vật lý': 'VAT_LY',
  'Ngoại ngữ': 'NGOAI_NGU',
  'Lịch sử': 'LICH_SU',
  'Sinh học': 'SINH_HOC',
  'Tin học': 'CNTT',
};

class ExamsPage extends ConsumerStatefulWidget {
  const ExamsPage({super.key});

  @override
  ConsumerState<ExamsPage> createState() => _ExamsPageState();
}

class _ExamsPageState extends ConsumerState<ExamsPage> {
  final _search = TextEditingController();
  Timer? _debounce;
  String _subject = 'Tất cả';
  String _keyword = ''; // từ khoá đã "chốt" sau khi ngừng gõ
  int _page = 0; // trang hiện tại (từ 0)
  final _scroll = ScrollController();

  // Mỗi chip có một khoá để cuộn ngang tới nó khi được chọn
  final _chipKeys = {for (final s in _subjects.keys) s: GlobalKey()};

  void _selectSubject(String s) {
    setState(() {
      _subject = s;
      _page = 0;
    });
    // Sau khi vẽ lại, cuộn ngang để chip vừa chọn nằm giữa hàng (chỉ cuộn theo chiều ngang)
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _chipKeys[s]?.currentContext;
      if (ctx == null || !ctx.mounted) return;
      Scrollable.maybeOf(ctx, axis: Axis.horizontal)?.position.ensureVisible(
            ctx.findRenderObject()!,
            alignment: 0.5,
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOut,
          );
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Chờ người dùng ngừng gõ 0,4 giây mới gọi API, đỡ gọi mỗi phím.
  void _onSearchChanged(String value) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (mounted) {
        setState(() {
          _keyword = value.trim();
          _page = 0;
        });
      }
    });
  }

  void _goToPage(int p) {
    setState(() => _page = p);
    if (_scroll.hasClients) {
      _scroll.animateTo(
        0,
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOut,
      );
    }
  }

  List<Widget> _results(AsyncValue<ExamPage> exams, ExamQuery query) {
    return exams.when(
      loading: () => const [
        Padding(
          padding: EdgeInsets.symmetric(vertical: 48),
          child: Center(child: CircularProgressIndicator()),
        ),
      ],
      error: (e, st) {
        debugPrint('examsProvider lỗi: $e\n$st');
        return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 32),
          child: Column(
            children: [
              Text(
                'Không tải được danh sách đề.\n$e',
                style: AppTheme.body(size: 14, color: const Color(0xFF676767)),
              ),
              TextButton(
                onPressed: () => ref.invalidate(examsProvider(query)),
                child: const Text('Thử lại'),
              ),
            ],
          ),
        ),
        ];
      },
      data: (result) {
        final items = result.items;
        if (items.isEmpty) {
          return [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: Text(
                  'Không tìm thấy đề phù hợp.',
                  style: AppTheme.body(size: 14, color: const Color(0xFF676767)),
                ),
              ),
            ),
          ];
        }
        return [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 21),
            ExamCard(
              exam: items[i],
onTap: () => context.push('/exams/${items[i].id}', extra: items[i]),
            ),
          ],
          if (result.totalPages > 1) ...[
            const SizedBox(height: 28),
            _Pagination(
              page: _page,
              totalPages: result.totalPages,
              onChanged: _goToPage,
            ),
          ],
        ];
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final avatar = ref.watch(authControllerProvider).value?.avatarUrl;

    // 'Tất cả' nghĩa là không lọc theo môn, gửi chuỗi rỗng cho server.
    final query = (
      subject: _subjects[_subject] ?? '',
      keyword: _keyword,
      page: _page,
    );
    final exams = ref.watch(examsProvider(query));

    return Scaffold(
      backgroundColor: kPageBg,
      bottomNavigationBar: AppBottomNav(
        currentIndex: 2,
        avatarUrl: avatar,
        onTap: (i) {
          if (i != 2) AppBottomNav.goTo(context, i);
        },
      ),
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                children: [
                  Align(
                    alignment: Alignment.centerRight,
                    child: InkWell(
                      onTap: () => context.push('/exams/mine'),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          'Đề của tôi',
                          style: AppTheme.heading(
                            size: 14,
                            color: const Color(0xFF000DFF),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 25),
                  Text(
                    'Đề thi',
                    style: AppTheme.heading(
                      size: 42,
                      color: Colors.black,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    'Chọn một đề và bắt đầu luyện tập',
                    style: AppTheme.body(
                      size: 16,
                      color: Colors.black.withValues(alpha: 0.8),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Container(
                    height: 52,
                    alignment: Alignment.centerLeft,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x40000000),
                          offset: Offset(0, 4),
                          blurRadius: 4.5,
                        ),
                      ],
                    ),
                    child: TextField(
                      controller: _search,
                      onChanged: _onSearchChanged,
                      style: AppTheme.body(size: 16, color: Colors.black),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: 'Tìm theo tên đề và môn học',
                        hintStyle: AppTheme.body(
                          size: 16,
                          color: Colors.black.withValues(alpha: 0.3),
                        ),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 16),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Hàng chip lướt ngang được (cả bằng chuột trên web).
                  // Chip đang chọn nổi lên như nút 3D, các chip còn lại chuyển sang xám.
                  ScrollConfiguration(
                    behavior: ScrollConfiguration.of(context).copyWith(
                      scrollbars: false,
                      dragDevices: {
                        PointerDeviceKind.touch,
                        PointerDeviceKind.mouse,
                        PointerDeviceKind.trackpad,
                        PointerDeviceKind.stylus,
                      },
                    ),
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          for (final s in _subjects.keys)
                            Padding(
                              key: _chipKeys[s],
                              padding: const EdgeInsets.only(right: 10),
                              child: _FilterChip(
                                label: s,
                                selected: s == _subject,
                                style: kSubjectStyles[s],
                                onTap: () => _selectSubject(s),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Đề có sẵn',
                          style: AppTheme.heading(
                            size: 18,
                            color: Colors.black,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: () {}, // TODO: bộ lọc nâng cao
                        tooltip: 'Bộ lọc',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints.tightFor(
                            width: 28, height: 28),
                        icon: const Icon(Icons.tune_rounded,
                            size: 24, color: Color(0xFF6B7280)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  ..._results(exams, query),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Đang chọn: nổi lên (to hơn, nhích lên, có bóng và mép dưới đậm như nút 3D), giữ màu riêng của môn.
/// Chưa chọn: phẳng và màu xám.
class _FilterChip extends StatelessWidget {
  const _FilterChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.style,
  });

  final String label;
  final bool selected;
  final SubjectStyle? style;
  final VoidCallback onTap;

  static const _idleBg = Color(0xFFE5E7EB);
  static const _idleFg = Color(0xFF6B7280);

  /// Màu đậm hơn một chút, dùng làm mép dưới tạo cảm giác khối.
  Color _darker(Color c) {
    final hsl = HSLColor.fromColor(c);
    return hsl.withLightness((hsl.lightness - 0.18).clamp(0.0, 1.0)).toColor();
  }

  @override
  Widget build(BuildContext context) {
    final base = style?.chip ?? const Color(0xFF319BFF); // "Tất cả" màu xanh
    final bg = selected ? base : _idleBg;
    final fg = selected ? (style?.chipText ?? Colors.white) : _idleFg;

    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AnimatedScale(
          scale: selected ? 1.1 : 1.0,
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutBack,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            curve: Curves.easeOut,
            height: 25,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            transform: Matrix4.translationValues(0, selected ? -2 : 0, 0),
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(999),
              boxShadow: selected
                  ? [
                      // mép dưới đậm (độ dày của khối)
                      BoxShadow(
                        color: _darker(base),
                        offset: const Offset(0, 3),
                        blurRadius: 0,
                      ),
                      // bóng đổ mềm bên dưới (nổi lên khỏi nền)
                      const BoxShadow(
                        color: Color(0x33000000),
                        offset: Offset(0, 7),
                        blurRadius: 8,
                      ),
                    ]
                  : const [],
            ),
            child: Text(
              label,
              style: AppTheme.body(size: 11, color: fg).copyWith(
                fontWeight: selected ? FontWeight.w700 : null,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Hàng ô chuyển trang: ‹ 1 2 3 4 5 › (hiện tối đa 5 số quanh trang hiện tại).
class _Pagination extends StatelessWidget {
  const _Pagination({
    required this.page,
    required this.totalPages,
    required this.onChanged,
  });

  final int page; // từ 0
  final int totalPages;
  final ValueChanged<int> onChanged;

  static const _maxVisible = 5;

  @override
  Widget build(BuildContext context) {
    final visible = totalPages < _maxVisible ? totalPages : _maxVisible;
    final start = (page - visible ~/ 2).clamp(0, totalPages - visible);

    return Wrap(
      alignment: WrapAlignment.center,
      spacing: 8,
      runSpacing: 8,
      children: [
        _box(
          child: const Icon(Icons.chevron_left_rounded, size: 22),
          enabled: page > 0,
          onTap: () => onChanged(page - 1),
        ),
        for (var p = start; p < start + visible; p++)
          _box(
            selected: p == page,
            onTap: () => onChanged(p),
            child: Text(
              '${p + 1}',
              style: AppTheme.heading(
                size: 14,
                color: p == page ? Colors.white : const Color(0xFF374151),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        _box(
          child: const Icon(Icons.chevron_right_rounded, size: 22),
          enabled: page < totalPages - 1,
          onTap: () => onChanged(page + 1),
        ),
      ],
    );
  }

  Widget _box({
    required Widget child,
    required VoidCallback onTap,
    bool selected = false,
    bool enabled = true,
  }) {
    return Opacity(
      opacity: enabled ? 1 : 0.35,
      child: Material(
        color: selected ? const Color(0xFF319BFF) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: selected ? const Color(0xFF319BFF) : const Color(0xFFE5E7EB),
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(8),
          onTap: enabled && !selected ? onTap : null,
          child: SizedBox(
            width: 38,
            height: 38,
            child: Center(
              child: IconTheme(
                data: const IconThemeData(color: Color(0xFF374151)),
                child: child,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
