import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

import 'auth_controller.dart';
import 'auth_scaffold.dart';

class OtpView extends GetView<AuthController> {
  const OtpView({super.key});

  @override
  Widget build(BuildContext context) {
    return AuthScaffold(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Verify OTP',
              style: GoogleFonts.inter(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  color: AuthColors.title)),
          const SizedBox(height: 8),
          Text('Enter the code sent to +91 ${controller.idCtrl.text}',
              style: GoogleFonts.inter(fontSize: 17, color: AuthColors.grey)),
          const SizedBox(height: 24),

          // Debug build-la mattum: backend OTP anuppina kaattum
          Obx(() => (kDebugMode && controller.devOtp.value.isNotEmpty)
              ? Container(
                  margin: const EdgeInsets.only(bottom: 16),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE7F1FE),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.bug_report_outlined,
                          color: AuthColors.blue),
                      const SizedBox(width: 10),
                      Expanded(
                          child: Text('Dev OTP: ${controller.devOtp.value}',
                              style:
                                  GoogleFonts.inter(fontWeight: FontWeight.w700))),
                      TextButton(
                          onPressed: controller.fillDevOtp,
                          child: const Text('Fill')),
                    ],
                  ),
                )
              : const SizedBox()),

          Container(
            height: 66,
            decoration: BoxDecoration(
              color: AuthColors.fieldBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AuthColors.fieldBorder),
            ),
            child: TextField(
              controller: controller.otpCtrl,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 6,
              autofocus: true,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              style: GoogleFonts.inter(
                  fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: 12),
              decoration: const InputDecoration(
                counterText: '',
                hintText: '------',
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
              ),
              onSubmitted: (_) {
                if (controller.canVerify.value) controller.verifyOtp();
              },
            ),
          ),
          const SizedBox(height: 24),
          Obx(() => AuthSubmitButton(
                label: 'Verify',
                enabled: controller.canVerify.value,
                loading: controller.loading.value,
                onPressed: controller.verifyOtp,
              )),
          const SizedBox(height: 16),
          Center(
            child: Obx(() => controller.secondsLeft.value > 0
                ? Text('Resend OTP in ${controller.secondsLeft.value}s',
                    style: GoogleFonts.inter(color: AuthColors.grey))
                : TextButton(
                    onPressed: () => controller.sendOtp(resend: true),
                    child: Text('Resend OTP',
                        style: GoogleFonts.inter(
                            color: AuthColors.blue,
                            fontWeight: FontWeight.w700)))),
          ),
        ],
      ),
    );
  }
}
