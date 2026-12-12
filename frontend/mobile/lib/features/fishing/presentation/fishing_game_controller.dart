import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../domain/fishing_models.dart';

/// Pure game state controller for the EduQuiz Fishing Mini-Game.
/// Owns lives, combo, score, per-question countdown timer, and turn locking.
/// Disposes all timers safely to prevent leaks or post-dispose notifications.
class FishingGameController extends ChangeNotifier {
  FishingGameController({
    required List<FishingQuestion> questions,
    this.maxLives = 3,
    this.secondsPerQuestion = 18,
    this.turnTransitionDelay = const Duration(milliseconds: 950),
  }) : _sourceQuestions = List<FishingQuestion>.unmodifiable(questions),
       _questions = List<FishingQuestion>.from(questions),
       _lives = maxLives,
       _secondsLeft = secondsPerQuestion;

  final int maxLives;
  final int secondsPerQuestion;
  final Duration turnTransitionDelay;

  final List<FishingQuestion> _sourceQuestions;
  List<FishingQuestion> _questions;

  Timer? _countdownTimer;
  Timer? _advanceTimer;
  bool _disposed = false;

  int _currentIndex = 0;
  int _lives;
  int _score = 0;
  int _combo = 0;
  int _maxCombo = 0;
  int _secondsLeft;
  bool _isTurnLocked = false;
  bool _isFinished = false;
  FishingTurnOutcome? _lastOutcome;
  int _lastPointsEarned = 0;
  final Set<int> _caughtOptionIds = <int>{};
  int? _wrongOptionId;
  final List<FishingTurnRecord> _records = <FishingTurnRecord>[];

  List<FishingQuestion> get questions => _questions;
  bool get hasQuestions => _questions.isNotEmpty;
  int get currentIndex => _currentIndex;
  FishingQuestion? get currentQuestion =>
      _currentIndex < _questions.length ? _questions[_currentIndex] : null;
  int get lives => _lives;
  int get livesLost => maxLives - _lives;
  int get score => _score;
  int get combo => _combo;
  int get maxCombo => _maxCombo;
  int get secondsLeft => _secondsLeft;
  double get timeRatio =>
      secondsPerQuestion <= 0 ? 0 : (_secondsLeft / secondsPerQuestion).clamp(0.0, 1.0);
  bool get isTurnLocked => _isTurnLocked;
  bool get isFinished => _isFinished;
  FishingTurnOutcome? get lastOutcome => _lastOutcome;
  int get lastPointsEarned => _lastPointsEarned;
  Set<int> get caughtOptionIds => Set<int>.unmodifiable(_caughtOptionIds);
  int? get wrongOptionId => _wrongOptionId;
  List<FishingTurnRecord> get records => List<FishingTurnRecord>.unmodifiable(_records);

  FishingGameResult get result {
    var correct = 0;
    var wrong = 0;
    var timeout = 0;
    for (final r in _records) {
      switch (r.outcome) {
        case FishingTurnOutcome.correct:
          correct++;
        case FishingTurnOutcome.wrong:
          wrong++;
        case FishingTurnOutcome.timeout:
          timeout++;
      }
    }
    return FishingGameResult(
      totalScore: _score,
      correctCount: correct,
      wrongCount: wrong,
      timeoutCount: timeout,
      maxCombo: _maxCombo,
      livesLost: livesLost,
      maxLives: maxLives,
      totalQuestions: _questions.length,
      records: records,
    );
  }

  void start() {
    if (_disposed || _questions.isEmpty) return;
    _startTurnTimer();
    _safeNotify();
  }

  void _startTurnTimer() {
    _countdownTimer?.cancel();
    _secondsLeft = secondsPerQuestion;
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (_disposed || _isTurnLocked || _isFinished) return;
      _secondsLeft--;
      if (_secondsLeft <= 0) {
        _secondsLeft = 0;
        _handleTimeout();
      } else {
        _safeNotify();
      }
    });
  }

  /// Handles player tapping a fish carrying [optionId].
  /// Ignored if turn is already resolved, game ended, or fish already caught.
  void selectFish(int optionId) {
    if (_disposed || _isTurnLocked || _isFinished) return;
    final q = currentQuestion;
    if (q == null) return;
    if (_caughtOptionIds.contains(optionId)) return;

    final matched = q.options.where((o) => o.id == optionId).firstOrNull;
    if (matched == null) return;

    if (matched.isCorrect) {
      _caughtOptionIds.add(optionId);
      // MULTIPLE_CHOICE requires catching ALL correct fish before resolving turn.
      final caughtAllCorrect = q.correctOptionIds.every(
        _caughtOptionIds.contains,
      );
      if (!caughtAllCorrect) {
        _safeNotify();
        return;
      }

      _countdownTimer?.cancel();
      _isTurnLocked = true;
      _combo++;
      if (_combo > _maxCombo) _maxCombo = _combo;
      final points = FishingScoring.pointsForCorrect(
        nextCombo: _combo,
        remainingTimeRatio: timeRatio,
      );
      _score += points;
      _lastOutcome = FishingTurnOutcome.correct;
      _lastPointsEarned = points;
      _records.add(
        FishingTurnRecord(
          question: q,
          selectedOptionIds: _caughtOptionIds.toList(),
          outcome: FishingTurnOutcome.correct,
          pointsEarned: points,
          comboAfter: _combo,
        ),
      );
      _safeNotify();
      _scheduleAdvance();
    } else {
      _countdownTimer?.cancel();
      _isTurnLocked = true;
      _wrongOptionId = optionId;
      _lives = (_lives - 1).clamp(0, maxLives);
      _combo = 0;
      _lastOutcome = FishingTurnOutcome.wrong;
      _lastPointsEarned = 0;
      _records.add(
        FishingTurnRecord(
          question: q,
          selectedOptionIds: [..._caughtOptionIds, optionId],
          outcome: FishingTurnOutcome.wrong,
          pointsEarned: 0,
          comboAfter: 0,
        ),
      );
      _safeNotify();
      _scheduleAdvance();
    }
  }

  void _handleTimeout() {
    final q = currentQuestion;
    if (q == null || _isTurnLocked || _isFinished) return;
    _countdownTimer?.cancel();
    _isTurnLocked = true;
    _lives = (_lives - 1).clamp(0, maxLives);
    _combo = 0;
    _lastOutcome = FishingTurnOutcome.timeout;
    _lastPointsEarned = 0;
    _records.add(
      FishingTurnRecord(
        question: q,
        selectedOptionIds: _caughtOptionIds.toList(),
        outcome: FishingTurnOutcome.timeout,
        pointsEarned: 0,
        comboAfter: 0,
      ),
    );
    _safeNotify();
    _scheduleAdvance();
  }

  void _scheduleAdvance() {
    _advanceTimer?.cancel();
    _advanceTimer = Timer(turnTransitionDelay, () {
      if (_disposed) return;
      if (_lives <= 0 || _currentIndex + 1 >= _questions.length) {
        _isFinished = true;
        _countdownTimer?.cancel();
        _safeNotify();
        return;
      }

      _currentIndex++;
      _isTurnLocked = false;
      _lastOutcome = null;
      _lastPointsEarned = 0;
      _caughtOptionIds.clear();
      _wrongOptionId = null;
      _startTurnTimer();
      _safeNotify();
    });
  }

  /// Resets the game cleanly and re-shuffles fish lanes for a fresh replay.
  void restart({Random? random}) {
    if (_disposed) return;
    _countdownTimer?.cancel();
    _advanceTimer?.cancel();
    final rng = random ?? Random();

    _questions = _sourceQuestions.map((q) {
      final shuffled = List<FishOption>.from(q.options)..shuffle(rng);
      final relabeled = [
        for (var i = 0; i < shuffled.length; i++)
          FishOption(
            id: shuffled[i].id,
            label: String.fromCharCode(65 + i),
            content: shuffled[i].content,
            isCorrect: shuffled[i].isCorrect,
            laneIndex: i,
            palette: shuffled[i].palette,
            movingRight: i.isEven,
            speedFactor: 0.85 + rng.nextDouble() * 0.45,
            phaseOffset: rng.nextDouble(),
          ),
      ];
      return FishingQuestion(
        questionId: q.questionId,
        content: q.content,
        type: q.type,
        options: relabeled,
        correctOptionIds: q.correctOptionIds,
        explanation: q.explanation,
      );
    }).toList();

    _currentIndex = 0;
    _lives = maxLives;
    _score = 0;
    _combo = 0;
    _maxCombo = 0;
    _secondsLeft = secondsPerQuestion;
    _isTurnLocked = false;
    _isFinished = false;
    _lastOutcome = null;
    _lastPointsEarned = 0;
    _caughtOptionIds.clear();
    _wrongOptionId = null;
    _records.clear();

    if (_questions.isNotEmpty) {
      _startTurnTimer();
    }
    _safeNotify();
  }

  void _safeNotify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _countdownTimer?.cancel();
    _advanceTimer?.cancel();
    super.dispose();
  }
}
