import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/theme/app_colors.dart';
import '../controllers/employee_profile_controller.dart';
import '../widgets/employee_profile_field.dart';
import '../widgets/employee_profile_section.dart';

const _sensitiveMessage =
    'Sensitive details are not available for this account.';

TextStyle _inter(double size, FontWeight weight, Color color) =>
    GoogleFonts.inter(fontSize: size, fontWeight: weight, color: color);

TextStyle get _bodyStyle => _inter(14, FontWeight.w500, AppColors.textPrimary);

TextStyle get _hintStyle =>
    _inter(12, FontWeight.w400, AppColors.textSecondary);

class EmployeeProfileTabs extends GetView<EmployeeProfileController> {
  const EmployeeProfileTabs({super.key});

  static const _sections = [
    _ProfileSectionSpec(
      title: 'Basic Details',
      fields: [
        _ProfileFieldSpec('Employee Code', 'employee_code', isRequired: true),
        _ProfileFieldSpec('Gender', 'gender', isRequired: true),
        _ProfileFieldSpec('Full Name', 'name', isRequired: true),
        _ProfileFieldSpec('Display Name', 'display_name'),
        _ProfileFieldSpec('Mobile Number', 'phone_number',
            icon: Icons.call_outlined),
        _ProfileFieldSpec('Email', 'email', icon: Icons.mail_outline),
        _ProfileFieldSpec('Date of Birth', 'date_of_birth'),
        _ProfileFieldSpec('Address', 'address'),
      ],
    ),
    _ProfileSectionSpec(
      title: 'Contact Details',
      fields: [
        _ProfileFieldSpec('Emergency Contact Name', 'emergency_contact_name'),
        _ProfileFieldSpec(
            'Emergency Contact Number', 'emergency_contact_number',
            icon: Icons.call_outlined),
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
          Builder(builder: _pillTabs),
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

  Widget _pillTabs(BuildContext context) {
    final tabController = DefaultTabController.of(context);
    return AnimatedBuilder(
      animation: tabController,
      builder: (context, _) => TabBar(
        isScrollable: true,
        tabAlignment: TabAlignment.start,
        padding: EdgeInsets.zero,
        labelPadding: const EdgeInsets.only(right: 8),
        indicator: const BoxDecoration(),
        dividerColor: AppColors.transparent,
        overlayColor: WidgetStateProperty.all(AppColors.transparent),
        tabs: [
          for (var i = 0; i < _sections.length; i++)
            _pill(_sections[i].title, tabController.index == i),
        ],
      ),
    );
  }

  Widget _pill(String title, bool selected) {
    return Tab(
      height: 44,
      child: Container(
        height: 40,
        padding: const EdgeInsets.symmetric(horizontal: 18),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : AppColors.surface,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.surfaceBorder,
          ),
        ),
        child: Text(
          title,
          style: _inter(
            13,
            FontWeight.w600,
            selected ? AppColors.surface : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }

  Widget _sectionPage(_ProfileSectionSpec section, BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: 4, bottom: 24),
      child: Obx(() {
        final canViewSensitive = controller.canViewSensitive;
        final visibleFields = section.fields
            .where((field) => !field.isSensitive || canViewSensitive)
            .toList();
        final hasHidden = visibleFields.length < section.fields.length;

        if (!controller.isEditing.value) {
          return _detailsCard(visibleFields, hasHidden);
        }

        if (visibleFields.isEmpty) {
          return EmployeeProfileSection(
            title: section.title,
            child: Text(_sensitiveMessage, style: _hintStyle),
          );
        }
        return EmployeeProfileSection(
          title: section.title,
          child: Column(
            children: [
              for (final field in visibleFields) _editField(field, context),
              if (hasHidden)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(_sensitiveMessage, style: _hintStyle),
                ),
            ],
          ),
        );
      }),
    );
  }

  // View mode card
  Widget _detailsCard(List<_ProfileFieldSpec> fields, bool hasHidden) {
    if (controller.profile.value == null) return const SizedBox.shrink();

    final rows = <Widget>[];
    for (var i = 0; i < fields.length; i++) {
      final field = fields[i];
      if (field.key == 'employee_code' &&
          i + 1 < fields.length &&
          fields[i + 1].key == 'gender') {
        rows.add(
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(child: _detail(field)),
              const SizedBox(width: 12),
              Expanded(child: _detail(fields[i + 1])),
            ],
          ),
        );
        i++;
      } else {
        rows.add(_detail(field));
      }
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0)
              const Divider(height: 1, color: AppColors.surfaceBorder),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: rows[i],
            ),
          ],
          if (hasHidden)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Text(_sensitiveMessage, style: _hintStyle),
            ),
        ],
      ),
    );
  }

  Widget _detail(_ProfileFieldSpec field) {
    final value = controller.displayValue(field.key) ?? '';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text.rich(
          TextSpan(
            text: field.label.toUpperCase(),
            style: _inter(11, FontWeight.w500, AppColors.textSecondary)
                .copyWith(letterSpacing: 0.8),
            children: [
              if (field.isRequired)
                const TextSpan(
                  text: ' *',
                  style: TextStyle(color: AppColors.error),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            if (field.icon != null) ...[
              Icon(field.icon, size: 18, color: AppColors.textSecondary),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Text(
                value.trim().isEmpty ? '-' : value,
                style: _inter(15, FontWeight.w600, AppColors.textPrimary),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // Edit mode field
  Widget _editField(_ProfileFieldSpec field, BuildContext context) {
    return Obx(() {
      final profile = controller.profile.value;
      if (profile == null) return const SizedBox.shrink();
      if (field.isSensitive && !controller.canViewSensitive) {
        return const SizedBox.shrink();
      }

      final canEdit = !field.isSensitive ||
          (controller.canViewSensitive && controller.canChangeSensitive);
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
        return _genderEditor();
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
                  style: _hintStyle,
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
      style: _bodyStyle,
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
      style: _bodyStyle,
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
      style: _bodyStyle,
      decoration: _inputDecoration('Select ${_label(field)}'),
    );
  }

  Widget _genderEditor() {
    const choices = [
      ('MALE', 'Male'),
      ('FEMALE', 'Female'),
      ('OTHER', 'Other'),
    ];
    final rawValue = controller.editValues['gender'];
    final currentValue = rawValue is String ? rawValue : null;
    final selectedValue = choices.any((choice) => choice.$1 == currentValue)
        ? currentValue
        : null;

    return InputDecorator(
      decoration: _inputDecoration('Select gender').copyWith(
        errorText: controller.fieldErrors['gender'],
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          key: const ValueKey('gender-dropdown'),
          value: selectedValue,
          isExpanded: true,
          items: [
            for (final choice in choices)
              DropdownMenuItem(value: choice.$1, child: Text(choice.$2)),
          ],
          onChanged: controller.isSaving.value
              ? null
              : (value) {
                  if (value != null) controller.setValue('gender', value);
                },
          style: _bodyStyle,
        ),
      ),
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
      style: _bodyStyle,
      decoration: _inputDecoration('Select ${_label(field)}'),
    );
  }

  Widget _booleanEditor(String field) {
    return SwitchListTile(
      contentPadding: EdgeInsets.zero,
      title: Text('Allow door lock access', style: _bodyStyle),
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
    OutlineInputBorder border(Color color) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: color),
        );

    return InputDecoration(
      labelText: label,
      labelStyle: _inter(14, FontWeight.w400, AppColors.textSecondary),
      helperText: helperText,
      helperStyle: _hintStyle,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: AppColors.surfaceMuted,
      border: border(AppColors.border),
      enabledBorder: border(AppColors.border),
      focusedBorder: border(AppColors.secondary),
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
    this.isRequired = false,
    this.icon,
  });

  final String label;
  final String key;
  final bool isSensitive;
  final bool isRequired;
  final IconData? icon;
}