import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_dimensions.dart';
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
        title: Text(
          'Add Employee',
          style: AppTextStyles.screenTitle.copyWith(
            color: AppColors.employeeInk,
          ),
        ),
      ),
      body: Obx(() {
        if (controller.isLoading.value) {
          return const Center(child: CircularProgressIndicator());
        }
        if (controller.loadErrorMessage.value.isNotEmpty) {
          return _loadError(context);
        }

        final created = controller.isEmployeeCreated;
        return Form(
          key: controller.formKey,
          child: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(AppDimensions.pagePadding),
                  children: [
                    if (created)
                      _infoBox(
                        'Employee details have been created. Complete any '
                        'pending permissions or document uploads below.',
                      ),
                    if (controller.saveErrorMessage.value.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      _errorBox(controller.saveErrorMessage.value),
                    ],
                    const SizedBox(height: 16),
                    _section(
                      title: 'Basic Details',
                      icon: Icons.badge_outlined,
                      children: [
                        _textField(
                          'employee_code',
                          'Employee Code',
                          required: true,
                          enabled: !created,
                          maxLength: 30,
                        ),
                        _textField(
                          'name',
                          'Employee Name',
                          required: true,
                          enabled: !created,
                          textCapitalization: TextCapitalization.words,
                        ),
                        _textField(
                          'display_name',
                          'Display Name',
                          enabled: !created,
                          textCapitalization: TextCapitalization.words,
                        ),
                        _textField(
                          'phone_number',
                          'Mobile Number',
                          required: true,
                          enabled: !created,
                          keyboardType: TextInputType.phone,
                          prefixText: '+91 ',
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(10),
                          ],
                        ),
                        _textField(
                          'email',
                          'Email',
                          enabled: !created,
                          keyboardType: TextInputType.emailAddress,
                        ),
                        if (controller.companies.isNotEmpty)
                          _dropdown(
                            'organization',
                            'Company',
                            controller.companies,
                            enabled: !created,
                            onChanged: controller.selectCompany,
                            placeholder: 'Select Company',
                          ),
                        _dropdown(
                          'branch',
                          'Master Branch',
                          controller.availableBranches,
                          required: true,
                          enabled: !created &&
                              (controller.companies.isEmpty ||
                                  _selectedValue('organization').isNotEmpty),
                          onChanged: controller.selectBranch,
                          placeholder: 'Select Master Branch',
                          helper: controller.availableBranches.isEmpty
                              ? 'No active branches are available for this company.'
                              : null,
                        ),
                        _dropdown(
                          'department',
                          'Department',
                          controller.availableDepartments,
                          required: true,
                          enabled:
                              !created && _selectedValue('branch').isNotEmpty,
                          onChanged: controller.selectDepartment,
                          placeholder: 'Select Department',
                          helper: _selectedValue('branch').isEmpty
                              ? 'Select a branch first.'
                              : null,
                        ),
                        _dropdown(
                          'designation',
                          'Designation',
                          controller.availableDesignations,
                          required: true,
                          enabled: !created &&
                              _selectedValue('department').isNotEmpty,
                          onChanged: controller.selectDesignation,
                          placeholder: 'Select Designation',
                          helper: _selectedValue('department').isEmpty
                              ? 'Select a department first.'
                              : null,
                        ),
                        _dropdown(
                          'employee_type',
                          'Employee Type',
                          controller.employeeTypes,
                          enabled: !created,
                          placeholder: 'Select Employee Type',
                          helper: controller.employeeTypes.isEmpty
                              ? 'No employee types are configured.'
                              : null,
                        ),
                        _radioGroup<bool>(
                          field: 'door_lock_permission',
                          label: 'Door Lock Permission',
                          choices: const [
                            (true, 'Yes'),
                            (false, 'No'),
                          ],
                          enabled: !created,
                          required: true,
                        ),
                        _textField(
                          'pf_number',
                          'Provident Fund (PF)',
                          enabled: !created,
                        ),
                        _textField(
                          'uan_number',
                          'Universal Account Number (UAN)',
                          enabled: !created,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(12),
                          ],
                        ),
                        _textField(
                          'esic_number',
                          'Employee State Insurance (ESIC)',
                          enabled: !created,
                          keyboardType: TextInputType.number,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(10),
                          ],
                        ),
                        _textField(
                          'address',
                          'Address',
                          enabled: !created,
                          maxLines: 3,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _section(
                      title: 'Salary Details',
                      icon: Icons.payments_outlined,
                      children: [
                        _dateField(
                          context,
                          'joining_date',
                          'Date of Joining',
                          enabled: !created,
                        ),
                        if (!controller.sensitiveVisible)
                          _infoBox(
                            'You do not have permission to view or change '
                            'salary information.',
                          )
                        else ...[
                          _radioGroup<String>(
                            field: 'salary_type',
                            label: 'Salary Type',
                            choices: const [
                              ('MONTHLY', 'Monthly'),
                              ('HOURLY', 'Hourly'),
                              ('COMPLIANCE', 'Compliance'),
                            ],
                            enabled: !created && controller.canChangeSensitive,
                            required: true,
                          ),
                          if (_selectedValue('salary_type') == 'MONTHLY')
                            _textField(
                              'monthly_salary',
                              'Monthly Salary',
                              required: controller.canChangeSensitive,
                              enabled:
                                  !created && controller.canChangeSensitive,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              prefixText: '₹ ',
                            ),
                          _dropdown(
                            'payroll_group',
                            'Payroll Group',
                            controller.payrollGroups,
                            required: controller.requirePayrollGroup,
                            enabled: !created && controller.canChangeSensitive,
                            placeholder: 'Select Payroll Group',
                            helper: controller.payrollGroups.isEmpty
                                ? 'No payroll groups are configured.'
                                : null,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    _section(
                      title: 'Bank Details',
                      icon: Icons.account_balance_outlined,
                      children: [
                        if (!controller.sensitiveVisible)
                          _infoBox(
                            'You do not have permission to view or change '
                            'bank information.',
                          )
                        else ...[
                          _textField(
                            'bank_name',
                            'Bank Name',
                            enabled: !created && controller.canChangeSensitive,
                          ),
                          _textField(
                            'bank_branch_name',
                            'Branch Name',
                            enabled: !created && controller.canChangeSensitive,
                          ),
                          _textField(
                            'bank_account_number',
                            'Account Number',
                            enabled: !created && controller.canChangeSensitive,
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                RegExp(r'[A-Za-z0-9 ]'),
                              ),
                              LengthLimitingTextInputFormatter(34),
                            ],
                          ),
                          _textField(
                            'bank_ifsc_code',
                            'IFSC Code',
                            enabled: !created && controller.canChangeSensitive,
                            textCapitalization: TextCapitalization.characters,
                            maxLength: 11,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    _section(
                      title: 'Legal Documents',
                      icon: Icons.folder_open_outlined,
                      children: [
                        if (!controller.sensitiveVisible)
                          _infoBox(
                            'You do not have permission to view or upload '
                            'legal documents.',
                          )
                        else if (!controller.canChangeSensitive)
                          _infoBox(
                            'You do not have permission to upload legal '
                            'documents.',
                          )
                        else ...[
                          _infoBox(
                            'PNG, JPG, JPEG up to 10 MB. PDF files up to 1 MB.',
                          ),
                          _documentGroup(
                              'Aadhar Card',
                              'AADHAAR',
                              const [
                                ('FRONT', 'Front Side'),
                                ('BACK', 'Back Side'),
                              ],
                              enabled: !created),
                          _documentGroup(
                            'Driving Licence',
                            'DRIVING_LICENCE',
                            const [
                              ('FRONT', 'Front Side'),
                              ('BACK', 'Back Side'),
                            ],
                            enabled: !created,
                          ),
                          _documentGroup(
                              'Pan Card',
                              'PAN',
                              const [
                                ('SINGLE', 'Single'),
                              ],
                              enabled: !created),
                          _documentGroup(
                            'Passport Size Photo',
                            'PHOTO',
                            const [
                              ('SINGLE', 'Single'),
                            ],
                            enabled: !created,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    _section(
                      title: 'Emergency Contact Information',
                      icon: Icons.contact_phone_outlined,
                      children: [
                        _textField(
                          'emergency_contact_number',
                          'Contact Number',
                          enabled: !created,
                          keyboardType: TextInputType.phone,
                          prefixText: '+91 ',
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(10),
                          ],
                        ),
                        _textField(
                          'emergency_contact_name',
                          'Contact Person Name',
                          enabled: !created,
                          textCapitalization: TextCapitalization.words,
                        ),
                        _textField(
                          'emergency_contact_relation',
                          'Relation with the Contact',
                          enabled: !created,
                        ),
                        _textField(
                          'emergency_contact_address',
                          'Address',
                          enabled: !created,
                          maxLines: 3,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _section(
                      title: 'Personal Information',
                      icon: Icons.person_outline,
                      children: [
                        _dateField(
                          context,
                          'date_of_birth',
                          'Date of Birth',
                          enabled: !created,
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _section(
                      title: 'Attendance Permissions',
                      icon: Icons.fingerprint,
                      children: [
                        if (!controller.canEditAttendancePermissions)
                          _infoBox(
                            'Attendance permissions can be changed by Super '
                            'Admin and Admin users.',
                          )
                        else ...[
                          _infoBox(
                            'Photo Attendance controls photo capture only; '
                            'it is not face verification.',
                          ),
                          _switchField(
                            'mobile_gps_attendance_enabled',
                            'Mobile Attendance',
                            enabled: !created,
                          ),
                          _switchField(
                            'location_attendance_enabled',
                            'Location Verification',
                            enabled: !created,
                          ),
                          _switchField(
                            'photo_attendance_enabled',
                            'Photo Attendance',
                            enabled: !created,
                          ),
                          _switchField(
                            'biometric_attendance_enabled',
                            'Fingerprint Attendance',
                            enabled: !created,
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                ),
              ),
              SafeArea(
                top: false,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    border: Border(
                      top: BorderSide(color: AppColors.surfaceBorder),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed:
                              controller.isSaving.value ? null : Get.back,
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size.fromHeight(50),
                            foregroundColor: AppColors.primaryBlue,
                            side: const BorderSide(
                              color: AppColors.primaryBlue,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: Text(
                            'Cancel',
                            style: AppTextStyles.button.copyWith(
                              color: AppColors.primaryBlue,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: controller.isSaving.value
                              ? null
                              : controller.submitForm,
                          style: ElevatedButton.styleFrom(
                            minimumSize: const Size.fromHeight(50),
                            backgroundColor: AppColors.primaryBlue,
                            foregroundColor: AppColors.surface,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          child: controller.isSaving.value
                              ? const SizedBox(
                                  width: 20,
                                  height: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: AppColors.surface,
                                  ),
                                )
                              : Text(
                                  created ? 'Retry Setup' : 'Save Employee',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.button,
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _loadError(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              controller.loadErrorMessage.value,
              textAlign: TextAlign.center,
              style: AppTextStyles.body.copyWith(color: AppColors.error),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed:
                  controller.isLoading.value ? null : controller.loadFormData,
              child: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  Widget _section({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.employeeCardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: AppColors.primaryBlue, size: 20),
                const SizedBox(width: 9),
                Expanded(
                  child: Text(
                    title,
                    style: AppTextStyles.sectionHeading.copyWith(
                      color: AppColors.employeeInk,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ...children.map(
              (child) => Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: child,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _textField(
    String field,
    String label, {
    bool required = false,
    bool enabled = true,
    TextInputType keyboardType = TextInputType.text,
    TextCapitalization textCapitalization = TextCapitalization.none,
    List<TextInputFormatter> inputFormatters = const [],
    String? prefixText,
    int? maxLength,
    int maxLines = 1,
  }) {
    final controllerText = controller.textControllers[field]!;
    return TextFormField(
      controller: controllerText,
      enabled: enabled && !controller.isSaving.value,
      keyboardType: keyboardType,
      textCapitalization: textCapitalization,
      inputFormatters: inputFormatters,
      maxLength: maxLength,
      maxLines: maxLines,
      style: AppTextStyles.body.copyWith(color: AppColors.employeeInk),
      validator: (_) => controller.validateField(field),
      onChanged: (value) => controller.onTextChanged(
        field,
        field == 'bank_ifsc_code' ? value.toUpperCase() : value,
      ),
      decoration: _decoration(
        label + (required ? ' *' : ''),
        prefixText: prefixText,
      ),
    );
  }

  Widget _dropdown(
    String field,
    String label,
    List<Map<String, dynamic>> options, {
    bool required = false,
    bool enabled = true,
    String placeholder = 'Select',
    String? helper,
    ValueChanged<String?>? onChanged,
  }) {
    final current = _selectedValue(field);
    final hasCurrent = options.any((item) => '${item['id']}' == current);
    return DropdownButtonFormField<String>(
      initialValue: hasCurrent ? current : null,
      isExpanded: true,
      validator: (_) => controller.validateField(field),
      onChanged: enabled && !controller.isSaving.value
          ? onChanged ?? (value) => controller.setValue(field, value ?? '')
          : null,
      items: options
          .map(
            (item) => DropdownMenuItem<String>(
              value: '${item['id']}',
              child: Text(
                '${item['name'] ?? ''}'
                '${item['is_active'] == false ? ' (inactive)' : ''}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.body,
              ),
            ),
          )
          .toList(),
      style: AppTextStyles.body.copyWith(color: AppColors.employeeInk),
      decoration: _decoration(
        label + (required ? ' *' : ''),
        helperText: helper,
      ),
      hint: Text(
        placeholder,
        style: AppTextStyles.body.copyWith(color: AppColors.muted),
      ),
    );
  }

  Widget _radioGroup<T>({
    required String field,
    required String label,
    required List<(T, String)> choices,
    required bool enabled,
    required bool required,
  }) {
    final current = controller.formValues[field] as T?;
    return FormField<T>(
      initialValue: current,
      validator: (_) => controller.validateField(field),
      builder: (state) => InputDecorator(
        decoration: _decoration(
          label + (required ? ' *' : ''),
          errorText: state.errorText,
        ),
        child: RadioGroup<T>(
          groupValue: current,
          onChanged: (value) {
            if (!enabled || controller.isSaving.value || value == null) {
              return;
            }
            controller.setValue(field, value);
            state.didChange(value);
          },
          child: Wrap(
            spacing: 8,
            runSpacing: 0,
            children: choices
                .map(
                  (choice) => SizedBox(
                    width: 142,
                    child: Material(
                      color: AppColors.transparent,
                      child: RadioListTile<T>(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        enabled: enabled && !controller.isSaving.value,
                        title: Text(
                          choice.$2,
                          style: AppTextStyles.body,
                        ),
                        value: choice.$1,
                      ),
                    ),
                  ),
                )
                .toList(),
          ),
        ),
      ),
    );
  }

  Widget _dateField(
    BuildContext context,
    String field,
    String label, {
    required bool enabled,
  }) {
    final value = _selectedValue(field);
    return FormField<String>(
      initialValue: value,
      validator: (_) => controller.validateField(field),
      builder: (state) => InkWell(
        onTap: enabled && !controller.isSaving.value
            ? () async {
                await controller.selectDate(context, field);
                state.didChange(_selectedValue(field));
              }
            : null,
        borderRadius: BorderRadius.circular(14),
        child: InputDecorator(
          decoration: _decoration(
            label,
            errorText: state.errorText,
            suffixIcon: const Icon(Icons.calendar_today_outlined, size: 19),
          ),
          child: Text(
            value.isEmpty
                ? 'Select date'
                : DateFormat('dd MMM yyyy').format(DateTime.parse(value)),
            style: AppTextStyles.body.copyWith(
              color: value.isEmpty ? AppColors.muted : AppColors.employeeInk,
            ),
          ),
        ),
      ),
    );
  }

  Widget _documentGroup(
    String title,
    String docType,
    List<(String, String)> sides, {
    required bool enabled,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.surfaceBorder),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.cardTitle),
          const SizedBox(height: 8),
          for (final (side, sideLabel) in sides)
            _documentSlot(
              '$docType:$side',
              sideLabel.isEmpty ? 'Select file' : sideLabel,
              enabled: enabled,
            ),
        ],
      ),
    );
  }

  Widget _documentSlot(
    String key,
    String label, {
    required bool enabled,
  }) {
    final file = controller.selectedDocuments[key];
    final error = controller.documentErrors[key];
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  file?.name ?? label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.bodySmall.copyWith(
                    color: file == null
                        ? AppColors.textSecondary
                        : AppColors.employeeInk,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              if (file != null)
                IconButton(
                  onPressed: controller.isSaving.value
                      ? null
                      : () => controller.removeDocument(key),
                  tooltip: 'Remove selected file',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close, size: 18),
                )
              else
                OutlinedButton.icon(
                  onPressed: enabled && !controller.isSaving.value
                      ? () => controller.pickDocument(key)
                      : null,
                  icon: const Icon(Icons.attach_file, size: 17),
                  label: Text(
                    'Choose',
                    style: AppTextStyles.textButton.copyWith(
                      fontSize: AppTextStyles.size12,
                    ),
                  ),
                ),
            ],
          ),
          if (error != null && error.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                error,
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.error,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _switchField(
    String field,
    String label, {
    required bool enabled,
  }) {
    return Material(
      color: AppColors.transparent,
      child: SwitchListTile.adaptive(
        contentPadding: EdgeInsets.zero,
        title: Text(label, style: AppTextStyles.body),
        value: controller.formValues[field] == true,
        onChanged: enabled && !controller.isSaving.value
            ? (value) => controller.setValue(field, value)
            : null,
      ),
    );
  }

  Widget _infoBox(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.infoBackground,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        style: AppTextStyles.bodySmall.copyWith(
          color: AppColors.textSecondary,
          height: 1.4,
        ),
      ),
    );
  }

  Widget _errorBox(String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.errorBackground,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        message,
        style: AppTextStyles.bodySmall.copyWith(
          color: AppColors.errorDark,
          height: 1.4,
        ),
      ),
    );
  }

  InputDecoration _decoration(
    String label, {
    String? helperText,
    String? errorText,
    String? prefixText,
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      helperText: helperText,
      errorText: errorText,
      prefixText: prefixText,
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: AppColors.surface,
      labelStyle: AppTextStyles.body.copyWith(
        color: AppColors.textSecondary,
      ),
      hintStyle: AppTextStyles.body.copyWith(color: AppColors.muted),
      contentPadding: const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 15,
      ),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.surfaceBorder),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.surfaceBorder),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.primaryBlue, width: 1.4),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.error),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: const BorderSide(color: AppColors.error, width: 1.4),
      ),
    );
  }

  String _selectedValue(String field) =>
      '${controller.formValues[field] ?? ''}'.trim();
}
