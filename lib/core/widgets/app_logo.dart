import 'package:flutter/material.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';

class AppLogo extends StatelessWidget {
  final double size;
  final double borderRadius;
  final bool showGlow;

  const AppLogo({
    super.key,
    this.size = 72,
    this.borderRadius = 18,
    this.showGlow = true,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(borderRadius),
        boxShadow: showGlow
            ? [
                BoxShadow(
                  color: AppColors.primary.withOpacity(0.4),
                  blurRadius: size * 0.35,
                  offset: Offset(0, size * 0.1),
                ),
                BoxShadow(
                  color: AppColors.secondary.withOpacity(0.25),
                  blurRadius: size * 0.5,
                  offset: Offset(0, size * 0.15),
                ),
              ]
            : null,
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(borderRadius),
        child: Image.asset(
          'assets/icons/app_icon.png',
          width: size,
          height: size,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) {
            // Elegant Vector Fallback
            return Container(
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(borderRadius),
                border: Border.all(color: Colors.white.withOpacity(0.3), width: 1.5),
              ),
              child: Center(
                child: Icon(
                  Icons.psychology,
                  color: Colors.white,
                  size: size * 0.6,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
