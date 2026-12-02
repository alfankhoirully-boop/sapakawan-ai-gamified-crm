import 'package:flutter/material.dart';

class DuoPalette {
  static const Color featherGreen = Color(0xFF58CC02);
  static const Color maskGreen = Color(0xFF46A302);
  static const Color macawBlue = Color(0xFF1CB0F6);
  static const Color macawBlueShadow = Color(0xFF1899D6);
  static const Color foxOrange = Color(0xFFFF9600);
  static const Color foxOrangeShadow = Color(0xFFCC7800);
  static const Color beeYellow = Color(0xFFFFC800);
  static const Color cardinalRed = Color(0xFFFF4B4B);
  static const Color beetlePurple = Color(0xFFCE82FF);
  static const Color swanGray = Color(0xFFE5E5E5);
  static const Color hareGray = Color(0xFFAFAFAF);
  static const Color eelDark = Color(0xFF4B4B4B);
  static const Color snowWhite = Color(0xFFFFFFFF);
  static const Color polarBg = Color(0xFFF7F7F7);

  static ThemeData buildTheme() {
    return ThemeData(
      useMaterial3: true,
      scaffoldBackgroundColor: polarBg,
      colorScheme: ColorScheme.fromSeed(
        seedColor: featherGreen,
        primary: featherGreen,
        secondary: macawBlue,
        surface: snowWhite,
      ),
      fontFamily: 'Roboto',
      appBarTheme: const AppBarTheme(
        backgroundColor: snowWhite,
        foregroundColor: eelDark,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: eelDark,
          fontSize: 20,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.3,
        ),
      ),
    );
  }
}

/// Tombol 3D khas Duolingo dengan border bawah tebal yang membal saat ditekan
class Duo3DButton extends StatefulWidget {
  final String label;
  final IconData? icon;
  final Color color;
  final Color shadowColor;
  final Color textColor;
  final VoidCallback? onPressed;
  final bool isLoading;

  const Duo3DButton({
    super.key,
    required this.label,
    this.icon,
    this.color = DuoPalette.featherGreen,
    this.shadowColor = DuoPalette.maskGreen,
    this.textColor = Colors.white,
    this.onPressed,
    this.isLoading = false,
  });

  @override
  State<Duo3DButton> createState() => _Duo3DButtonState();
}

class _Duo3DButtonState extends State<Duo3DButton> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onPressed == null || widget.isLoading;
    final bg = disabled ? DuoPalette.swanGray : widget.color;
    final shadow = disabled ? DuoPalette.hareGray : widget.shadowColor;

    return GestureDetector(
      onTapDown: disabled ? null : (_) => setState(() => _pressed = true),
      onTapUp: disabled
          ? null
          : (_) {
              setState(() => _pressed = false);
              widget.onPressed?.call();
            },
      onTapCancel: () => setState(() => _pressed = false),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 80),
        margin: EdgeInsets.only(top: _pressed ? 4 : 0, bottom: _pressed ? 0 : 4),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(16),
          boxShadow: _pressed
              ? []
              : [
                  BoxShadow(
                    color: shadow,
                    offset: const Offset(0, 4),
                    blurRadius: 0,
                  ),
                ],
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (widget.isLoading)
              const SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white),
              )
            else ...[
              if (widget.icon != null) ...[
                Icon(widget.icon, color: disabled ? DuoPalette.hareGray : widget.textColor, size: 22),
                const SizedBox(width: 8),
              ],
              Text(
                widget.label.toUpperCase(),
                style: TextStyle(
                  color: disabled ? DuoPalette.hareGray : widget.textColor,
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                  letterSpacing: 0.8,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Kartu berbingkai tebal khas Duolingo untuk quest dan status
class DuoCard extends StatelessWidget {
  final Widget child;
  final Color borderColor;
  final Color backgroundColor;
  final EdgeInsetsGeometry padding;

  const DuoCard({
    super.key,
    required this.child,
    this.borderColor = DuoPalette.swanGray,
    this.backgroundColor = DuoPalette.snowWhite,
    this.padding = const EdgeInsets.all(16),
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor, width: 2),
        boxShadow: [
          BoxShadow(
            color: borderColor,
            offset: const Offset(0, 3),
            blurRadius: 0,
          ),
        ],
      ),
      child: child,
    );
  }
}
