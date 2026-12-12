import 'package:eduquiz/core/theme/app_colors.dart';
import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:eduquiz/features/home/widgets/home_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../data/assigned_repository.dart';

const _grey = Color(0xFF676767);
const _line = Color(0xFFEAEAEA);
const _orange = Color(0xFFF97316);

enum _EvKind { open, close, deadline }

class _Ev {
  const _Ev(this.time, this.kind, this.item);
  final DateTime time;
  final _EvKind kind;
  final AssignedItem item;

  String get label => switch (kind) {
    _EvKind.open => 'Mở bài',
    _EvKind.close => 'Đóng bài',
    _EvKind.deadline => 'Hạn nộp',
  };
  Color get color => kind == _EvKind.open ? AppColors.primary : _orange;
}

DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);
bool _same(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Trang "Lịch": biết khi nào bài mở và khi nào đến hạn.
class SchedulePage extends ConsumerStatefulWidget {
  const SchedulePage({super.key});

  @override
  ConsumerState<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends ConsumerState<SchedulePage> {
  late DateTime _selected = _day(DateTime.now());

  DateTime get _weekStart =>
      DateTime(_selected.year, _selected.month, _selected.day - (_selected.weekday - 1));

  void _shiftWeek(int d) => setState(
    () => _selected = DateTime(_selected.year, _selected.month, _selected.day + 7 * d),
  );

  List<_Ev> _events(List<AssignedItem> items) {
    final list = <_Ev>[
      for (final it in items) ...[
        _Ev(it.opensAt, _EvKind.open, it),
        _Ev(
          it.closesAt,
          it.isHomework ? _EvKind.deadline : _EvKind.close,
          it,
        ),
      ],
    ];
    list.sort((a, b) => a.time.compareTo(b.time));
    return list;
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(assignedProvider);
    return Scaffold(
      backgroundColor: kPageBg,
      body: SafeArea(
        child: async.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (_, __) => Center(
            child: TextButton(
              onPressed: () => ref.invalidate(assignedProvider),
              child: const Text('Không tải được lịch. Thử lại'),
            ),
          ),
          data: (items) => _body(context, items),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, List<AssignedItem> items) {
    final now = DateTime.now();
    final events = _events(items);
    final ws = _weekStart;
    final dayEvents = events.where((e) => _same(e.time, _selected)).toList();
    final soon =
        items
            .where((i) => !i.submitted && i.closesAt.isAfter(now))
            .toList()
          ..sort((a, b) => a.closesAt.compareTo(b.closesAt));

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Lịch bài tập',
                style: AppTheme.heading2(size: 30, fontWeight: FontWeight.w800),
              ),
            ),
            TextButton(
              onPressed: () =>
                  context.canPop() ? context.pop() : context.go('/assigned'),
              child: Text(
                'Danh sách',
                style: AppTheme.heading(
                  size: 14,
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        Text(
          'Biết khi nào mở bài và đến hạn',
          style: AppTheme.body(size: 14, color: const Color(0xFF374151)),
        ),
        const SizedBox(height: 16),

        // Tháng + chuyển tuần
        Row(
          children: [
            Text(
              'Tháng ${ws.month}',
              style: AppTheme.heading(size: 14, fontWeight: FontWeight.w600),
            ),
            const Spacer(),
            IconButton(
              tooltip: 'Tuần trước',
              onPressed: () => _shiftWeek(-1),
              icon: const Icon(Icons.chevron_left_rounded),
            ),
            TextButton(
              onPressed: () => setState(() => _selected = _day(DateTime.now())),
              child: const Text('Hôm nay'),
            ),
            IconButton(
              tooltip: 'Tuần sau',
              onPressed: () => _shiftWeek(1),
              icon: const Icon(Icons.chevron_right_rounded),
            ),
          ],
        ),

        // Dải tuần
        Row(
          children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: _DayCell(
                  date: DateTime(ws.year, ws.month, ws.day + i),
                  selected: _same(DateTime(ws.year, ws.month, ws.day + i), _selected),
                  today: _same(DateTime(ws.year, ws.month, ws.day + i), now),
                  events: events
                      .where((e) => _same(e.time, DateTime(ws.year, ws.month, ws.day + i)))
                      .toList(),
                  onTap: () => setState(
                    () => _selected = DateTime(ws.year, ws.month, ws.day + i),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            _Legend(color: AppColors.primary, text: 'Mở bài'),
            const SizedBox(width: 16),
            _Legend(color: _orange, text: 'Đóng / hạn nộp'),
          ],
        ),

        // Việc trong ngày
        const SizedBox(height: 22),
        Row(
          children: [
            Text(
              'Ngày ${_selected.day}/${_selected.month}',
              style: AppTheme.heading(size: 17, fontWeight: FontWeight.w700),
            ),
            const Spacer(),
            Text(
              '${dayEvents.length} việc trong ngày',
              style: AppTheme.body(size: 12, color: _grey),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (dayEvents.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Center(
              child: Text(
                'Ngày này không có bài mở hay đến hạn.',
                style: AppTheme.body(size: 14, color: _grey),
              ),
            ),
          )
        else
          for (final e in dayEvents)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _EventTile(ev: e, now: now),
            ),

        // Sắp đến hạn
        if (soon.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'Sắp đến hạn',
            style: AppTheme.heading(size: 17, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 10),
          for (final it in soon.take(3))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Material(
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: _line),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => context.push('/exams/${it.quizId}'),
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                it.title,
                                style: AppTheme.heading(
                                  size: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${it.isHomework ? 'Hạn nộp' : 'Đóng lúc'} ${fmtDateTime(it.closesAt)}',
                                style: AppTheme.body(size: 12, color: _grey),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          it.remainingText(now).replaceFirst('Còn lại', 'Còn'),
                          style: AppTheme.heading(
                            size: 13,
                            color: it.urgent(now)
                                ? const Color(0xFFC2410C)
                                : const Color(0xFF334155),
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.date,
    required this.selected,
    required this.today,
    required this.events,
    required this.onTap,
  });

  final DateTime date;
  final bool selected;
  final bool today;
  final List<_Ev> events;
  final VoidCallback onTap;

  static const _names = ['T2', 'T3', 'T4', 'T5', 'T6', 'T7', 'CN'];

  @override
  Widget build(BuildContext context) {
    final hasOpen = events.any((e) => e.kind == _EvKind.open);
    final hasClose = events.any((e) => e.kind != _EvKind.open);
    Widget dot(Color c) => Container(
      width: 7,
      height: 7,
      margin: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected ? Colors.white : c,
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Material(
        color: selected ? AppColors.primary : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: BorderSide(
            color: selected
                ? AppColors.primary
                : (today ? AppColors.primary : _line),
            width: today && !selected ? 1.5 : 1,
          ),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: SizedBox(
            height: 76,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  _names[date.weekday - 1],
                  style: AppTheme.body(
                    size: 12,
                    color: selected ? const Color(0xFFDBEAFE) : _grey,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${date.day}',
                  style: AppTheme.heading2(
                    size: 18,
                    color: selected ? Colors.white : Colors.black,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                SizedBox(
                  height: 7,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      if (hasOpen) dot(AppColors.primary),
                      if (hasClose) dot(_orange),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EventTile extends StatelessWidget {
  const _EventTile({required this.ev, required this.now});

  final _Ev ev;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final it = ev.item;
    final showRemain = ev.kind != _EvKind.open && ev.time.isAfter(now);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 58,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                fmtTime(ev.time),
                style: AppTheme.heading2(size: 15, fontWeight: FontWeight.w800),
              ),
              Text(
                ev.label,
                style: AppTheme.body(size: 11, color: ev.color),
              ),
            ],
          ),
        ),
        Expanded(
          child: Material(
            color: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: const BorderSide(color: _line),
            ),
            child: InkWell(
              borderRadius: BorderRadius.circular(16),
              onTap: () => context.push('/exams/${it.quizId}'),
              child: IntrinsicHeight(
                child: Row(
                  children: [
                    Container(
                      width: 4,
                      margin: const EdgeInsets.symmetric(vertical: 14),
                      decoration: BoxDecoration(
                        color: ev.color,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              it.title,
                              style: AppTheme.heading2(
                                size: 15,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              '${it.subject} · ${it.durationText}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppTheme.body(size: 12, color: _grey),
                            ),
                            if (showRemain) ...[
                              const SizedBox(height: 6),
                              Text(
                                it.remainingText(now),
                                style: AppTheme.heading(
                                  size: 13,
                                  color: const Color(0xFFC2410C),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _Legend extends StatelessWidget {
  const _Legend({required this.color, required this.text});

  final Color color;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 6),
        Text(text, style: AppTheme.body(size: 12, color: _grey)),
      ],
    );
  }
}
