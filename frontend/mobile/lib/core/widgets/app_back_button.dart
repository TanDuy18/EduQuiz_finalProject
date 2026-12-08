import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Nút quay lại: vòng tròn viền xám mảnh, dấu "<" đậm có hai nét hơi cong
/// (theo Figma). Mọi kích thước đều tính theo tỉ lệ của [size].
class AppBackButton extends StatelessWidget {
  const AppBackButton({
    super.key,
    this.fallback = '/home',
    this.onTap,
    this.size = 44,
  });

  /// Trang sẽ về khi không có trang trước (mở thẳng link, tải lại web...)
  final String fallback;

  /// Tự xử lý khi bấm; để trống thì pop, hoặc go(fallback) nếu không pop được.
  final VoidCallback? onTap;

  /// Đường kính nút.
  final double size;

  static const _border = Color(0xFFB0B0B2);

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Quay lại',
      child: InkWell(
        onTap: onTap ??
            () => context.canPop() ? context.pop() : context.go(fallback),
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: size,
          height: size,
          child: CustomPaint(painter: _BackPainter()),
        ),
      ),
    );
  }
}

class _BackPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final d = size.width; // đường kính
    final c = Offset(d / 2, d / 2);

    // Vòng tròn viền xám (vẽ lùi vào nửa bề dày để không bị cắt mép)
    final borderW = d * 0.03;
    canvas.drawCircle(
      c,
      d / 2 - borderW / 2,
      Paint()
        ..color = AppBackButton._border
        ..style = PaintingStyle.stroke
        ..strokeWidth = borderW,
    );

    // Dấu "<": đo từ ảnh Figma, tính theo đường kính d, gốc ở tâm nút.
    Offset p(double x, double y) => Offset(c.dx + x * d, c.dy + y * d);

    final top = p(0.076, -0.18); // đầu trên
    final tip = p(-0.114, 0.0); // đỉnh nhọn bên trái
    final bottom = p(0.076, 0.18); // đầu dưới
    final ctrlTop = p(-0.007, -0.062); // độ cong nét trên
    final ctrlBottom = p(-0.007, 0.062); // độ cong nét dưới

    final path = Path()
      ..moveTo(top.dx, top.dy)
      ..quadraticBezierTo(ctrlTop.dx, ctrlTop.dy, tip.dx, tip.dy)
      ..quadraticBezierTo(ctrlBottom.dx, ctrlBottom.dy, bottom.dx, bottom.dy);

    canvas.drawPath(
      path,
      Paint()
        ..color = Colors.black
        ..style = PaintingStyle.stroke
        ..strokeWidth = d * 0.047
        ..strokeCap = StrokeCap.butt // hai đầu cắt phẳng
        ..strokeJoin = StrokeJoin.round, // đỉnh bo tròn
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
