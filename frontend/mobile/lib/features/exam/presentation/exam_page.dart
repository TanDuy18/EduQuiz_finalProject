import 'dart:async';
import 'dart:ui' show PointerDeviceKind;

import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:eduquiz/core/widgets/motion_widgets.dart';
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
  const ExamsPage({
    super.key,
    this.isLearnTab = false,
    this.initialSubject,
  });

  final bool isLearnTab;
  final String? initialSubject;

  @override
  ConsumerState<ExamsPage> createState() => _ExamsPageState();
}

class _ExamsPageState extends ConsumerState<ExamsPage> {
  final _search = TextEditingController();
  Timer? _debounce;
  late String _subject = _resolveSubjectLabel(widget.initialSubject);
  String _keyword = ''; // từ khoá đã "chốt" sau khi ngừng gõ
  int _page = 0; // trang hiện tại (từ 0)
  final _scroll = ScrollController();

  static String _resolveSubjectLabel(String? raw) {
    if (raw == null || raw.isEmpty) return 'Tất cả';
    if (_subjects.containsKey(raw)) return raw;
    for (final entry in _subjects.entries) {
      if (entry.value == raw) return entry.key;
    }
    final normalized = normalizeSubject(raw);
    if (_subjects.containsKey(normalized)) return normalized;
    return 'Tất cả';
  }

  @override
  void didUpdateWidget(covariant ExamsPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialSubject != widget.initialSubject &&
        widget.initialSubject != null) {
      setState(() {
        _subject = _resolveSubjectLabel(widget.initialSubject);
        _page = 0;
      });
    }
  }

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
          Container(
            margin: const EdgeInsets.symmetric(vertical: 20),
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFE5EAF2)),
            ),
            child: Column(
              children: [
                const Icon(
                  Icons.wifi_off_rounded,
                  size: 38,
                  color: Color(0xFFE11D48),
                ),
                const SizedBox(height: 10),
                Text(
                  'Không tải được danh sách đề thi.',
                  textAlign: TextAlign.center,
                  style: AppTheme.heading(size: 15, color: kInk),
                ),
                const SizedBox(height: 4),
                Text(
                  'Kiểm tra kết nối máy chủ hoặc phiên đăng nhập rồi thử lại.',
                  textAlign: TextAlign.center,
                  style: AppTheme.body(size: 13, color: const Color(0xFF676767)),
                ),
                const SizedBox(height: 14),
                FilledButton.icon(
                  onPressed: () => ref.invalidate(examsProvider(query)),
                  icon: const Icon(Icons.refresh_rounded, size: 18),
                  label: const Text('Thử lại'),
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
            Container(
              margin: const EdgeInsets.symmetric(vertical: 20),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 32),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFE5EAF2)),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.search_off_rounded,
                    size: 40,
                    color: Color(0xFF94A3B8),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'Không tìm thấy đề phù hợp.',
                    style: AppTheme.heading(size: 15, color: kInk),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Thử chọn môn học khác hoặc xoá từ khoá tìm kiếm.',
                    textAlign: TextAlign.center,
                    style: AppTheme.body(size: 13, color: const Color(0xFF676767)),
                  ),
                  if (_subject != 'Tất cả' || _keyword.isNotEmpty) ...[
                    const SizedBox(height: 14),
                    OutlinedButton(
                      onPressed: () {
                        _search.clear();
                        setState(() {
                          _subject = 'Tất cả';
                          _keyword = '';
                          _page = 0;
                        });
                      },
                      child: const Text('Xoá bộ lọc'),
                    ),
                  ],
                ],
              ),
            ),
          ];
        }
        return [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(height: 18),
            StaggeredFadeSlide(
              index: i,
              child: ExamCard(
                exam: items[i],
                onTap: () =>
                    context.push('/exams/${items[i].id}', extra: items[i]),
              ),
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
    final auth = ref.watch(authControllerProvider);
    final user = auth.value;
    final avatar = user?.avatarUrl;
    final tabIndex = widget.isLearnTab ? 1 : 2;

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
        currentIndex: tabIndex,
        avatarUrl: avatar,
        onTap: (i) {
          if (i != tabIndex) AppBottomNav.goTo(context, i);
        },
      ),
      body: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(examsProvider(query));
            await ref.read(examsProvider(query).future).catchError(
              (_) => const ExamPage(
                items: [],
                page: 0,
                size: kExamPageSize,
                totalPages: 1,
                totalElements: 0,
              ),
            );
          },
          child: ListView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  if (widget.isLearnTab)
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE0F4FF),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          'Chế độ luyện tập',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: AppTheme.heading(
                            size: 11,
                            color: const Color(0xFF0B6FA4),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    )
                  else
                    const SizedBox.shrink(),
                  const SizedBox(width: 8),
                  InkWell(
                    onTap: () => context.go('/history'),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Text(
                        'Lịch sử làm bài',
                        style: AppTheme.heading(
                          size: 13,
                          color: const Color(0xFF000DFF),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                widget.isLearnTab ? 'Luyện tập' : 'Đề thi',
                style: AppTheme.heading(
                  size: 36,
                  color: Colors.black,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                widget.isLearnTab
                    ? 'Chọn môn học và bài luyện tập phù hợp với bạn'
                    : 'Chọn một đề và bắt đầu luyện tập',
                style: AppTheme.body(
                  size: 15,
                  color: Colors.black.withValues(alpha: 0.78),
                ),
              ),
              const SizedBox(height: 18),
              Container(
                height: 52,
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x1A000000),
                      offset: Offset(0, 4),
                      blurRadius: 10,
                    ),
                  ],
                ),
                child: TextField(
                  controller: _search,
                  onChanged: _onSearchChanged,
                  style: AppTheme.body(size: 16, color: Colors.black),
                  decoration: InputDecoration(
                    isDense: true,
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: Color(0xFF6B7280),
                    ),
                    suffixIcon: _search.text.isEmpty
                        ? null
                        : IconButton(
                            onPressed: () {
                              _search.clear();
                              setState(() {
                                _keyword = '';
                                _page = 0;
                              });
                            },
                            icon: const Icon(Icons.close_rounded, size: 18),
                          ),
                    hintText: 'Tìm theo tên đề và môn học',
                    hintStyle: AppTheme.body(
                      size: 15,
                      color: Colors.black.withValues(alpha: 0.35),
                    ),
                    border: InputBorder.none,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 15,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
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
                      widget.isLearnTab ? 'Bài luyện tập' : 'Đề có sẵn',
                      style: AppTheme.heading(
                        size: 18,
                        color: Colors.black,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  if (exams.value != null)
                    Text(
                      '${exams.value!.totalElements} đề',
                      style: AppTheme.body(
                        size: 13,
                        color: const Color(0xFF6B7280),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              if (!auth.isLoading && user == null)
                Container(
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: const Color(0xFFE5EAF2)),
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.lock_outline_rounded, size: 38, color: kLink),
                      const SizedBox(height: 10),
                      Text(
                        'Vui lòng đăng nhập để tải danh sách đề thi',
                        textAlign: TextAlign.center,
                        style: AppTheme.heading(size: 15, color: kInk),
                      ),
                      const SizedBox(height: 14),
                      FilledButton(
                        onPressed: () => context.go('/login'),
                        child: const Text('Đăng nhập'),
                      ),
                    ],
                  ),
                )
              else
                ..._results(exams, query),
            ],
          ),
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
