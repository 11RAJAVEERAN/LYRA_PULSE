import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../controllers/add_employee_controller.dart';

class AddEmployeeView extends GetView<AddEmployeeController> {
  const AddEmployeeView({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.employeeBackground,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        elevation: 0,
        leading: IconButton(
          onPressed: Get.back,
          icon: const Icon(Icons.arrow_back, color: AppColors.employeeInk),
        ),
        title: const Text(
          'Add Employee',
          style: TextStyle(
            color: AppColors.employeeInk,
            fontSize: AppTextStyles.size21,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: Form(
        key: controller.formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text(
              'Employee Information',
              style: TextStyle(
                fontSize: AppTextStyles.size19,
                fontWeight: FontWeight.w800,
                color: AppColors.employeeInk,
              ),
            ),
            const SizedBox(height: 20),
            _buildLabel('Employee Name'),
            _buildField(
              controller: controller.nameController,
              hint: 'Enter employee name',
              validator: controller.validateRequired,
            ),
            const SizedBox(height: 18),
            _buildLabel('Email Address'),
            _buildField(
              controller: controller.emailController,
              hint: 'Enter email address',
              keyboardType: TextInputType.emailAddress,
              validator: controller.validateEmail,
            ),
            const SizedBox(height: 18),
            _buildLabel('Phone Number'),
            _buildField(
              controller: controller.phoneController,
              hint: 'Enter phone number',
              keyboardType: TextInputType.phone,
              validator: controller.validateRequired,
            ),
            const SizedBox(height: 32),
            SizedBox(
              height: 54,
              child: ElevatedButton(
                onPressed: controller.submitForm,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.employeePrimary,
                  foregroundColor: AppColors.surface,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
                child: const Text(
                  'Save Employee',
                  style: TextStyle(
                    fontSize: AppTextStyles.size16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLabel(String label) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: AppTextStyles.size14,
          fontWeight: FontWeight.w700,
          color: AppColors.employeeInk,
        ),
      ),
    );
  }

  Widget _buildField({
    required TextEditingController controller,
    required String hint,
    required String? Function(String?) validator,
    TextInputType keyboardType = TextInputType.text,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      validator: validator,
      decoration: InputDecoration(
        hintText: hint,
        filled: true,
        fillColor: AppColors.surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 17,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: BorderSide.none,
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: AppColors.error),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(15),
          borderSide: const BorderSide(color: AppColors.employeePrimary),
        ),
      ),
    );
  }
}
