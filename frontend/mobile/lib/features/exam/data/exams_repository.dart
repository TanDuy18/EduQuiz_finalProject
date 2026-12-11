import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:eduquiz/core/network/dio_client.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../widgets/exam_card.dart';

/// Tham số lọc danh sách đề: môn ('' = tất cả) và từ khoá tìm kiếm.
typedef ExamQuery = ({String subject, String keyword, int page});
const kExamPageSize = 10;

class ExamPage {
  const ExamPage({
    required this.items,
    required this.page,
    required this.size,
    required this.totalPages,
    required this.totalElements,
  });

  final List<ExamItem> items;
  final int page;
  final int size;
  final int totalPages;
  final int totalElements;
}

class QuizQuestion {
  const QuizQuestion({
    required this.id,
    required this.text,
    required this.options,
    this.multiple = false,
    this.correctIndex,
    this.explanation,
  });
  final int id;
  final String text;
  final List<String> options; // thứ tự A, B, C, D
  final bool multiple;
  /// Chỉ số đáp án đúng (0 = A). Server CHỈ gửi khi luyện tập; thi thử thì null.
  final int? correctIndex;

  /// Lời giải, cũng chỉ có khi luyện tập.
  final String? explanation;
}

/// 4800 -> '4,8' (dấu phẩy như thiết kế)
String _rating(num v) => v.toStringAsFixed(1).replaceAll('.', ',');

/// 12400 -> '12,4k' hoặc '1.2k' tuỳ [decimalComma]; dưới 1000 thì giữ nguyên số.
String _compact(int n, {required bool decimalComma}) {
  if (n < 1000) return '$n';
  final s = (n / 1000).toStringAsFixed(1);
  return '${decimalComma ? s.replaceAll('.', ',') : s}k';
}

ExamItem _toItem(Map<String, dynamic> j) => ExamItem(
  id: (j['id'] as num).toInt(),
  title: j['title'] as String,
  subject: j['subject'] as String,
  questions: j['questionCount'] as int,
  minutes: j['durationMinutes'] as int,
  rating: _rating(j['rating'] as num),
  ratingCount: _compact(j['ratingCount'] as int, decimalComma: false),
  plays: _compact(j['plays'] as int, decimalComma: true),
  popular: j['popular'] as bool,
  visibility: (j['visibility'] as String?) ?? 'PUBLIC',
  status: (j['status'] as String?) ?? 'PUBLISHED',
);

class ExamsRepository {
  ExamsRepository(this._dio);

  final Dio _dio;

  /// GET /quizzes?subject=...&q=...&size=50  (lọc ở phía server)
  Future<ExamPage> search({
    String subject = '',
    String keyword = '',
    int page = 0,
  }) async {
    final res = await _dio.get(
      '/quizzes',
      queryParameters: {
        // rỗng = 'Tất cả': không gửi, để server không phải parse chuỗi rỗng thành enum
        if (subject.isNotEmpty) 'subject': subject,
        'q': keyword,
        'page': page,
        'size': kExamPageSize,
      },
    );
    debugPrint(
      'GET /quizzes subject="$subject" q="$keyword" page=$page -> '
      '${res.statusCode} ${res.data}',
    );
    final data = res.data as Map<String, dynamic>;
    final items = <ExamItem>[];
    for (var e in data['content']) {
      final item = _toItem(e as Map<String, dynamic>);
      items.add(item);
    }
    final totalPages = (data['totalPages'] as num?)?.toInt() ?? 1;
    final totalElements =
        (data['totalElements'] as num?)?.toInt() ?? items.length;

    return ExamPage(
      items: items,
      page: (data['page'] as num?)?.toInt() ?? page,
      size: (data['size'] as num?)?.toInt() ?? kExamPageSize,
      totalPages: totalPages < 1 ? 1 : totalPages,
      totalElements: totalElements,
    );
  }

  /// GET /quizzes/mine : đề do chính mình tạo (kể cả riêng tư và nháp).
  Future<List<ExamItem>> mine() async {
    final res = await _dio.get('/quizzes/mine');
    final list = res.data as List<dynamic>;
    return list.map((e) => _toItem(e as Map<String, dynamic>)).toList();
  }

  Future<ExamItem> byId(int id) async {
    final res = await _dio.get('/quizzes/$id');
    return _toItem(res.data as Map<String, dynamic>);
  }
}

final examsRepositoryProvider = Provider(
  (ref) => ExamsRepository(ref.watch(dioProvider)),
);

/// Mỗi cặp (môn, từ khoá) là một lần tải riêng; đổi bộ lọc thì tự gọi lại API.
final examsProvider = FutureProvider.autoDispose.family<ExamPage, ExamQuery>((
  ref,
  q,
) {
  return ref
      .watch(examsRepositoryProvider)
      .search(subject: q.subject, keyword: q.keyword, page: q.page);
});

/// Danh sách "Đề của tôi". Gọi ref.invalidate(myExamsProvider) để làm mới (ví dụ sau khi tạo đề).
final myExamsProvider = FutureProvider.autoDispose<List<ExamItem>>((ref) {
  return ref.watch(examsRepositoryProvider).mine();
});

final examDetailProvider = FutureProvider.autoDispose.family<ExamItem, int>((
  ref,
  id,
) {
  return ref.watch(examsRepositoryProvider).byId(id);
});
