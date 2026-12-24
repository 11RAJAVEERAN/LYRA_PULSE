import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../controllers/employee_profile_controller.dart';
import '../widgets/employee_profile_field.dart';
import '../widgets/employee_profile_section.dart';

class EmployeeProfileTabs extends GetView<EmployeeProfileController> {
  const EmployeeProfileTabs({super.key});

  static const _sections = [
    _ProfileSectionSpec(
      title: 'Basic Details',
      fields: [
        _ProfileFieldSpec('Employee Code', 'employee_code'),
        _ProfileFieldSpec('Gender', 'gender'),
        _ProfileFieldSpec('Full Name', 'name'),
        _ProfileFieldSpec('Display Name', 'display_name'),
        _ProfileFieldSpec('Mobile Number', 'phone_number'),
        _ProfileFieldSpec('Email', 'email'),
        _ProfileFieldSpec('Date of Birth', 'date_of_birth'),
        _ProfileFieldSpec('Address', 'address'),
      ],
    ),
    _ProfileSectionSpec(
      title: 'Contact Details',
      fields: [
        _ProfileFieldSpec('Emergency Contact Name', 'emergency_contact_name'),
        _ProfileFieldSpec(
            'Emergency Contact Number', 'emergency_contact_number'),
        _ProfileFieldSpec('Relationship', 'emergency_contact_relation'),
      ],
    ),
    _ProfileSectionSpec(
      title: 'Professional Details',
      fields: [
        _ProfileFieldSpec('Department', 'department'),
        _ProfileFieldSpec('Designation', 'designation'),
        _ProfileFieldSpec('Master Branch', 'branch'),
        _ProfileFieldSpec('Employment Type', 'employee_type'),
        _ProfileFieldSpec('Door Lock Permission', 'door_lock_permission'),
      ],
    ),
    _ProfileSectionSpec(
      title: 'Salary Details',
      fields: [
        _ProfileFieldSpec('Date of Joining', 'joining_date'),
        _ProfileFieldSpec('Salary Type', 'salary_type', isSensitive: true),
        _ProfileFieldSpec('Monthly Salary', 'monthly_salary',
            isSensitive: true),
        _ProfileFieldSpec('Payroll Group', 'payroll_group', isSensitive: true),
      ],
    ),
    _ProfileSectionSpec(
      title: 'Bank Details',
      fields: [
        _ProfileFieldSpec('Bank Name', 'bank_name', isSensitive: true),
        _ProfileFieldSpec('Branch Name', 'bank_branch_name', isSensitive: true),
        _ProfileFieldSpec(
          'Account Number',
          'bank_account_number',
          isSensitive: true,
        ),
        _ProfileFieldSpec('IFSC Code', 'bank_ifsc_code', isSensitive: true),
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: _sections.length,
      child: Column(
        children: [
          Container(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.surfaceBorder),
            ),
            child: TabBar(
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              labelColor: AppColors.secondary,
              unselectedLabelColor: AppColors.textSecondary,
              indicatorColor: AppColors.secondary,
              dividerColor: AppColors.transparent,
              labelStyle: AppTextStyles.label,
              tabs: [
                for (final section in _sections) Tab(text: section.title),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Expanded(
            child: TabBarView(
              children: [
                for (final section in _sections) _sectionPage(section, context),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sectionPage(_ProfileSectionSpec section, BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: 8, bottom: 24),
      child: Obx(() {
        final canViewSensitive = controller.canViewSensitive;
        final visibleFields = section.fields
            .where(
              (field) => !field.isSensitive || canViewSensitive,
            )
            .toList();
        if (visibleFields.isEmpty) {
          return EmployeeProfileSection(
            title: section.title,
            child: Text(
              'Sensitive details are not available for this account.',
              style: AppTextStyles.bodySmall,
            ),
          );
        }
        return EmployeeProfileSection(
          title: section.title,
          child: Column(
            children: [
              for (final field in visibleFields) _profileField(field, context),
              if (visibleFields.length < section.fields.length)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    'Sensitive details are not available for this account.',
                    style: AppTextStyles.bodySmall,
                  ),
                ),
            ],
          ),
        );
      }),
    );
  }

  Widget _profileField(_ProfileFieldSpec field, BuildContext context) {
    return Obx(() {
      final profile = controller.profile.value;
      if (profile == null) return const SizedBox.shrink();
      if (field.isSensitive && !controller.canViewSensitive) {
        return const SizedBox.shrink();
      }

      final editing = controller.isEditing.value;
      final canEdit = editing &&
          (!field.isSensitive ||
              (controller.canViewSensitive && controller.canChangeSensitive));
      final value = controller.displayValue(field.key);
      return EmployeeProfileField(
        label: field.label,
        value: value,
        editor: canEdit ? _editor(context, field, value) : null,
      );
    });
  }

  Widget _editor(
    BuildContext context,
    _ProfileFieldSpec field,
    String? currentValue,
  ) {
    switch (field.key) {
      case 'name':
        return Column(
          children: [
            _textEditor('first_name', 'First Name'),
            const SizedBox(height: 10),
            _textEditor('last_name', 'Last Name'),
          ],
        );
      case 'gender':
        return _choiceEditor(
          field.key,
          const [
            ('MALE', 'Male'),
            ('FEMALE', 'Female'),
            ('OTHER', 'Other'),
          ],
        );
      case 'salary_type':
        return _choiceEditor(
          field.key,
          const [
            ('MONTHLY', 'Monthly'),
            ('HOURLY', 'Hourly'),
            ('COMPLIANCE', 'Compliance'),
          ],
        );
      case 'branch':
      case 'department':
      case 'designation':
      case 'employee_type':
      case 'payroll_group':
        return _optionEditor(field.key);
      case 'door_lock_permission':
        return _booleanEditor(field.key);
      case 'date_of_birth':
      case 'joining_date':
        return _dateEditor(context, field.key);
      case 'bank_account_number':
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (currentValue != null && currentValue.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'Current masked account: $currentValue',
                  style: AppTextStyles.bodySmall,
                ),
              ),
            _textEditor(
              field.key,
              'Replace account number',
              helperText: 'Leave blank to keep the stored account number.',
            ),
          ],
        );
      default:
        return _textEditor(
          field.key,
          field.label,
          keyboardType: switch (field.key) {
            'phone_number' || 'emergency_contact_number' => TextInputType.phone,
            'email' => TextInputType.emailAddress,
            'monthly_salary' => const TextInputType.numberWithOptions(
                decimal: true,
              ),
            _ => TextInputType.text,
          },
          maxLines: field.key == 'address' ? 3 : 1,
        );
    }
  }

  Widget _textEditor(
    String field,
    String label, {
    String? helperText,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
  }) {
    final controllerText = controller.textControllers[field]!;
    return TextFormField(
      key: ValueKey(field),
      controller: controllerText,
      enabled: !controller.isSaving.value,
      keyboardType: keyboardType,
      maxLines: maxLines,
      textCapitalization: field == 'bank_ifsc_code'
          ? TextCapitalization.characters
          : TextCapitalization.none,
      onChanged: (value) => controller.onTextChanged(field, value),
      validator: (_) => controller.validateField(field),
      style: AppTextStyles.body,
      decoration: _inputDecoration(label, helperText: helperText),
    );
  }

  Widget _dateEditor(BuildContext context, String field) {
    return TextFormField(
      key: ValueKey('$field-${controller.editValues[field]}'),
      controller: controller.textControllers[field],
      readOnly: true,
      enabled: !controller.isSaving.value,
      onTap: () => controller.selectDate(context, field),
      validator: (_) => controller.validateField(field),
      style: AppTextStyles.body,
      decoration: _inputDecoration(
        field == 'date_of_birth' ? 'Date of Birth' : 'Date of Joining',
        suffixIcon: const Icon(Icons.calendar_month_outlined),
      ),
    );
  }

  Widget _choiceEditor(
    String field,
    List<(String, String)> choices,
  ) {
    final currentValue = '${controller.editValues[field] ?? ''}';
    return DropdownButtonFormField<String>(
      key: ValueKey('$field-$currentValue'),
      initialValue: choices.any((choice) => choice.$1 == currentValue)
          ? currentValue
          : null,
      isExpanded: true,
      items: [
        for (final choice in choices)
          DropdownMenuItem(value: choice.$1, child: Text(choice.$2)),
      ],
      onChanged: controller.isSaving.value
          ? null
          : (value) => controller.setValue(field, value ?? ''),
      validator: (_) => controller.validateField(field),
      style: AppTextStyles.body,
      decoration: _inputDecoration('Select ${_label(field)}'),
    );
  }

  Widget _optionEditor(String field) {
    final currentValue = '${controller.editValues[field] ?? ''}';
    final options = controller.optionsFor(field);
    return DropdownButtonFormField<String>(
      key: ValueKey('$field-$currentValue'),
      initialValue: options.any((option) => '${option['id']}' == currentValue)
          ? currentValue
          : null,
      isExpanded: true,
      items: [
        for (final option in options)
          DropdownMenuItem(
            value: '${option['id']}',
            child: Text(
              '${option['name']}'
              '${option['is_active'] == false ? ' (inactive)' : ''}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
      ],
      onChanged: controller.isSaving.value
          ? null
          : (value) => controller.setValue(field, value ?? ''),
      validator: (_) => controller.validateField(field),
      style: AppTextStyles.body,
      decoration: _inputDecoration('Select ${_label(field)}'),
    );
  }

  Widget _booleanEditor(String field) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text(
        'Allow door lock access',
        style: AppTextStyles.body,
      ),
      value: controller.editValues[field] == true,
      onChanged: controller.isSaving.value
          ? null
          : (value) => controller.setValue(field, value),
      activeThumbColor: AppColors.secondary,
    );
  }

  InputDecoration _inputDecoration(
    String label, {
    String? helperText,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      helperText: helperText,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: AppColors.surfaceMuted,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.border),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.secondary),
      ),
    );
  }

  String _label(String field) => switch (field) {
        'employee_type' => 'employment type',
        'payroll_group' => 'payroll group',
        _ => field.replaceAll('_', ' '),
      };
}

class _ProfileSectionSpec {
  const _ProfileSectionSpec({
    required this.title,
    required this.fields,
  });

  final String title;
  final List<_ProfileFieldSpec> fields;
}

class _ProfileFieldSpec {
  const _ProfileFieldSpec(
    this.label,
    this.key, {
    this.isSensitive = false,
  });

  final String label;
  final String key;
  final bool isSensitive;
}
