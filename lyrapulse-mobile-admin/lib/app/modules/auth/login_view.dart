import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'auth_controller.dart';

class LoginView extends GetView<AuthController> {
  const LoginView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.admin_panel_settings, size: 56),
              const SizedBox(height: 16),
              Text('Admin Login', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 8),
              const Text('Mobile number-ku OTP anuppuvom'),
              const SizedBox(height: 28),
              TextField(
                controller: controller.phoneCtrl,
                keyboardType: TextInputType.phone,
                maxLength: 10,
                decoration: const InputDecoration(
                    labelText: 'Mobile number', prefixIcon: Icon(Icons.phone)),
              ),
              const SizedBox(height: 12),
              Obx(() => SizedBox(
                    width: double.infinity,
                    height: 50,
                    child: FilledButton(
                      onPressed: controller.loading.value ? null : controller.sendOtp,
                      child: controller.loading.value
                          ? const SizedBox(
                              height: 20, width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2))
                          : const Text('Send OTP'),
                    ),
                  )),
            ],
          ),
        ),
      ),
    );
  }
}
