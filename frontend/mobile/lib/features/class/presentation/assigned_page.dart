import 'package:eduquiz/core/theme/app_colors.dart';

import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:eduquiz/features/home/widgets/home_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/assigned_repository.dart';

const _grey = Color(0xFF676767);
const _line = Color(0xFFEAEAEA);
const _orange = Color(0xFFC2410C);
const _green = Color(0xFF166534);
const _allSubjects = 'Tất cả môn';

/// "07:30, 05/11" -> "05/11"
String _dm(DateTime t) => fmtDateTime(t).split(', ').last;

/// Chia nhóm theo hạn: Hôm nay / Ngày mai / Tuần này / Tuần sau / Muộn hơn.
String _bucket(DateTime due, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final d = DateTime(due.year, due.month, due.day);
  final diff = d.difference(today).inDays;
  if (diff <= 0) return 'Hôm nay';
  if (diff == 1) return 'Ngày mai';
  final daysToSunday = 7 - now.weekday;
  if (diff <= daysToSunday) return 'Tuần này';
  if (diff <= daysToSunday + 7) return 'Tuần sau';
  return 'Muộn hơn';
}

class _Group {
  const _Group(this.title, this.items);
  final String title;
  final List<AssignedItem> items;
}

/// Trang "Bài được giao" theo phong cách Google Classroom:
/// 3 tab (Cần làm / Quá hạn / Đã xong), lọc theo môn, danh sách gọn theo nhóm
/// thời gian, bấm vào mở bảng chi tiết rồi mới vào làm bài.
class AssignedPage extends ConsumerStatefulWidget {
  const AssignedPage({super.key});

  @override
  ConsumerState<AssignedPage> createState() => _AssignedPageState();
}

class _AssignedPageState extends ConsumerState<AssignedPage> {
  String _subject = _allSubjects;

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(assignedProvider);
    return Scaffold(
      backgroundColor: kPageBg,
      body: SafeArea(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text('Không tải được bài được giao.'),
                TextButton(
                  onPressed: () => ref.invalidate(assignedProvider),
                  child: const Text('Thử lại'),
                ),
              ],
            ),
          ),
          data: (items) => _body(context, items),
        ),
      ),
    );
  }

  List<_Group> _todoGroups(List<AssignedItem> items, DateTime now) {
    final open =
        items.where((i) => i.stateAt(now) == AssignedState.open).toList()
          ..sort((a, b) => a.closesAt.compareTo(b.closesAt));
    final upcoming =
        items.where((i) => i.stateAt(now) == AssignedState.upcoming).toList()
          ..sort((a, b) => a.opensAt.compareTo(b.opensAt));
    final map = <String, List<AssignedItem>>{};
    for (final i in open) {
      map.putIfAbsent(_bucket(i.closesAt, now), () => []).add(i);
    }
    return [
      for (final e in map.entries) _Group(e.key, e.value),
      if (upcoming.isNotEmpty) _Group('Chưa mở', upcoming),
    ];
  }

  List<_Group> _singleGroup(
    String title,
    List<AssignedItem> items,
    DateTime now,
    AssignedState state,
  ) {
    final list = items.where((i) => i.stateAt(now) == state).toList()
      ..sort((a, b) => b.closesAt.compareTo(a.closesAt));
    return list.isEmpty ? [] : [_Group(title, list)];
  }

  Widget _body(BuildContext context, List<AssignedItem> all) {
    final now = DateTime.now();
    final subjects = all.map((e) => e.subject).toSet().toList()..sort();
    final items = _subject == _allSubjects
        ? all
        : all.where((i) => i.subject == _subject).toList();

    final todo = _todoGroups(items, now);
    final missed = _singleGroup('Quá hạn', items, now, AssignedState.closed);
    final done = _singleGroup('Đã nộp', items, now, AssignedState.done);

    return DefaultTabController(
      length: 3,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 8, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Bài được giao',
                    style: AppTheme.heading2(
                      size: 28,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Xem lịch',
                  onPressed: () => context.push('/assigned/schedule'),
                  icon: const Icon(Icons.calendar_month_outlined),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: PopupMenuButton<String>(
              tooltip: 'Lọc theo môn',
              initialValue: _subject,
              onSelected: (v) => setState(() => _subject = v),
              itemBuilder: (_) => [
                for (final s in [_allSubjects, ...subjects])
                  PopupMenuItem(value: s, child: Text(s)),
              ],
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        _subject,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTheme.heading(
                          size: 14,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    const Icon(
                      Icons.arrow_drop_down_rounded,
                      color: AppColors.primary,
                    ),
                  ],
                ),
              ),
            ),
          ),

          TabBar(
            labelColor: AppColors.primary,
            unselectedLabelColor: _grey,
            indicatorColor: AppColors.primary,
            dividerColor: _line,
            labelStyle: AppTheme.heading(size: 14, fontWeight: FontWeight.w700),
            unselectedLabelStyle: AppTheme.heading(
              size: 14,
              fontWeight: FontWeight.w500,
            ),
            tabs: [
              const Tab(text: 'Cần làm'),
              Tab(
                text: missed.isEmpty
                    ? 'Quá hạn'
                    : 'Quá hạn ${missed.first.items.length}',
              ),
              const Tab(text: 'Đã xong'),
            ],
          ),
          Expanded(
            child: TabBarView(
              children: [
                _list(context, todo, 'Không có bài nào cần làm.', now),
                _list(context, missed, 'Bạn không có bài nào quá hạn.', now),
                _list(context, done, 'Chưa có bài nào đã nộp.', now),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _list(
    BuildContext context,
    List<_Group> groups,
    String emptyText,
    DateTime now,
  ) {
    return RefreshIndicator(
      onRefresh: () async {
        await ref.refresh(assignedProvider.future);
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          if (groups.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 64),
              child: Center(
                child: Text(
                  emptyText,
                  style: AppTheme.body(size: 14, color: _grey),
                ),
              ),
            ),
          for (final g in groups) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
              child: Row(
                children: [
                  Text(
                    g.title,
                    style: AppTheme.heading(
                      size: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${g.items.length}',
                    style: AppTheme.body(size: 13, color: _grey),
                  ),
                ],
              ),
            ),
            for (var i = 0; i < g.items.length; i++) ...[
              if (i > 0) const Divider(height: 1, indent: 72, color: _line),
              _AssignedTile(
                item: g.items[i],
                now: now,
                onTap: () => _showDetail(context, g.items[i]),
              ),
            ],
          ],
        ],
      ),
    );
  }

  void _showDetail(BuildContext pageContext, AssignedItem it) {
    final now = DateTime.now();
    final state = it.stateAt(now);
    final isOpen = state == AssignedState.open;

    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: AppTheme.body(size: 14, color: _grey)),
          ),
          Text(
            value,
            style: AppTheme.heading(size: 14, fontWeight: FontWeight.w700),
          ),
        ],
      ),
    );

    showModalBottomSheet<void>(
      context: pageContext,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                it.kind.label,
                style: AppTheme.heading(
                  size: 13,
                  color: it.kind.fg,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                it.title,
                style: AppTheme.heading2(size: 22, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(it.subject, style: AppTheme.body(size: 14, color: _grey)),
              if (it.teacher.isNotEmpty)
                Text(it.teacher, style: AppTheme.body(size: 13, color: _grey)),
              const SizedBox(height: 14),
              const Divider(height: 1, color: _line),
              const SizedBox(height: 8),
              row('Mở lúc', fmtDateTime(it.opensAt)),
              row(
                it.isHomework ? 'Hạn nộp' : 'Đóng lúc',
                fmtDateTime(it.closesAt),
              ),
              row('Làm trong', it.durationText),
              if (isOpen) ...[
                const SizedBox(height: 4),
                Text(
                  it.remainingText(now),
                  style: AppTheme.heading(
                    size: 13,
                    color: it.urgent(now) ? _orange : const Color(0xFF334155),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  onPressed: isOpen
                      ? () {
                          Navigator.of(ctx).pop();
                          pageContext.push('/exams/${it.quizId}');
                        }
                      : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    switch (state) {
                      AssignedState.open => 'Vào làm bài',
                      AssignedState.upcoming =>
                        'Mở lúc ${fmtDateTime(it.opensAt)}',
                      AssignedState.closed => 'Đã đóng',
                      AssignedState.done => 'Đã nộp',
                    },
                    style: AppTheme.heading2(
                      size: 15,
                      color: isOpen ? Colors.white : _grey,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Một dòng bài: icon tròn - tên bài / loại · môn - trạng thái hạn.
class _AssignedTile extends StatelessWidget {
  const _AssignedTile({
    required this.item,
    required this.now,
    required this.onTap,
  });

  final AssignedItem item;
  final DateTime now;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final state = item.stateAt(now);

    final (Color iconBg, Color iconFg, IconData icon) = switch (state) {
      AssignedState.upcoming => (
        const Color(0xFFE5E7EB),
        _grey,
        item.isHomework ? Icons.assignment_outlined : Icons.quiz_outlined,
      ),
      AssignedState.done => (
        const Color(0xFFBBF7D0),
        _green,
        Icons.check_rounded,
      ),
      _ => (
        item.kind.bg,
        item.kind.fg,
        item.isHomework ? Icons.assignment_outlined : Icons.quiz_outlined,
      ),
    };

    final (String trailing, Color trailingColor) = switch (state) {
      AssignedState.open =>
        item.urgent(now)
            ? (item.remainingText(now).replaceFirst('Còn lại', 'Còn'), _orange)
            : ('Hạn ${_dm(item.closesAt)}', _grey),
      AssignedState.upcoming => ('Mở ${_dm(item.opensAt)}', _grey),
      AssignedState.closed => ('Quá hạn ${_dm(item.closesAt)}', _orange),
      AssignedState.done => ('Đã nộp', _green),
    };

    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            CircleAvatar(
              radius: 20,
              backgroundColor: iconBg,
              child: Icon(icon, size: 22, color: iconFg),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.heading(
                      size: 15,
                      color: state == AssignedState.upcoming
                          ? _grey
                          : Colors.black,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${item.kind.label} · ${item.subject}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTheme.body(size: 13, color: _grey),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 96),
              child: Text(
                trailing,
                textAlign: TextAlign.right,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.heading(
                  size: 12,
                  color: trailingColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
