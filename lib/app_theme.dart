import 'dart:ui';

import 'package:flutter/material.dart';

class AppColors {
  static const text = Color(0xFF253149);
  static const muted = Color(0xFF7D879B);
  static const navy = Color(0xFF6475A6);
  static const navyDark = Color(0xFF52638F);
  static const blue = Color(0xFF8AB4D8);
  static const surface = Color(0xFFF7F8FC);
  static const border = Color(0xFFE8EBF4);
  static const opened = Color(0xFF4B9F8A);
  static const openedSoft = Color(0xFFE1F4EC);
  static const closed = Color(0xFFE49A78);
  static const closedSoft = Color(0xFFFFEEE5);
  static const danger = Color(0xFFD96B79);
  static const lavender = Color(0xFFDDE1F8);
  static const mint = Color(0xFFDDF3EC);
  static const pink = Color(0xFFF7DFE8);
  static const ice = Color(0xFFE5EFFA);
}

ThemeData buildAppTheme() {
  final colorScheme = ColorScheme.fromSeed(
    seedColor: AppColors.navy,
    brightness: Brightness.light,
  ).copyWith(
    primary: AppColors.navy,
    secondary: AppColors.blue,
    surface: Colors.white,
    error: AppColors.danger,
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppColors.surface,
    fontFamily: 'Inter',
    textTheme: const TextTheme(
      headlineMedium: TextStyle(color: AppColors.text, fontWeight: FontWeight.w900, letterSpacing: -0.5),
      titleLarge: TextStyle(color: AppColors.text, fontWeight: FontWeight.w900),
      titleMedium: TextStyle(color: AppColors.text, fontWeight: FontWeight.w800),
      bodyMedium: TextStyle(color: AppColors.text),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.transparent,
      foregroundColor: AppColors.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    cardTheme: CardThemeData(
      color: Colors.white.withValues(alpha: 0.72),
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: Colors.white.withValues(alpha: 0.72),
      contentPadding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: const BorderSide(color: AppColors.blue, width: 1.5)),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.navy,
        foregroundColor: Colors.white,
        minimumSize: const Size.fromHeight(52),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        textStyle: const TextStyle(fontWeight: FontWeight.w800),
      ),
    ),
  );
}

class GlassBackground extends StatelessWidget {
  const GlassBackground({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFF4F7FF), Color(0xFFE8F0FB), Color(0xFFF7F2FC)],
          stops: [0.0, 0.58, 1.0],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _CurvedGlassPainter()),
          Positioned(top: -50, right: -45, child: _Glow(size: 220, color: const Color(0xFFAEBCE8))),
          Positioned(top: 220, left: -110, child: _Glow(size: 210, color: const Color(0xFFCDE7F2))),
          Positioned(bottom: -60, right: -100, child: _Glow(size: 260, color: const Color(0xFFDCCDEB))),
          child,
        ],
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.55)),
    );
  }
}

class GlassCard extends StatelessWidget {
  const GlassCard({super.key, required this.child, this.padding = const EdgeInsets.all(18), this.color, this.borderRadius = 24});
  final Widget child;
  final EdgeInsets padding;
  final Color? color;
  final double borderRadius;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(borderRadius);
    return ClipRRect(
      borderRadius: radius,
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [(color ?? Colors.white).withValues(alpha: 0.68), Colors.white.withValues(alpha: 0.34)]),
            borderRadius: radius,
            border: Border.all(color: Colors.white.withValues(alpha: 0.82), width: 1.2),
            boxShadow: [
              BoxShadow(color: const Color(0xFF7187B3).withValues(alpha: 0.14), blurRadius: 24, spreadRadius: 1, offset: const Offset(0, 10)),
              BoxShadow(color: Colors.white.withValues(alpha: 0.50), blurRadius: 10, offset: const Offset(-4, -4)),
            ],
          ),
          child: child,
        ),
      ),
    );
  }
}

class _CurvedGlassPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final upper = Paint()..color = const Color(0xFFBBCDF2).withValues(alpha: 0.22);
    final middle = Paint()..color = const Color(0xFFCBC2EA).withValues(alpha: 0.16);

    final upperPath = Path()
      ..moveTo(0, size.height * 0.18)
      ..quadraticBezierTo(size.width * 0.40, size.height * 0.05, size.width, size.height * 0.24)
      ..lineTo(size.width, size.height * 0.42)
      ..quadraticBezierTo(size.width * 0.54, size.height * 0.26, 0, size.height * 0.46)
      ..close();

    final lowerPath = Path()
      ..moveTo(size.width, size.height * 0.48)
      ..quadraticBezierTo(size.width * 0.58, size.height * 0.72, 0, size.height * 0.58)
      ..lineTo(0, size.height)
      ..lineTo(size.width, size.height)
      ..close();

    canvas.drawPath(upperPath, upper);
    canvas.drawPath(lowerPath, middle);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
