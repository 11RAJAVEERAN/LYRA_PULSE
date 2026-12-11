
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';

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
            width: 70,
            height: 6,
            decoration: BoxDecoration(
              color: AuthColors.blue,
              borderRadius: BorderRadius.circular(10),
            ),
          ),

          const SizedBox(height: 26),

          // Heading
          Text(
            'Sign In',
            style: GoogleFonts.inter(
              fontSize: 34,
              fontWeight: FontWeight.w800,
              color: AuthColors.title,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            'Login to continue',
            style: GoogleFonts.inter(
              fontSize: 18,
              color: AuthColors.grey,
            ),
          ),

          const SizedBox(height: 34),

          // Mobile Number Label
          Text(
            'Mobile Number',
            style: GoogleFonts.inter(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              color: AuthColors.title,
            ),
          ),

          const SizedBox(height: 14),

          // Mobile Number Field
          Container(
            height: 66,
            decoration: BoxDecoration(
              color: AuthColors.fieldBg,
              borderRadius: BorderRadius.circular(17),
              border: Border.all(
                color: AuthColors.fieldBorder,
              ),
            ),
            child: Row(
              children: [
                const SizedBox(width: 16),

                const _IndiaFlag(),

                const SizedBox(width: 12),

                Text(
                  '+91',
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.w600,
                    color: AuthColors.title,
                  ),
                ),

                const Icon(
                  Icons.keyboard_arrow_down,
                  color: AuthColors.grey,
                  size: 21,
                ),

                Container(
                  width: 1,
                  height: 32,
                  margin: const EdgeInsets.symmetric(
                    horizontal: 14,
                  ),
                  color: AuthColors.fieldBorder,
                ),

                Expanded(
                  child: TextField(
                    controller: controller.idCtrl,
                    keyboardType: TextInputType.number,
                    maxLength: 10,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                    ],
                    style: GoogleFonts.inter(
                      fontSize: 18,
                      fontWeight: FontWeight.w600,
                      color: AuthColors.title,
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
                      hintStyle: GoogleFonts.inter(
                        fontSize: 14,
                        color: AuthColors.grey,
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

          const SizedBox(height: 30),

          // Submit Button
          Obx(
            () => AuthSubmitButton(
              label: 'Submit',
              enabled: controller.canSubmit.value,
              loading: controller.loading.value,
              onPressed: controller.sendOtp,
            ),
          ),

          const SizedBox(height: 24),

          // Terms and Privacy
          Center(
            child: Text.rich(
              TextSpan(
                style: GoogleFonts.inter(
                  color: AuthColors.grey,
                  fontSize: 14,
                  height: 1.6,
                ),
                children: [
                  const TextSpan(
                    text: 'By logging in, you agree to our ',
                  ),
                  TextSpan(
                    text: 'Terms & Conditions',
                    style: GoogleFonts.inter(
                      color: AuthColors.blue,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const TextSpan(text: '\nand '),
                  TextSpan(
                    text: 'Privacy Policy',
                    style: GoogleFonts.inter(
                      color: AuthColors.blue,
                      fontWeight: FontWeight.w700,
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

class _IndiaFlag extends StatelessWidget {
  const _IndiaFlag();

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(4),
      child: SizedBox(
        width: 34,
        height: 24,
        child: Column(
          children: [
            Expanded(
              child: Container(
                color: const Color(0xFFFF9933),
              ),
            ),
            Expanded(
              child: Container(
                color: Colors.white,
                alignment: Alignment.center,
                child: Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: const Color(0xFF1A3D8F),
                      width: 1,
                    ),
                  ),
                ),
              ),
            ),
            Expanded(
              child: Container(
                color: const Color(0xFF138808),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
