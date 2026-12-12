import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:eduquiz/core/network/dio_client.dart';
import 'package:eduquiz/features/auth/providers/auth_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Unified history record for both Backend IN_PROGRESS attempts and real SUBMITTED/EXPIRED attempts.
class AttemptHistoryEntry {
  const AttemptHistoryEntry({
    required this.attemptId,
    required this.quizId,
    required this.title,
    this.subject,
    required this.status,
    required this.totalCount,
    this.answeredCount = 0,
    this.correctCount,
    this.score10,
    this.startedAt,
    this.submittedAt,
    this.durationSeconds,
  });

  final int attemptId;
  final int quizId;
  final String title;
  final String? subject;
  final String status; // IN_PROGRESS / SUBMITTED / EXPIRED
  final int totalCount;
  final int answeredCount;
  final int? correctCount;
  final double? score10;
  final DateTime? startedAt;
  final DateTime? submittedAt;
  final int? durationSeconds;

  bool get isInProgress => status == 'IN_PROGRESS';

  DateTime? get sortTime => submittedAt ?? startedAt;

  Map<String, dynamic> toJson() => {
    'attemptId': attemptId,
    'quizId': quizId,
    'title': title,
    if (subject != null) 'subject': subject,
    'status': status,
    'totalCount': totalCount,
    'answeredCount': answeredCount,
    if (correctCount != null) 'correctCount': correctCount,
    if (score10 != null) 'score10': score10,
    if (startedAt != null) 'startedAt': startedAt!.toIso8601String(),
    if (submittedAt != null) 'submittedAt': submittedAt!.toIso8601String(),
    if (durationSeconds != null) 'durationSeconds': durationSeconds,
  };

  factory AttemptHistoryEntry.fromJson(Map<String, dynamic> j) =>
      AttemptHistoryEntry(
        attemptId: (j['attemptId'] as num).toInt(),
        quizId: (j['quizId'] as num?)?.toInt() ?? 0,
        title: (j['title'] as String?) ?? 'Bài thi',
        subject: j['subject'] as String?,
        status: (j['status'] as String?) ?? 'SUBMITTED',
        totalCount: (j['totalCount'] as num?)?.toInt() ?? 0,
        answeredCount: (j['answeredCount'] as num?)?.toInt() ?? 0,
        correctCount: (j['correctCount'] as num?)?.toInt(),
        score10: (j['score10'] as num?)?.toDouble(),
        startedAt: j['startedAt'] != null
            ? DateTime.tryParse(j['startedAt'] as String)
            : null,
        submittedAt: j['submittedAt'] != null
            ? DateTime.tryParse(j['submittedAt'] as String)
            : null,
        durationSeconds: (j['durationSeconds'] as num?)?.toInt(),
      );
}

/// Persists real submitted attempt metadata per user until Backend exposes GET /attempts/history,
/// and merges live GET /attempts/in-progress from Backend. Zero fake data.
class HistoryRepository {
  HistoryRepository(this._dio, {FlutterSecureStorage? storage})
    : _storage = storage ?? const FlutterSecureStorage();

  final Dio _dio;
  final FlutterSecureStorage _storage;

  static const _keyPrefix = 'eq_submitted_history_v1_';
  static const _maxStored = 80;

  String _storageKey(String? userId) => '$_keyPrefix${userId ?? 'guest'}';

  Future<List<AttemptHistoryEntry>> _readStored(String? userId) async {
    try {
      final raw = await _storage.read(key: _storageKey(userId));
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw) as List<dynamic>;
      return decoded
          .whereType<Map<String, dynamic>>()
          .map(AttemptHistoryEntry.fromJson)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> recordSubmitted({
    required String? userId,
    required AttemptHistoryEntry entry,
  }) async {
    try {
      final existing = await _readStored(userId);
      final updated = <AttemptHistoryEntry>[
        entry,
        ...existing.where((e) => e.attemptId != entry.attemptId),
      ].take(_maxStored).toList();
      await _storage.write(
        key: _storageKey(userId),
        value: jsonEncode(updated.map((e) => e.toJson()).toList()),
      );
    } catch (_) {
      // Non-fatal storage error
    }
  }

  Future<AttemptHistoryEntry?> findByAttemptId({
    required String? userId,
    required int attemptId,
  }) async {
    final stored = await _readStored(userId);
    for (final e in stored) {
      if (e.attemptId == attemptId) return e;
    }
    return null;
  }

  /// Fetches live GET /attempts/in-progress from Backend and merges with real submitted records.
  Future<List<AttemptHistoryEntry>> fetchHistory({
    required String? userId,
  }) async {
    final stored = await _readStored(userId);

    final res = await _dio.get('/attempts/in-progress');
    final rawList = res.data as List<dynamic>;
    final inProgress = rawList.map((raw) {
      final j = raw as Map<String, dynamic>;
      return AttemptHistoryEntry(
        attemptId: (j['attemptId'] as num).toInt(),
        quizId: (j['quizId'] as num).toInt(),
        title: j['title'] as String,
        status: 'IN_PROGRESS',
        answeredCount: (j['answered'] as num).toInt(),
        totalCount: (j['total'] as num).toInt(),
        startedAt: j['startedAt'] != null
            ? DateTime.tryParse(j['startedAt'] as String)
            : null,
      );
    }).toList();

    final byId = <int, AttemptHistoryEntry>{};
    for (final s in stored) {
      byId[s.attemptId] = s;
    }
    for (final ip in inProgress) {
      byId[ip.attemptId] = ip;
    }

    final merged = byId.values.toList()
      ..sort((a, b) {
        final at = a.sortTime ?? DateTime.fromMillisecondsSinceEpoch(0);
        final bt = b.sortTime ?? DateTime.fromMillisecondsSinceEpoch(0);
        return bt.compareTo(at);
      });
    return merged;
  }
}

final historyRepositoryProvider = Provider<HistoryRepository>(
  (ref) => HistoryRepository(ref.watch(dioProvider)),
);

final attemptHistoryProvider =
    FutureProvider.autoDispose<List<AttemptHistoryEntry>>((ref) async {
      final user = ref.watch(authControllerProvider).value;
      if (user == null) return const [];
      return ref.watch(historyRepositoryProvider).fetchHistory(userId: user.id);
    });
