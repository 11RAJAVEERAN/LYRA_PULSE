import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/utils/helpers.dart';
import '../../data/repositories/admin_repository.dart';
import '../../routes/app_routes.dart';

class AuthController extends GetxController {
  final _repo = Get.find<AdminRepository>();
  final idCtrl = TextEditingController(); // 10 digit mobile number
  final otpCtrl = TextEditingController();
  final loading = false.obs;
  final canSubmit = false.obs; // number complete aana mattum button enable
  final canVerify = false.obs;
  final devOtp = ''.obs;
  final secondsLeft = 0.obs;
  Timer? _timer;

  @override
  void onInit() {
    super.onInit();
    idCtrl.addListener(() => canSubmit.value = idCtrl.text.trim().length == 10);
    otpCtrl.addListener(() => canVerify.value = otpCtrl.text.trim().length >= 4);
  }

  Future<void> sendOtp({bool resend = false}) async {
    final id = idCtrl.text.trim();
    if (id.length != 10) return showError('10 digit mobile number podunga');
    loading.value = true;
    try {
      // Backend-ku 'identifier' = 10 digit number (munnadi work aana maari)
      final res = await _repo.sendOtp(id);
      devOtp.value =
          '${pick(res, ['otp', 'debug_otp', 'mock_otp', 'dev_otp'], '')}';
      _startTimer();
      if (resend) {
        showSuccess('OTP thirumba anuppirukkom');
      } else {
        Get.toNamed(Routes.otp);
      }
    } catch (e) {
      showError(e);
    } finally {
      loading.value = false;
    }
  }

  Future<void> verifyOtp() async {
    final otp = otpCtrl.text.trim();
    if (otp.length < 4) return showError('Valid OTP podunga');
    loading.value = true;
    try {
      await _repo.verifyOtp(idCtrl.text.trim(), otp);
      Get.offAllNamed(Routes.main);
    } catch (e) {
      showError(e);
    } finally {
      loading.value = false;
    }
  }

  void fillDevOtp() => otpCtrl.text = devOtp.value;

  void _startTimer() {
    _timer?.cancel();
    secondsLeft.value = 30;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (secondsLeft.value <= 1) {
        secondsLeft.value = 0;
        t.cancel();
      } else {
        secondsLeft.value--;
      }
    });
  }

  @override
  void onClose() {
    _timer?.cancel();
    idCtrl.dispose();
    otpCtrl.dispose();
    super.onClose();
  }
}
