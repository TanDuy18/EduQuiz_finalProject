import 'dart:math';

import 'package:eduquiz/core/theme/app_theme.dart';
import 'package:eduquiz/core/widgets/motion_widgets.dart';
import 'package:eduquiz/features/home/widgets/home_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../domain/fishing_models.dart';

enum FishVisualState { swimming, caughtCorrect, wrongPicked, revealCorrect }

/// Interactive swimming fish carrying a single answer option.
/// Painted with a lightweight CustomPainter and a readable high-contrast answer label.
class FishWidget extends StatelessWidget {
  const FishWidget({
    super.key,
    required this.option,
    required this.facingRight,
    required this.tailPhase,
    required this.visualState,
    required this.maxWidth,
    required this.onTap,
  });

  final FishOption option;
  final bool facingRight;
  final double tailPhase;
  final FishVisualState visualState;
  final double maxWidth;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final isCaught = visualState == FishVisualState.caughtCorrect;
    final isWrong = visualState == FishVisualState.wrongPicked;
    final isReveal = visualState == FishVisualState.revealCorrect;
    final dur = motionDuration(context, 240);

    final (pillBg, pillBorder, badgeBg, badgeFg) = switch (visualState) {
      FishVisualState.caughtCorrect || FishVisualState.revealCorrect => (
        const Color(0xFFDCFCE7),
        const Color(0xFF16A34A),
        const Color(0xFF16A34A),
        Colors.white,
      ),
      FishVisualState.wrongPicked => (
        const Color(0xFFFFE4E6),
        const Color(0xFFE11D48),
        const Color(0xFFE11D48),
        Colors.white,
      ),
      FishVisualState.swimming => (
        Colors.white.withValues(alpha: 0.95),
        option.palette.body,
        option.palette.fin,
        Colors.white,
      ),
    };

    final fishIcon = SizedBox(
      width: 44,
      height: 30,
      child: CustomPaint(
        painter: _TropicalFishPainter(
          palette: isWrong
              ? const FishPalette(
                  body: Color(0xFFE11D48),
                  fin: Color(0xFF9F1239),
                  stripe: Color(0xFFFFE4E6),
                )
              : (isCaught || isReveal)
              ? const FishPalette(
                  body: Color(0xFF22C55E),
                  fin: Color(0xFF15803D),
                  stripe: Color(0xFFDCFCE7),
                )
              : option.palette,
          facingRight: facingRight,
          tailSwing: sin(tailPhase) * 0.28,
        ),
      ),
    );

    final pill = ConstrainedBox(
      constraints: BoxConstraints(
        minWidth: 112,
        maxWidth: (maxWidth - 48).clamp(112.0, 220.0),
        minHeight: 46,
      ),
      child: AnimatedContainer(
        duration: dur,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        decoration: BoxDecoration(
          color: pillBg,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: pillBorder,
            width: (isCaught || isWrong || isReveal) ? 2.2 : 1.6,
          ),
          boxShadow: [
            BoxShadow(
              color: (isCaught || isReveal)
                  ? const Color(0xFF22C55E).withValues(alpha: 0.45)
                  : isWrong
                  ? const Color(0xFFE11D48).withValues(alpha: 0.4)
                  : const Color(0xFF07223B).withValues(alpha: 0.22),
              blurRadius: (isCaught || isReveal) ? 14 : 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: badgeBg,
                shape: BoxShape.circle,
              ),
              child: Text(
                option.label,
                style: AppTheme.heading2(
                  size: 11,
                  color: badgeFg,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                option.content,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTheme.body(
                  size: 13,
                  color: kInk,
                  weight: FontWeight.w700,
                  height: 1.25,
                ),
              ),
            ),
          ],
        ),
      ),
    );

    // Subtle shake animation on wrong pick
    Widget body = TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: isWrong ? 1 : 0),
      duration: motionDuration(context, 360),
      builder: (_, t, child) {
        final dx = isWrong ? sin(t * pi * 6) * 7 * (1 - t) : 0.0;
        return Transform.translate(offset: Offset(dx, 0), child: child);
      },
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: facingRight
            ? [pill, const SizedBox(width: 4), fishIcon]
            : [fishIcon, const SizedBox(width: 4), pill],
      ),
    );

    return Semantics(
      button: true,
      label: 'Cá đáp án ${option.label}: ${option.content}',
      child: AnimatedOpacity(
        opacity: isCaught ? 0.0 : 1.0,
        duration: motionDuration(context, 280),
        curve: Curves.easeOut,
        child: AnimatedScale(
          scale: isCaught ? 1.18 : 1.0,
          duration: motionDuration(context, 240),
          curve: Curves.easeOutBack,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: body,
          ),
        ),
      ),
    );
  }
}

/// Ocean arena hosting all swimming fish in non-overlapping horizontal swim lanes.
/// Uses a SINGLE AnimationController for high performance on mid-range Android phones.
class FishOceanArena extends StatefulWidget {
  const FishOceanArena({
    super.key,
    required this.question,
    required this.caughtOptionIds,
    required this.wrongOptionId,
    required this.isTurnLocked,
    required this.lastOutcome,
    required this.lastPointsEarned,
    required this.combo,
    required this.onFishTap,
  });

  final FishingQuestion question;
  final Set<int> caughtOptionIds;
  final int? wrongOptionId;
  final bool isTurnLocked;
  final FishingTurnOutcome? lastOutcome;
  final int lastPointsEarned;
  final int combo;
  final ValueChanged<int> onFishTap;

  @override
  State<FishOceanArena> createState() => _FishOceanArenaState();
}

class _FishOceanArenaState extends State<FishOceanArena>
    with SingleTickerProviderStateMixin {
  late final AnimationController _swimController;
  Offset? _tapRipplePos;
  int _rippleNonce = 0;

  @override
  void initState() {
    super.initState();
    _swimController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 12),
    )..repeat();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    if (disableAnim && _swimController.isAnimating) {
      _swimController.stop();
    } else if (!disableAnim && !_swimController.isAnimating) {
      _swimController.repeat();
    }
  }

  @override
  void dispose() {
    _swimController.dispose();
    super.dispose();
  }

  void _triggerTap(int optionId, Offset localPos) {
    if (widget.isTurnLocked) return;
    HapticFeedback.lightImpact();
    setState(() {
      _tapRipplePos = localPos;
      _rippleNonce++;
    });
    widget.onFishTap(optionId);
  }

  FishVisualState _stateFor(FishOption opt) {
    if (widget.caughtOptionIds.contains(opt.id)) {
      return FishVisualState.caughtCorrect;
    }
    if (widget.wrongOptionId == opt.id) {
      return FishVisualState.wrongPicked;
    }
    if (widget.isTurnLocked && opt.isCorrect) {
      return FishVisualState.revealCorrect;
    }
    return FishVisualState.swimming;
  }

  @override
  Widget build(BuildContext context) {
    final options = widget.question.options;

    return LayoutBuilder(
      builder: (context, constraints) {
        final arenaW = constraints.maxWidth;
        final arenaH = constraints.maxHeight;
        final laneCount = options.length.clamp(2, 6);
        final laneH = arenaH / laneCount;
        final maxFishWidth = (arenaW * 0.72).clamp(170.0, 268.0);
        final horizontalTravel = (arenaW - maxFishWidth - 16).clamp(0.0, 260.0);

        return Stack(
          clipBehavior: Clip.hardEdge,
          children: [
            // Subtle ocean bubbles backdrop (single lightweight paint pass)
            const Positioned.fill(
              child: IgnorePointer(
                child: CustomPaint(painter: _OceanDecorPainter()),
              ),
            ),

            // Non-overlapping swimming fish lanes driven by ONE AnimationController
            AnimatedBuilder(
              animation: _swimController,
              builder: (context, _) {
                final t = _swimController.value;
                return Stack(
                  children: [
                    for (final opt in options)
                      _buildLaneFish(
                        opt: opt,
                        t: t,
                        laneH: laneH,
                        maxFishWidth: maxFishWidth,
                        horizontalTravel: horizontalTravel,
                      ),
                  ],
                );
              },
            ),

            // Tap "shot" splash ring animation
            if (_tapRipplePos != null)
              Positioned(
                left: _tapRipplePos!.dx - 34,
                top: _tapRipplePos!.dy - 34,
                child: IgnorePointer(
                  child: TweenAnimationBuilder<double>(
                    key: ValueKey('ripple_$_rippleNonce'),
                    tween: Tween<double>(begin: 0, end: 1),
                    duration: motionDuration(context, 360),
                    curve: Curves.easeOutCubic,
                    builder: (_, v, _) => Opacity(
                      opacity: (1 - v).clamp(0.0, 1.0),
                      child: SizedBox(
                        width: 68,
                        height: 68,
                        child: CustomPaint(
                          painter: _SplashRingPainter(progress: v),
                        ),
                      ),
                    ),
                  ),
                ),
              ),

            // Turn feedback toast inside ocean zone
            Positioned(
              left: 16,
              right: 16,
              bottom: 12,
              child: IgnorePointer(
                child: Center(
                  child: AnimatedSwitcher(
                    duration: motionDuration(context, 200),
                    child: _buildOutcomePill(),
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildLaneFish({
    required FishOption opt,
    required double t,
    required double laneH,
    required double maxFishWidth,
    required double horizontalTravel,
  }) {
    // Ping-pong triangle wave in [0, 1] so every fish stays 100% inside tappable bounds.
    final rawCycle = ((t * opt.speedFactor) + opt.phaseOffset) % 1.0;
    final forwardHalf = rawCycle < 0.5;
    final normX = forwardHalf ? rawCycle * 2 : (1.0 - rawCycle) * 2;
    final pingPongX = opt.movingRight ? normX : (1.0 - normX);
    final facingRight = opt.movingRight ? forwardHalf : !forwardHalf;

    final left = 8.0 + pingPongX * horizontalTravel;
    const fishApproxH = 56.0;
    final laneTop = opt.laneIndex * laneH;
    final maxBob = ((laneH - fishApproxH) * 0.25).clamp(0.0, 8.0);
    final bobY = sin((t * 2 * pi * 2) + opt.phaseOffset * 2 * pi) * maxBob;
    final top = (laneTop + (laneH - fishApproxH) / 2 + bobY).clamp(
      laneTop + 2,
      (laneTop + laneH - fishApproxH - 2).clamp(laneTop + 2, double.infinity),
    );

    final state = _stateFor(opt);
    final canTap =
        !widget.isTurnLocked && state == FishVisualState.swimming;

    return Positioned(
      key: ValueKey('fish_${opt.id}'),
      left: left,
      top: top,
      child: FishWidget(
        option: opt,
        facingRight: facingRight,
        tailPhase: (t * 2 * pi * 6) + opt.phaseOffset * 6,
        visualState: state,
        maxWidth: maxFishWidth,
        onTap: canTap
            ? () => _triggerTap(
                opt.id,
                Offset(left + maxFishWidth * 0.35, top + fishApproxH * 0.5),
              )
            : null,
      ),
    );
  }

  Widget _buildOutcomePill() {
    final outcome = widget.lastOutcome;
    if (outcome == null) return const SizedBox.shrink(key: ValueKey('none'));

    final (text, bg, icon) = switch (outcome) {
      FishingTurnOutcome.correct => (
        widget.combo >= 2
            ? '+${widget.lastPointsEarned} điểm · Combo x${widget.combo}!'
            : 'Chính xác! +${widget.lastPointsEarned} điểm',
        const Color(0xFF16A34A),
        Icons.check_circle_rounded,
      ),
      FishingTurnOutcome.wrong => (
        'Sai rồi! Mất 1 mạng',
        const Color(0xFFE11D48),
        Icons.cancel_rounded,
      ),
      FishingTurnOutcome.timeout => (
        'Hết thời gian! Mất 1 mạng',
        const Color(0xFFD97706),
        Icons.timer_off_rounded,
      ),
    };

    return Container(
      key: ValueKey('outcome_${outcome.name}_${widget.lastPointsEarned}'),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.22),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 17, color: Colors.white),
          const SizedBox(width: 6),
          Text(
            text,
            style: AppTheme.heading(
              size: 13,
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _TropicalFishPainter extends CustomPainter {
  const _TropicalFishPainter({
    required this.palette,
    required this.facingRight,
    required this.tailSwing,
  });

  final FishPalette palette;
  final bool facingRight;
  final double tailSwing;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    canvas.save();
    canvas.translate(cx, cy);
    if (!facingRight) canvas.scale(-1, 1);

    // Animated tail fin
    canvas.save();
    canvas.translate(-10, 0);
    canvas.rotate(tailSwing);
    final tailPath = Path()
      ..moveTo(0, 0)
      ..lineTo(-11, -9)
      ..quadraticBezierTo(-8, 0, -11, 9)
      ..close();
    canvas.drawPath(tailPath, Paint()..color = palette.fin);
    canvas.restore();

    // Top dorsal fin
    final dorsal = Path()
      ..moveTo(-5, -8)
      ..quadraticBezierTo(1, -15, 7, -8)
      ..close();
    canvas.drawPath(dorsal, Paint()..color = palette.fin);

    // Fish body
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(2, 0), width: 28, height: 18),
      Paint()..color = palette.body,
    );

    // Decorative stripe
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(-4, -7, 4, 14),
        const Radius.circular(2),
      ),
      Paint()..color = palette.stripe.withValues(alpha: 0.75),
    );

    // Eye
    canvas.drawCircle(
      const Offset(10, -2.5),
      2.8,
      Paint()..color = Colors.white,
    );
    canvas.drawCircle(
      const Offset(10.8, -2.5),
      1.3,
      Paint()..color = const Color(0xFF0F172A),
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TropicalFishPainter oldDelegate) =>
      oldDelegate.facingRight != facingRight ||
      oldDelegate.palette != palette ||
      (oldDelegate.tailSwing - tailSwing).abs() > 0.02;
}

class _SplashRingPainter extends CustomPainter {
  const _SplashRingPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = 8 + progress * 24;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = Colors.white.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3 * (1 - progress * 0.5),
    );
    for (var i = 0; i < 6; i++) {
      final angle = i * (pi / 3);
      final dotPos = Offset(
        center.dx + cos(angle) * (radius + 4),
        center.dy + sin(angle) * (radius + 4),
      );
      canvas.drawCircle(
        dotPos,
        2.5 * (1 - progress * 0.6),
        Paint()..color = const Color(0xFFBAE6FD),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _SplashRingPainter old) =>
      old.progress != progress;
}

class _OceanDecorPainter extends CustomPainter {
  const _OceanDecorPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final bubble = Paint()
      ..color = Colors.white.withValues(alpha: 0.14)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;
    final pts = [
      (0.12, 0.22, 7.0),
      (0.86, 0.18, 9.0),
      (0.24, 0.72, 6.0),
      (0.76, 0.66, 8.0),
      (0.52, 0.88, 5.0),
    ];
    for (final p in pts) {
      canvas.drawCircle(
        Offset(size.width * p.$1, size.height * p.$2),
        p.$3,
        bubble,
      );
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
