import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_text_styles.dart';
import 'auth_controller.dart';
import 'auth_scaffold.dart';

class LoginView extends GetView<AuthController> {
  const LoginView({super.key});

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // Blue Indicator
          Container(
            width: 50,
            height: 5,
            decoration: BoxDecoration(
              color: AppColors.authBlue,
              borderRadius: BorderRadius.circular(10),
            ),
          ),

          const SizedBox(height: 16),

          // Heading
          Text(
            'Sign In',
            style: AppTextStyles.headline.copyWith(
              fontSize: AppTextStyles.size20,
              fontWeight: AppTextStyles.weightSemiBold,
              color: AppColors.authTitle,
            ),
          ),

          const SizedBox(height: 4),

          Text(
            'Login to continue',
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.authTextMuted,
            ),
          ),

          const SizedBox(height: 20),

          // Mobile Number Label
          Text(
            'Mobile Number',
            style: AppTextStyles.label.copyWith(
              fontSize: AppTextStyles.size13,
              fontWeight: AppTextStyles.weightSemiBold,
              color: AppColors.authTitle,
            ),
          ),

          const SizedBox(height: 8),

          // Mobile Number Field
          Container(
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppDimensions.inputRadius),
              border: Border.all(
                color: AppColors.authFieldBorder,
              ),
            ),
            child: Row(
              children: [
                const SizedBox(width: 12),
                Text(
                  '+91',
                  style: AppTextStyles.body.copyWith(
                    fontSize: AppTextStyles.size14,
                    fontWeight: AppTextStyles.weightMedium,
                    color: AppColors.authTitle,
                  ),
                ),
                const Icon(
                  Icons.keyboard_arrow_down,
                  color: AppColors.authTextMuted,
                  size: 21,
                ),
                Container(
                  width: 1,
                  height: 32,
                  margin: const EdgeInsets.symmetric(
                    horizontal: 14,
                  ),
                  color: AppColors.authFieldBorder,
                ),
                Expanded(
                  child: TextField(
                    controller: controller.idCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 10,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    style: AppTextStyles.body.copyWith(
                      fontSize: AppTextStyles.size14,
                      fontWeight: AppTextStyles.weightMedium,
                      color: AppColors.authTitle,
                      letterSpacing: 1,
                    ),
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) {
                      if (controller.canSubmit.value) {
                        controller.sendOtp();
                      }
                    },
                    decoration: InputDecoration(
                      counterText: '',
                      hintText: 'Enter mobile number',
                      hintStyle: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.authTextMuted,
                      ),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      isDense: true,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
              ],
            ),
          ),

          const SizedBox(height: 16),

          // Submit Button
          Obx(
            () => SizedBox(
              width: double.infinity,
              height: AppDimensions.buttonHeight,
              child: ElevatedButton(
                onPressed:
                    controller.canSubmit.value && !controller.loading.value
                        ? controller.sendOtp
                        : null,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.authBlue,
                  foregroundColor: AppColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(
                      AppDimensions.buttonRadius,
                    ),
                  ),
                ),
                child: controller.loading.value
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.surface,
                        ),
                      )
                    : Text(
                        'Submit',
                        style: AppTextStyles.button.copyWith(
                          color: AppColors.surface,
                        ),
                      ),
              ),
            ),
          ),

          const SizedBox(height: 16),

          // Terms and Privacy
          Center(
            child: Text.rich(
              TextSpan(
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.authTextMuted,
                  height: 1.4,
                ),
                children: [
                  const TextSpan(
                    text: 'By logging in, you agree to our ',
                  ),
                  TextSpan(
                    text: 'Terms & Conditions',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.primary,
                      fontWeight: AppTextStyles.weightSemiBold,
                    ),
                  ),
                  const TextSpan(text: '\nand '),
                  TextSpan(
                    text: 'Privacy Policy',
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.primary,
                      fontWeight: AppTextStyles.weightSemiBold,
                    ),
                  ),
                ],
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }
}
