import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_text_styles.dart';
import 'splash_controller.dart';

class SplashView extends GetView<SplashController> {
  const SplashView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.splashPageBackground,
      body: Stack(
        children: [
          // Background
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  AppColors.surface,
                  AppColors.splashGradientMid,
                  AppColors.splashGradientEnd,
                ],
              ),
            ),
          ),

          // Top left blue curves
          Positioned(
            top: -90,
            left: -105,
            child: CustomPaint(
              size: const Size(260, 260),
              painter: TopWavePainter(),
            ),
          ),

          // Top right dots
          const Positioned(
            top: 0,
            right: 0,
            child: DotPattern(),
          ),

          // Bottom right blue waves
          Positioned(
            bottom: -5,
            right: -5,
            left: -5,
            child: SizedBox(
              height: 240,
              child: CustomPaint(
                painter: BottomWavePainter(),
              ),
            ),
          ),

          // Bottom left dots
          const Positioned(
            bottom: 20,
            left: 0,
            child: DotPattern(),
          ),

          // Main content
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                return SizedBox(
                  width: double.infinity,
                  height: constraints.maxHeight,
                  child: Column(
                    children: [
                      const Spacer(flex: 3),

                      // Fingerprint logo
                      const Icon(
                        Icons.fingerprint_rounded,
                        size: 80,
                        color: AppColors.splashBrandBlue,
                      ),

                      const SizedBox(height: 10),

                      // App name
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: 'Lyra ',
                              style: AppTextStyles.display.copyWith(
                                fontSize: AppTextStyles.size32,
                                fontWeight: AppTextStyles.weightBold,
                                color: AppColors.splashNavy,
                                letterSpacing: -1.5,
                              ),
                            ),
                            TextSpan(
                              text: 'Pulse',
                              style: AppTextStyles.display.copyWith(
                                fontSize: AppTextStyles.size32,
                                fontWeight: AppTextStyles.weightBold,
                                color: AppColors.splashBrandBlue,
                                letterSpacing: -1.5,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 12),

                      // Admin badge
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 44,
                            height: 1,
                            color: AppColors.splashRuleBlue,
                          ),
                          const SizedBox(width: 12),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 20,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(
                                AppDimensions.cardRadius,
                              ),
                              gradient: const LinearGradient(
                                colors: [
                                  AppColors.splashBadgeBlueDark,
                                  AppColors.splashBadgeBlue,
                                ],
                              ),
                            ),
                            child: Text(
                              'Admin',
                              style: AppTextStyles.button.copyWith(
                                color: AppColors.surface,
                                fontSize: AppTextStyles.size14,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Container(
                            width: 44,
                            height: 1,
                            color: AppColors.splashRuleBlue,
                          ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // Tagline
                      Text(
                        'Manage  •  Monitor  •  Grow',
                        style: AppTextStyles.bodySmall.copyWith(
                          fontSize: AppTextStyles.size11,
                          fontWeight: AppTextStyles.weightMedium,
                          letterSpacing: 1,
                          color: AppColors.splashTagline,
                        ),
                      ),

                      const Spacer(flex: 2),

                      // Loading indicator
                      const SizedBox(
                        width: 30,
                        height: 30,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.8,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            AppColors.splashBrandBlue,
                          ),
                          backgroundColor: AppColors.splashProgressTrack,
                        ),
                      ),

                      const Spacer(flex: 3),

                      // Powered by LYRATECH
                      Padding(
                        padding: const EdgeInsets.only(bottom: 20),
                        child: Column(
                          children: [
                            Text(
                              'Powered by',
                              style: AppTextStyles.bodySmall.copyWith(
                                color: AppColors.splashNavy,
                                fontSize: AppTextStyles.size9,
                                fontWeight: AppTextStyles.weightMedium,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'L Y R A T E C H',
                              style: AppTextStyles.label.copyWith(
                                color: AppColors.splashNavy,
                                fontSize: AppTextStyles.size11,
                                fontWeight: AppTextStyles.weightSemiBold,
                                letterSpacing: 1.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

// Top left curved design
class TopWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..shader = const LinearGradient(
        colors: [
          AppColors.splashTopWaveBlue,
          AppColors.splashTopWavePale,
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(
        Rect.fromLTWH(0, 0, size.width, size.height),
      );

    final path = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..cubicTo(
        size.width * 0.75,
        size.height * 0.35,
        size.width * 0.50,
        size.height * 0.65,
        0,
        size.height,
      )
      ..close();

    canvas.drawPath(path, paint);

    final secondPaint = Paint()
      ..color = AppColors.splashWaveGlow.withValues(alpha: 0.45);

    final secondPath = Path()
      ..moveTo(size.width * 0.35, 0)
      ..lineTo(size.width, 0)
      ..cubicTo(
        size.width * 0.80,
        size.height * 0.35,
        size.width * 0.65,
        size.height * 0.65,
        size.width * 0.30,
        size.height,
      )
      ..lineTo(size.width * 0.20, size.height)
      ..close();

    canvas.drawPath(secondPath, secondPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// Bottom blue wave design
class BottomWavePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final firstPath = Path()
      ..moveTo(size.width, size.height * 0.05)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..cubicTo(
        size.width * 0.35,
        size.height * 0.95,
        size.width * 0.65,
        size.height * 0.88,
        size.width,
        size.height * 0.05,
      )
      ..close();

    final firstPaint = Paint()
      ..shader = const LinearGradient(
        colors: [
          AppColors.splashBottomWavePale,
          AppColors.splashBottomWaveBlue,
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(
        Rect.fromLTWH(0, 0, size.width, size.height),
      );

    canvas.drawPath(firstPath, firstPaint);

    final secondPath = Path()
      ..moveTo(size.width, size.height * 0.28)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..cubicTo(
        size.width * 0.40,
        size.height * 0.95,
        size.width * 0.70,
        size.height * 0.80,
        size.width,
        size.height * 0.28,
      )
      ..close();

    final secondPaint = Paint()
      ..shader = const LinearGradient(
        colors: [
          AppColors.splashBottomWaveBright,
          AppColors.splashBottomWaveDark,
        ],
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
      ).createShader(
        Rect.fromLTWH(0, 0, size.width, size.height),
      );

    canvas.drawPath(secondPath, secondPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

// Dotted pattern
class DotPattern extends StatelessWidget {
  const DotPattern({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 115,
      height: 115,
      child: CustomPaint(
        painter: DotPainter(),
      ),
    );
  }
}

class DotPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = AppColors.splashDotBlue.withValues(alpha: 0.32);

    for (double x = 5; x < size.width; x += 14) {
      for (double y = 5; y < size.height; y += 14) {
        canvas.drawCircle(
          Offset(x, y),
          2,
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
