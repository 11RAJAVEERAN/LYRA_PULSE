
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../routes/app_routes.dart';

class SplashView extends StatefulWidget {
  const SplashView({super.key});

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView>
    with SingleTickerProviderStateMixin {
  static const Color navy = Color(0xFF001638);
  static const Color blue = Color(0xFF078EFF);
  static const Color cyan = Color(0xFF00C8FF);

  late AnimationController _animationController;
  late Animation<double> _fadeAnimation;

  @override
  void initState() {
    super.initState();

    SystemChrome.setSystemUIOverlayStyle(
      const SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.light,
        systemNavigationBarColor: navy,
        systemNavigationBarIconBrightness: Brightness.light,
      ),
    );

    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );

    _fadeAnimation = CurvedAnimation(
      parent: _animationController,
      curve: Curves.easeIn,
    );

    _animationController.forward();

    Timer(const Duration(seconds: 4), () {
      if (mounted) {
        Get.offAllNamed(Routes.login);
      }
    });
  }

  @override
  void dispose() {
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: navy,
      body: SizedBox.expand(
        child: Stack(
          children: [
            // Background
            Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Color(0xFF001D49),
                    Color(0xFF001333),
                    Color(0xFF000D27),
                  ],
                ),
              ),
            ),

            // Blue wave decorations
            const Positioned.fill(
              child: CustomPaint(
                painter: SplashWavePainter(),
              ),
            ),

            // Main content
            SafeArea(
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 22),
                  child: Column(
                    children: [
                      const SizedBox(height: 12),

                      // Top header
                      const Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'LYRATECH',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 2.2,
                            ),
                          ),
                          Text(
                            'WORKFORCE SUITE',
                            style: TextStyle(
                              color: Color(0xFF86B9EB),
                              fontSize: 9,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.5,
                            ),
                          ),
                        ],
                      ),

                      const Spacer(flex: 5),

                      // LP Logo
                      Container(
                        width: 116,
                        height: 108,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(23),
                          color: const Color(0xFF082653).withValues(
                            alpha: 0.55,
                          ),
                          border: Border.all(
                            color: const Color(0xFF168EFF),
                            width: 1.8,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: blue.withValues(alpha: 0.12),
                              blurRadius: 22,
                              spreadRadius: 2,
                            ),
                          ],
                        ),
                        alignment: Alignment.center,
                        child: const Text(
                          'LP',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 54,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -3,
                            height: 1,
                          ),
                        ),
                      ),

                      const SizedBox(height: 27),

                      // App name
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: RichText(
                          text: const TextSpan(
                            children: [
                              TextSpan(
                                text: 'LYRA ',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 39,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.2,
                                ),
                              ),
                              TextSpan(
                                text: 'PLUSE',
                                style: TextStyle(
                                  color: Color(0xFF079EFF),
                                  fontSize: 39,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      const SizedBox(height: 2),

                      // Administration platform
                      const FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          'ADMINISTRATION PLATFORM',
                          style: TextStyle(
                            color: Color(0xFF46C8FF),
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 2.3,
                          ),
                        ),
                      ),

                      const SizedBox(height: 20),

                      // Glowing divider
                      Container(
                        width: 170,
                        height: 2,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [
                              Colors.transparent,
                              Color(0xFF087DFF),
                              Color(0xFF00D5FF),
                              Color(0xFF087DFF),
                              Colors.transparent,
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: cyan.withValues(alpha: 0.65),
                              blurRadius: 9,
                              spreadRadius: 1,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 22),

                      // Tagline
                      const Text(
                        'People. Process. Performance.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: Color(0xFFE2EAF7),
                          fontSize: 15,
                          fontStyle: FontStyle.italic,
                          fontWeight: FontWeight.w400,
                          letterSpacing: 0.2,
                        ),
                      ),

                      const Spacer(flex: 5),

                      // Circular loading
                      const SizedBox(
                        width: 36,
                        height: 36,
                        child: CircularProgressIndicator(
                          strokeWidth: 4,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Color(0xFF078EFF),
                          ),
                          backgroundColor: Color(0xFF123C70),
                        ),
                      ),

                      const SizedBox(height: 10),

                      const Text(
                        'Loading...',
                        style: TextStyle(
                          color: Color(0xFFDCE7F7),
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),

                      const Spacer(flex: 4),

                      // Footer
                      Row(
                        children: [
                          Expanded(
                            child: Container(
                              height: 1,
                              color: const Color(0xFF5C91C8),
                            ),
                          ),
                          const SizedBox(width: 17),
                          const Text(
                            'POWERED BY LYRATECH',
                            style: TextStyle(
                              color: Color(0xFF8BBBEA),
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 2.5,
                            ),
                          ),
                          const SizedBox(width: 17),
                          Expanded(
                            child: Container(
                              height: 1,
                              color: const Color(0xFF5C91C8),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 13),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// Top and bottom blue wave design
class SplashWavePainter extends CustomPainter {
  const SplashWavePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final topPath = Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..cubicTo(
        size.width * 0.77,
        size.height * 0.07,
        size.width * 0.50,
        size.height * 0.02,
        size.width * 0.25,
        size.height * 0.11,
      )
      ..cubicTo(
        size.width * 0.13,
        size.height * 0.15,
        size.width * 0.06,
        size.height * 0.15,
        0,
        size.height * 0.19,
      )
      ..close();

    final topPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          Color(0xFF075DD6),
          Color(0xFF063E91),
          Color(0xFF001B48),
        ],
      ).createShader(
        Rect.fromLTWH(0, 0, size.width, size.height * 0.20),
      );

    canvas.drawPath(topPath, topPaint);

    // Top wave highlight
    final topLine = Path()
      ..moveTo(0, size.height * 0.19)
      ..cubicTo(
        size.width * 0.25,
        size.height * 0.10,
        size.width * 0.48,
        size.height * 0.02,
        size.width * 0.68,
        0,
      );

    canvas.drawPath(
      topLine,
      Paint()
        ..color = const Color(0xFF168EFF).withValues(alpha: 0.8)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Bottom wave
    final bottomPath = Path()
      ..moveTo(size.width, size.height * 0.70)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width * 0.48, size.height)
      ..cubicTo(
        size.width * 0.62,
        size.height * 0.91,
        size.width * 0.80,
        size.height * 0.89,
        size.width,
        size.height * 0.70,
      )
      ..close();

    final bottomPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color(0xFF001C4C),
          Color(0xFF0754B7),
          Color(0xFF078EFF),
        ],
      ).createShader(
        Rect.fromLTWH(
          size.width * 0.45,
          size.height * 0.70,
          size.width * 0.55,
          size.height * 0.30,
        ),
      );

    canvas.drawPath(bottomPath, bottomPaint);

    // Bottom wave highlight
    final bottomLine = Path()
      ..moveTo(size.width * 0.52, size.height)
      ..cubicTo(
        size.width * 0.66,
        size.height * 0.91,
        size.width * 0.84,
        size.height * 0.87,
        size.width,
        size.height * 0.70,
      );

    canvas.drawPath(
      bottomLine,
      Paint()
        ..color = const Color(0xFF159EFF)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2,
    );

    // Right bottom curved blue accent
    final accentPath = Path()
      ..moveTo(size.width, size.height * 0.78)
      ..cubicTo(
        size.width * 0.83,
        size.height * 0.91,
        size.width * 0.70,
        size.height * 0.95,
        size.width * 0.62,
        size.height,
      );

    canvas.drawPath(
      accentPath,
      Paint()
        ..color = const Color(0xFF168EFF).withValues(alpha: 0.65)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  @override
  bool shouldRepaint(covariant SplashWavePainter oldDelegate) => false;
}
