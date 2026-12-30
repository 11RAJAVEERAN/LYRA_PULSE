import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';

class AuthScaffold extends StatelessWidget {
  final Widget child;
  final bool showBackgroundImage;

  const AuthScaffold({
    super.key,
    required this.child,
    this.showBackgroundImage = true,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.authFieldBackground,
      body: Stack(
        children: [
          if (showBackgroundImage)
            Positioned.fill(
              child: Image.asset(
                'assets/images/login_bg.webp',
                fit: BoxFit.cover,
              ),
            ),
          SafeArea(
            child: showBackgroundImage
                ? LayoutBuilder(
                    builder: (context, constraints) {
                      final panelHeight = constraints.maxHeight *
                          (constraints.maxHeight < 640 ? 0.64 : 0.41);
                      return Column(
                        children: [
                          const Expanded(child: SizedBox()),
                          Container(
                            width: double.infinity,
                            height: panelHeight,
                            padding: const EdgeInsets.fromLTRB(
                              AppDimensions.pagePadding,
                              16,
                              AppDimensions.pagePadding,
                              12,
                            ),
                            decoration: const BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.only(
                                topLeft:
                                    Radius.circular(AppDimensions.cardRadius),
                                topRight:
                                    Radius.circular(AppDimensions.cardRadius),
                              ),
                            ),
                            child: SingleChildScrollView(child: child),
                          ),
                        ],
                      );
                    },
                  )
                : SizedBox.expand(
                    child: Container(
                      color: AppColors.authFieldBackground,
                      padding: const EdgeInsets.fromLTRB(
                        AppDimensions.pagePadding,
                        16,
                        AppDimensions.pagePadding,
                        12,
                      ),
                      child: child,
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
