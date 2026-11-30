import 'package:flutter/material.dart';
import 'package:futuremug_interviewer/core/theme/app_colors.dart';

/// The futuremug logo (cropped, transparent) on a white rounded tile or
/// circle, sized for dark gradient backgrounds.
class BrandLogo extends StatelessWidget {
  const BrandLogo({super.key, this.size = 96, this.circle = false});

  final double size;
  final bool circle;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'futuremug logo',
      image: true,
      child: Container(
        width: size,
        height: size,
        padding: EdgeInsets.all(size * (circle ? 0.2 : 0.14)),
        decoration: BoxDecoration(
          color: Colors.white,
          shape: circle ? BoxShape.circle : BoxShape.rectangle,
          borderRadius: circle ? null : BorderRadius.circular(size * 0.28),
          boxShadow: const [
            BoxShadow(
              color: Color(0x40000000),
              blurRadius: 40,
              offset: Offset(0, 16),
            ),
          ],
        ),
        child: Image.asset(
          'assets/images/logo.png',
          fit: BoxFit.contain,
          filterQuality: FilterQuality.high,
          errorBuilder: (_, __, ___) => Icon(
            Icons.groups_rounded,
            color: AppColors.primary,
            size: size * 0.5,
          ),
        ),
      ),
    );
  }
}
