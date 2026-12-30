import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_dimensions.dart';
import '../../core/theme/app_text_styles.dart';
import 'auth_controller.dart';
import 'auth_scaffold.dart';

class OtpView extends GetView<AuthController> {
  const OtpView({super.key});

  String get maskedMobileNumber {
    final mobile = controller.idCtrl.text.trim();

    if (mobile.length <= 4) {
      return mobile;
    }

    return '${mobile.substring(0, 2)}${'*' * (mobile.length - 4)}${mobile.substring(mobile.length - 2)}';
  }

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      showBackgroundImage: false,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),

            // OTP Icon
            // Center(
            //   child: Container(
            //     height: 68,
            //     width: 68,
            //     decoration: BoxDecoration(
            //       color: AppColors.authInfoBackground,
            //       borderRadius: BorderRadius.circular(20),
            //     ),
            // child: const Icon(
            //   Icons.mark_email_read_outlined,
            //   size: 34,
            //   color: AppColors.authBlue,
            // ),
            //   ),
            // ),

            const SizedBox(height: 16),

            // Title
            Center(
              child: Text(
                'Verify OTP',
                style: AppTextStyles.headline.copyWith(
                  fontSize: AppTextStyles.size18,
                  fontWeight: AppTextStyles.weightSemiBold,
                  color: AppColors.black,
                ),
              ),
            ),

            const SizedBox(height: 8),

            // Description
            Center(
              child: Text(
                'We have sent a verification code to',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.authTextMuted,
                ),
              ),
            ),

            const SizedBox(height: 8),

            // Masked Mobile Number
            Center(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.phone_android_rounded,
                    size: 18,
                    color: AppColors.authBlue,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    '+91 $maskedMobileNumber',
                    style: AppTextStyles.body.copyWith(
                      fontSize: AppTextStyles.size14,
                      fontWeight: AppTextStyles.weightSemiBold,
                      color: AppColors.authTitle,
                      letterSpacing: 1,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),

            // Debug OTP
            Obx(
              () => (kDebugMode && controller.devOtp.value.isNotEmpty)
                  ? Container(
                      width: double.infinity,
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: AppColors.authInfoBackground,
                        borderRadius: BorderRadius.circular(
                          AppDimensions.inputRadius,
                        ),
                      ),
                      child: Row(
                        children: [
                          const Icon(
                            Icons.bug_report_outlined,
                            color: AppColors.authBlue,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Dev OTP: ${controller.devOtp.value}',
                              style: AppTextStyles.bodySmall.copyWith(
                                fontWeight: AppTextStyles.weightSemiBold,
                                color: AppColors.authTitle,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: controller.fillDevOtp,
                            child: const Text('Fill'),
                          ),
                        ],
                      ),
                    )
                  : const SizedBox(),
            ),

            // OTP Label
            Text(
              'Enter Verification Code',
              style: AppTextStyles.label.copyWith(
                fontSize: AppTextStyles.size12,
                fontWeight: AppTextStyles.weightSemiBold,
                color: AppColors.authTitle,
              ),
            ),

            const SizedBox(height: 8),

            // OTP Input
            Container(
              height: 52,
              decoration: BoxDecoration(
                color: AppColors.authFieldBackground,
                borderRadius: BorderRadius.circular(AppDimensions.inputRadius),
                border: Border.all(
                  color: AppColors.authFieldBorder,
                ),
              ),
              child: TextField(
                controller: controller.otpCtrl,
                keyboardType: TextInputType.number,
                textAlign: TextAlign.center,
                maxLength: 6,
                autofocus: true,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                ],
                style: AppTextStyles.title.copyWith(
                  fontSize: AppTextStyles.size18,
                  fontWeight: AppTextStyles.weightSemiBold,
                  letterSpacing: 6,
                  color: AppColors.authTitle,
                ),
                decoration: const InputDecoration(
                  counterText: '',
                  hintText: '------',
                  contentPadding: EdgeInsets.symmetric(vertical: 12),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                ),
                onSubmitted: (_) {
                  if (controller.canVerify.value) {
                    controller.verifyOtp();
                  }
                },
              ),
            ),

            const SizedBox(height: 16),

            // Verify Button
            Obx(
              () => SizedBox(
                width: double.infinity,
                height: AppDimensions.buttonHeight,
                child: ElevatedButton(
                  onPressed:
                      controller.canVerify.value && !controller.loading.value
                          ? controller.verifyOtp
                          : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.authBlue,
                    disabledBackgroundColor: AppColors.authTextMuted,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        AppDimensions.buttonRadius,
                      ),
                    ),
                  ),
                  child: controller.loading.value
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.surface,
                          ),
                        )
                      : Text(
                          'Verify & Continue',
                          style: AppTextStyles.button.copyWith(
                            color: AppColors.surface,
                          ),
                        ),
                ),
              ),
            ),

            const SizedBox(height: 12),

            // Resend OTP
            Center(
              child: Obx(
                () => controller.secondsLeft.value > 0
                    ? RichText(
                        text: TextSpan(
                          style: AppTextStyles.bodySmall.copyWith(
                            color: AppColors.authTextMuted,
                          ),
                          children: [
                            const TextSpan(
                              text: 'Resend code in ',
                            ),
                            TextSpan(
                              text: '${controller.secondsLeft.value}s',
                              style: AppTextStyles.bodySmall.copyWith(
                                fontWeight: AppTextStyles.weightSemiBold,
                                color: AppColors.authBlue,
                              ),
                            ),
                          ],
                        ),
                      )
                    : TextButton(
                        onPressed: () {
                          controller.sendOtp(resend: true);
                        },
                        child: Text(
                          'Resend OTP',
                          style: AppTextStyles.label.copyWith(
                            fontSize: AppTextStyles.size12,
                            fontWeight: AppTextStyles.weightSemiBold,
                            color: AppColors.authBlue,
                          ),
                        ),
                      ),
              ),
            ),

            const SizedBox(height: 6),

            // Footer
            Center(
              child: Text(
                'Please do not share your OTP with anyone.',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodySmall.copyWith(
                  fontSize: AppTextStyles.size10,
                  color: AppColors.authTextMuted,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
