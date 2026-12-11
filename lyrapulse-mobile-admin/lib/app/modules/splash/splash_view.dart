
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:get/get.dart';

import 'splash_controller.dart';

class SplashView extends GetView<SplashController> {
  const SplashView({super.key});

  static const Color navy = Color(0xFF102B63);
  static const Color blue = Color(0xFF0869D5);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F9FF),
      body: Stack(
        children: [

          // Background
          Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  Colors.white,
                  Color(0xFFF4F8FF),
                  Color(0xFFE8F3FF),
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
                        size: 100,
                        color: blue,
                      ),

                      const SizedBox(height: 14),

                      // App name
                      RichText(
                        text: TextSpan(
                          children: [
                            TextSpan(
                              text: 'Lyra ',
                              style: GoogleFonts.inter(
                                fontSize: 38,
                                fontWeight: FontWeight.w800,
                                color: navy,
                                letterSpacing: -1.5,
                              ),
                            ),
                            TextSpan(
                              text: 'Pulse',
                              style: GoogleFonts.inter(
                                fontSize: 38,
                                fontWeight: FontWeight.w800,
                                color: blue,
                                letterSpacing: -1.5,
                              ),
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Admin badge
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 60,
                            height: 1,
                            color: const Color(0xFF3978CF),
                          ),

                          const SizedBox(width: 12),

                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 28,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(30),
                              gradient: const LinearGradient(
                                colors: [
                                  Color(0xFF073F9F),
                                  Color(0xFF1689F5),
                                ],
                              ),
                            ),
                            child: Text(
                              'Admin',
                              style: GoogleFonts.inter(
                                color: Colors.white,
                                fontSize: 17,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),

                          const SizedBox(width: 12),

                          Container(
                            width: 60,
                            height: 1,
                            color: const Color(0xFF3978CF),
                          ),
                        ],
                      ),

                      const SizedBox(height: 22),

                      // Tagline
                      Text(
                        'Manage  •  Monitor  •  Grow',
                        style: GoogleFonts.inter(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 1.1,
                          color: const Color(0xFF18366E),
                        ),
                      ),

                      const Spacer(flex: 2),

                      // Loading indicator
                      const SizedBox(
                        width: 38,
                        height: 38,
                        child: CircularProgressIndicator(
                          strokeWidth: 3.2,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            blue,
                          ),
                          backgroundColor: Color(0xFFD8E9FF),
                        ),
                      ),

                      const Spacer(flex: 3),

                      // Powered by LYRATECH
                      Padding(
                        padding: const EdgeInsets.only(bottom: 28),
                        child: Column(
                          children: [
                            Text(
                              'Powered by',
                              style: GoogleFonts.inter(
                                color: navy,
                                fontSize: 10,
                                fontWeight: FontWeight.w500,
                              ),
                            ),

                            const SizedBox(height: 4),

                            Text(
                              'L Y R A T E C H',
                              style: GoogleFonts.inter(
                                color: navy,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 2,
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
          Color(0xFF55A9F8),
          Color(0xFFDDEEFF),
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
      ..color = const Color(0xFFB9DCFF).withOpacity(0.45);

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
          Color(0xFFB9DDFF),
          Color(0xFF62ACF7),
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
          Color(0xFF1687F4),
          Color(0xFF06469F),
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
      ..color = const Color(0xFF73B7F8).withOpacity(0.32);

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
