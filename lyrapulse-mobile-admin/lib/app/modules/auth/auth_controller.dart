import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/utils/helpers.dart';
import '../../data/repositories/admin_repository.dart';
import '../../routes/app_routes.dart';

class AuthController extends GetxController {
  final _repo = Get.find<AdminRepository>();
  final phoneCtrl = TextEditingController();
  final otpCtrl = TextEditingController();
  final loading = false.obs;

  Future<void> sendOtp() async {
    final phone = phoneCtrl.text.trim();
    if (phone.length < 10) return showError('Valid phone number podunga');
    loading.value = true;
    try {
      await _repo.sendOtp(phone);
      Get.toNamed(Routes.otp);
    } catch (e) {
      showError(e);
    } finally {
      loading.value = false;
    }
  }

  Future<void> verifyOtp() async {
    if (otpCtrl.text.trim().length < 4) return showError('OTP podunga');
    loading.value = true;
    try {
      await _repo.verifyOtp(phoneCtrl.text.trim(), otpCtrl.text.trim());
      Get.offAllNamed(Routes.dashboard);
    } catch (e) {
      showError(e);
    } finally {
      loading.value = false;
    }
  }
}
