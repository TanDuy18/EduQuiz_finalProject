import 'package:eduquiz/core/network/dio_client.dart';
import 'package:flutter/material.dart' show Color;
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// true = dùng dữ liệu mẫu (backend chưa có bảng "bài được giao").
/// Khi có API thì đổi false và chỉnh đường dẫn / JSON ở dưới.
const kUseDemoAssigned = true;

enum AssignedKind { midterm, finalExam, quick, homework }

extension AssignedKindX on AssignedKind {
  String get label => switch (this) {
    AssignedKind.midterm => 'Giữa kì',
    AssignedKind.finalExam => 'Cuối kì',
    AssignedKind.quick => '15 phút',
    AssignedKind.homework => 'Bài tập về nhà',
  };

  /// Nền nhãn loại bài (cùng tông với nhãn môn trong ExamCard).
  Color get bg => switch (this) {
    AssignedKind.midterm => const Color(0xFFFFC27A),
    AssignedKind.finalExam => const Color(0xFFFFA9A9),
    AssignedKind.quick => const Color(0xFF73E1FF),
    AssignedKind.homework => const Color(0xFFC4B5FD),
  };

  Color get fg => switch (this) {
    AssignedKind.midterm => const Color(0xFF7C2D12),
    AssignedKind.finalExam => const Color(0xFFAA0000),
    AssignedKind.quick => const Color(0xFF024759),
    AssignedKind.homework => const Color(0xFF3B1E8F),
  };
}

enum AssignedState { upcoming, open, closed, done }

String _two(int n) => n.toString().padLeft(2, '0');

/// 07:30, 05/11
String fmtDateTime(DateTime t) =>
    '${_two(t.hour)}:${_two(t.minute)}, ${_two(t.day)}/${_two(t.month)}';

/// 07:30
String fmtTime(DateTime t) => '${_two(t.hour)}:${_two(t.minute)}';

class AssignedItem {
  const AssignedItem({
    required this.id,
    required this.quizId,
    required this.kind,
    required this.title,
    required this.subject,
    required this.teacher,
    required this.opensAt,
    required this.closesAt,
    this.durationMinutes,
    this.submitted = false,
  });

  final int id;
  final int quizId; // đề để mở khi bấm "Vào làm bài"
  final AssignedKind kind;
  final String title;
  final String subject;
  final String teacher; // ví dụ "Cô Mai Nguyễn Thị, nhóm 3.1"
  final DateTime opensAt;
  final DateTime closesAt; // giờ đóng (kiểm tra) hoặc hạn nộp (bài tập)
  final int? durationMinutes; // null = không giới hạn thời gian
  final bool submitted;

  bool get isHomework => kind == AssignedKind.homework;

  String get durationText =>
      durationMinutes == null ? 'Không giới hạn' : '$durationMinutes phút';

  AssignedState stateAt(DateTime now) {
    if (submitted) return AssignedState.done;
    if (now.isBefore(opensAt)) return AssignedState.upcoming;
    if (now.isAfter(closesAt)) return AssignedState.closed;
    return AssignedState.open;
  }

  /// "Còn 3 giờ 20 phút" hoặc "Còn lại 9 ngày nữa"
  String remainingText(DateTime now) {
    final d = closesAt.difference(now);
    if (d.inDays >= 1) return 'Còn lại ${d.inDays} ngày nữa';
    final h = d.inHours;
    final m = d.inMinutes % 60;
    if (h >= 1) return m == 0 ? 'Còn $h giờ' : 'Còn $h giờ $m phút';
    return 'Còn ${d.inMinutes < 1 ? 1 : d.inMinutes} phút';
  }

  /// Còn dưới 1 ngày thì tô màu cam cho dễ thấy.
  bool urgent(DateTime now) => closesAt.difference(now) < const Duration(days: 1);

  /// Giả định JSON: { id, quizId, type: MIDTERM|FINAL|QUICK|HOMEWORK, title,
  /// subject, teacherName, className, opensAt, closesAt (ISO-8601),
  /// durationMinutes (có thể null), submitted }
  factory AssignedItem.fromJson(Map<String, dynamic> j) => AssignedItem(
    id: (j['id'] as num).toInt(),
    quizId: (j['quizId'] as num).toInt(),
    kind: switch ('${j['type']}'.toUpperCase()) {
      'MIDTERM' => AssignedKind.midterm,
      'FINAL' => AssignedKind.finalExam,
      'HOMEWORK' => AssignedKind.homework,
      _ => AssignedKind.quick,
    },
    title: j['title'] as String,
    subject: j['subject'] as String,
    teacher: [
      j['teacherName'],
      j['className'],
    ].where((e) => e != null && '$e'.isNotEmpty).join(', '),
    opensAt: DateTime.parse(j['opensAt'] as String).toLocal(),
    closesAt: DateTime.parse(j['closesAt'] as String).toLocal(),
    durationMinutes: (j['durationMinutes'] as num?)?.toInt(),
    submitted: j['submitted'] == true,
  );
}

/// Dữ liệu mẫu tính theo giờ hiện tại để luôn có bài "Đang mở" và "Sắp tới".
List<AssignedItem> demoAssigned() {
  final n = DateTime.now();
  const teacher = 'Cô Mai Nguyễn Thị, nhóm 3.1';
  return [
    AssignedItem(
      id: 1,
      quizId: 1,
      kind: AssignedKind.midterm,
      title: 'Kiểm tra giữa kì học kì I',
      subject: 'Lịch sử Đảng Cộng sản Việt Nam',
      teacher: teacher,
      opensAt: n.subtract(const Duration(hours: 2)),
      closesAt: n.add(const Duration(hours: 3, minutes: 20)),
      durationMinutes: 45,
    ),
    AssignedItem(
      id: 2,
      quizId: 2,
      kind: AssignedKind.homework,
      title: 'Bài tập tuần 5',
      subject: 'Lịch sử Đảng Cộng sản Việt Nam',
      teacher: teacher,
      opensAt: n.subtract(const Duration(days: 1)),
      closesAt: n.add(const Duration(days: 9, hours: 2)),
    ),
    AssignedItem(
      id: 3,
      quizId: 3,
      kind: AssignedKind.quick,
      title: 'Kiểm tra 15 phút chương 2',
      subject: 'Chủ nghĩa xã hội khoa học',
      teacher: 'Thầy Lê Văn An, nhóm 2.2',
      opensAt: n.add(const Duration(days: 1)),
      closesAt: n.add(const Duration(days: 1, hours: 2)),
      durationMinutes: 15,
    ),
    AssignedItem(
      id: 4,
      quizId: 4,
      kind: AssignedKind.homework,
      title: 'Bài tập tuần 6',
      subject: 'Lịch sử Đảng Cộng sản Việt Nam',
      teacher: teacher,
      opensAt: n.add(const Duration(days: 3)),
      closesAt: n.add(const Duration(days: 10)),
    ),
    AssignedItem(
      id: 5,
      quizId: 5,
      kind: AssignedKind.quick,
      title: 'Kiểm tra 15 phút chương 3',
      subject: 'Chủ nghĩa xã hội khoa học',
      teacher: 'Thầy Lê Văn An, nhóm 2.2',
      opensAt: n.add(const Duration(days: 5)),
      closesAt: n.add(const Duration(days: 5, hours: 2)),
      durationMinutes: 15,
    ),
  ];
}

/// GET /assignments/mine (đường dẫn là giả định, chỉnh theo backend)
final assignedProvider = FutureProvider.autoDispose<List<AssignedItem>>((
  ref,
) async {
  if (kUseDemoAssigned) return demoAssigned();
  final res = await ref.watch(dioProvider).get('/assignments/mine');
  final data = res.data;
  final list = data is List ? data : (data['content'] as List<dynamic>);
  return list
      .map((e) => AssignedItem.fromJson(e as Map<String, dynamic>))
      .toList();
});
