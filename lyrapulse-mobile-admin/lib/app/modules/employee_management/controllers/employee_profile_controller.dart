import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:intl/intl.dart';

import '../models/employee_profile_model.dart';
import '../services/employee_management_api.dart';

class EmployeeProfileController extends GetxController {
  EmployeeProfileController(this._api, {int? employeeId})
      : _initialEmployeeId = employeeId,
        _employeeId = employeeId;

  final EmployeeManagementApi _api;
  final int? _initialEmployeeId;

  static const _textFields = [
    'employee_code',
    'first_name',
    'last_name',
    'phone_number',
    'email',
    'display_name',
    'date_of_birth',
    'address',
    'emergency_contact_name',
    'emergency_contact_number',
    'emergency_contact_relation',
    'joining_date',
    'monthly_salary',
    'bank_name',
    'bank_branch_name',
    'bank_account_number',
    'bank_ifsc_code',
  ];

  static const _editableFields = [
    'employee_code',
    'first_name',
    'last_name',
    'phone_number',
    'email',
    'display_name',
    'gender',
    'date_of_birth',
    'address',
    'emergency_contact_name',
    'emergency_contact_number',
    'emergency_contact_relation',
    'branch',
    'department',
    'designation',
    'employee_type',
    'door_lock_permission',
    'joining_date',
    'salary_type',
    'monthly_salary',
    'payroll_group',
    'bank_name',
    'bank_branch_name',
    'bank_account_number',
    'bank_ifsc_code',
  ];

  static const _sensitiveFields = {
    'salary_type',
    'monthly_salary',
    'payroll_group',
    'bank_name',
    'bank_branch_name',
    'bank_account_number',
    'bank_ifsc_code',
  };

  final isLoading = false.obs;
  final isRefreshing = false.obs;
  final isSaving = false.obs;
  final isEditing = false.obs;
  final errorMessage = ''.obs;
  final refreshErrorMessage = ''.obs;
  final saveErrorMessage = ''.obs;
  final profile = Rxn<EmployeeProfileModel>();
  final formAccess = <String, bool>{}.obs;
  final editValues = <String, dynamic>{}.obs;
  final fieldErrors = <String, String>{}.obs;
  final branches = <Map<String, dynamic>>[].obs;
  final departments = <Map<String, dynamic>>[].obs;
  final designations = <Map<String, dynamic>>[].obs;
  final employeeTypes = <Map<String, dynamic>>[].obs;
  final payrollGroups = <Map<String, dynamic>>[].obs;
  final textControllers = {
    for (final field in _textFields) field: TextEditingController(),
  };

  int? _employeeId;

  int? get employeeId => _employeeId;
  bool get hasValidEmployeeId => _employeeId != null && _employeeId! > 0;
  bool get canViewSensitive => formAccess['can_view_sensitive'] == true;
  bool get canChangeSensitive => formAccess['can_change_sensitive'] == true;

  @override
  void onInit() {
    super.onInit();
    final argument = Get.arguments;
    final argumentId = argument is int
        ? argument
        : argument is Map
            ? int.tryParse('${argument['id']}')
            : null;
    _employeeId = _initialEmployeeId ?? argumentId;

    if (_employeeId == null || _employeeId! <= 0) {
      errorMessage.value = 'A valid employee ID was not provided.';
      return;
    }
    loadProfile();
  }

  Future<void> loadProfile() async {
    final id = _employeeId;
    if (id == null || id <= 0 || isLoading.value) return;

    isLoading.value = true;
    errorMessage.value = '';
    try {
      final responses = await Future.wait<dynamic>([
        _api.getEmployee(id),
        _api.getEmployeeFormAccess(),
        _api.getBranches(includeInactive: true),
        _api.getDepartments(includeInactive: true),
        _api.getDesignations(includeInactive: true),
        _api.getEmployeeTypes(includeInactive: true),
        _api.getPayrollGroups(includeInactive: true),
      ]);

      final loadedProfile = _readProfile(responses[0], id);
      final access = _readObject(responses[1], 'employee form access');
      const accessFields = [
        'can_view_sensitive',
        'can_change_sensitive',
        'can_edit_attendance_permissions',
      ];
      for (final field in accessFields) {
        if (access[field] is! bool) {
          throw FormatException(
            'The form-access response is missing $field.',
          );
        }
      }

      final loadedBranches = _readOptions(responses[2], 'branches');
      final loadedDepartments = _readOptions(responses[3], 'departments');
      final loadedDesignations = _readOptions(responses[4], 'designations');
      final loadedEmployeeTypes = _readOptions(responses[5], 'employee types');
      final loadedPayrollGroups = _readOptions(responses[6], 'payroll groups');

      profile.value = loadedProfile;
      formAccess.assignAll({
        for (final field in accessFields) field: access[field] as bool,
      });
      branches.assignAll(loadedBranches);
      departments.assignAll(loadedDepartments);
      designations.assignAll(loadedDesignations);
      employeeTypes.assignAll(loadedEmployeeTypes);
      payrollGroups.assignAll(loadedPayrollGroups);
      refreshErrorMessage.value = '';
    } catch (error) {
      errorMessage.value = _errorMessage(
        error,
        fallback: 'Unable to load this employee profile. Please retry.',
      );
    } finally {
      isLoading.value = false;
    }
  }

  Future<bool> refreshProfile() async {
    final id = _employeeId;
    if (id == null || id <= 0 || isRefreshing.value || isEditing.value) {
      return false;
    }

    isRefreshing.value = true;
    refreshErrorMessage.value = '';
    try {
      profile.value = _readProfile(await _api.getEmployee(id), id);
      saveErrorMessage.value = '';
      return true;
    } catch (error) {
      refreshErrorMessage.value = _errorMessage(
        error,
        fallback: 'Unable to refresh the employee profile. Please retry.',
      );
      return false;
    } finally {
      isRefreshing.value = false;
    }
  }

  void beginEditing() {
    final current = profile.value;
    if (current == null || isSaving.value) return;

    final data = current.data;
    editValues.assignAll({
      for (final field in _editableFields)
        if (!_sensitiveFields.contains(field) || canViewSensitive)
          field: data[field] ?? '',
      'bank_account_number': '',
    });
    for (final field in _textFields) {
      final value = editValues[field];
      textControllers[field]!.text = field == 'bank_account_number'
          ? ''
          : const ['date_of_birth', 'joining_date'].contains(field)
              ? _formatDate(value) ?? ''
              : '${value ?? ''}';
    }
    fieldErrors.clear();
    saveErrorMessage.value = '';
    isEditing.value = true;
  }

  void cancelEditing() {
    if (isSaving.value) return;
    isEditing.value = false;
    editValues.clear();
    fieldErrors.clear();
    saveErrorMessage.value = '';
  }

  void onTextChanged(String field, String value) {
    editValues[field] = value;
    fieldErrors.remove(field);
    saveErrorMessage.value = '';
  }

  void setValue(String field, dynamic value) {
    final previous = editValues[field];
    editValues[field] = value;
    fieldErrors.remove(field);
    saveErrorMessage.value = '';

    if (field == 'branch' && '$previous' != '$value') {
      editValues['department'] = '';
      editValues['designation'] = '';
    } else if (field == 'department' && '$previous' != '$value') {
      editValues['designation'] = '';
    }
  }

  Future<void> selectDate(BuildContext context, String field) async {
    final now = DateTime.now();
    final currentValue = '${editValues[field] ?? ''}';
    final selected = DateTime.tryParse(currentValue);
    final isBirthDate = field == 'date_of_birth';
    final lastDate = isBirthDate
        ? DateTime(now.year, now.month, now.day)
            .subtract(const Duration(days: 1))
        : DateTime(now.year + 50);
    final suggestedDate = selected ??
        (isBirthDate
            ? DateTime(now.year - 25, now.month, now.day)
            : DateTime(now.year, now.month, now.day));
    final firstDate = DateTime(1900);
    final initialDate = suggestedDate.isAfter(lastDate)
        ? lastDate
        : suggestedDate.isBefore(firstDate)
            ? firstDate
            : suggestedDate;
    final date = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(1900),
      lastDate: lastDate,
    );
    if (date != null) {
      setValue(
        field,
        '${date.year.toString().padLeft(4, '0')}-'
        '${date.month.toString().padLeft(2, '0')}-'
        '${date.day.toString().padLeft(2, '0')}',
      );
      textControllers[field]?.text = _formatDate(editValues[field]) ?? '';
    }
  }

  String? validateField(String field) {
    final value = '${editValues[field] ?? ''}'.trim();
    String? error;
    switch (field) {
      case 'employee_code':
        if (value.isEmpty) {
          error = 'Employee code is required.';
        } else if (value.length > 30) {
          error = 'Employee code must be 30 characters or fewer.';
        }
      case 'first_name':
        if (value.isEmpty) error = 'First name is required.';
        if (value.length > 100) {
          error = 'First name must be 100 characters or fewer.';
        }
      case 'last_name':
        if (value.length > 100) {
          error = 'Last name must be 100 characters or fewer.';
        }
      case 'display_name':
        if (value.length > 150) {
          error = 'Display name must be 150 characters or fewer.';
        }
      case 'phone_number':
        final digits = value.replaceAll(RegExp(r'\D'), '');
        if (value.length > 20 ||
            !(digits.length == 10 ||
                (digits.length == 12 && digits.startsWith('91')))) {
          error = 'Enter a valid 10-digit mobile number.';
        }
      case 'email':
        if (value.isNotEmpty && !GetUtils.isEmail(value)) {
          error = 'Enter a valid email address.';
        }
      case 'date_of_birth':
        final date = DateTime.tryParse(value);
        if (value.isNotEmpty &&
            (date == null || !date.isBefore(DateTime.now()))) {
          error = 'Date of birth must be in the past.';
        }
      case 'gender':
        if (value.isNotEmpty &&
            !const ['MALE', 'FEMALE', 'OTHER'].contains(value)) {
          error = 'Select a valid gender.';
        }
      case 'branch':
        if (value.isEmpty ||
            !_optionExists(branches, value, allowInactive: false)) {
          error = 'Select an active master branch.';
        }
      case 'department':
        if (value.isNotEmpty && !_optionExists(availableDepartments, value)) {
          error = 'Select a department for the selected branch.';
        }
      case 'designation':
        if (value.isNotEmpty && !_optionExists(availableDesignations, value)) {
          error = 'Select a designation for the selected department.';
        }
      case 'employee_type':
        if (value.isNotEmpty &&
            !_optionExists(employeeTypes, value, allowInactive: true)) {
          error = 'Select a valid employee type.';
        }
      case 'door_lock_permission':
        if (editValues[field] is! bool) {
          error = 'Select a door lock permission.';
        }
      case 'joining_date':
        if (value.isNotEmpty && DateTime.tryParse(value) == null) {
          error = 'Enter a valid joining date.';
        }
      case 'salary_type':
        if (!const ['MONTHLY', 'HOURLY', 'COMPLIANCE'].contains(value)) {
          error = 'Select a valid salary type.';
        }
      case 'monthly_salary':
        if (value.isNotEmpty &&
            !RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(value)) {
          error = 'Enter a non-negative amount with up to 2 decimal places.';
        }
      case 'payroll_group':
        if (value.isNotEmpty &&
            !_optionExists(payrollGroups, value, allowInactive: true)) {
          error = 'Select a valid payroll group.';
        }
      case 'emergency_contact_name':
      case 'bank_name':
      case 'bank_branch_name':
        if (value.length > 150) {
          error = 'This value must be 150 characters or fewer.';
        }
      case 'emergency_contact_relation':
        if (value.length > 100) {
          error = 'Relationship must be 100 characters or fewer.';
        }
      case 'emergency_contact_number':
        final digits = value.replaceAll(RegExp(r'\D'), '');
        final isValidPhone = digits.length == 10 ||
            (digits.length == 12 && digits.startsWith('91'));
        if (value.length > 20 || (value.isNotEmpty && !isValidPhone)) {
          error = 'Enter a valid 10-digit contact number.';
        }
      case 'bank_ifsc_code':
        if (value.isNotEmpty &&
            !RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$', caseSensitive: false)
                .hasMatch(value)) {
          error = 'Enter a valid 11-character IFSC code.';
        }
      case 'bank_account_number':
        final compact = value.replaceAll(RegExp(r'\s+'), '');
        if (compact.isNotEmpty &&
            !RegExp(r'^[A-Za-z0-9]{6,34}$').hasMatch(compact)) {
          error = 'Account number must contain 6–34 letters or digits.';
        }
    }
    if (error != null) fieldErrors[field] = error;
    return error;
  }

  String? displayValue(String field) {
    final data = profile.value?.data;
    if (data == null) return null;
    dynamic value;
    switch (field) {
      case 'name':
        final name = data['name'];
        if (name is String && name.trim().isNotEmpty) return name.trim();
        final firstName = '${data['first_name'] ?? ''}'.trim();
        final lastName = '${data['last_name'] ?? ''}'.trim();
        final combined =
            [firstName, lastName].where((part) => part.isNotEmpty).join(' ');
        return combined.isEmpty ? null : combined;
      case 'branch':
        return _optionName(branches, data['branch']);
      case 'department':
        return _optionName(departments, data['department']);
      case 'designation':
        return _optionName(designations, data['designation']);
      case 'employee_type':
        return _optionName(employeeTypes, data['employee_type']);
      case 'payroll_group':
        return _optionName(payrollGroups, data['payroll_group']);
      case 'gender':
        value = data[field];
        return switch (value) {
          'MALE' => 'Male',
          'FEMALE' => 'Female',
          'OTHER' => 'Other',
          _ => _stringValue(value),
        };
      case 'salary_type':
        value = data[field];
        return switch (value) {
          'MONTHLY' => 'Monthly',
          'HOURLY' => 'Hourly',
          'COMPLIANCE' => 'Compliance',
          _ => _stringValue(value),
        };
      case 'door_lock_permission':
        value = data[field];
        return value is bool ? (value ? 'Enabled' : 'Disabled') : null;
      case 'date_of_birth':
      case 'joining_date':
        return _formatDate(data[field]);
      case 'bank_account_number':
        value = data['bank_account_number_masked'];
      default:
        value = data[field];
    }
    return _stringValue(value);
  }

  String? get designationName => displayValue('designation');

  String? get statusLabel {
    final active = profile.value?.data['is_active'];
    if (active is! bool) return null;
    return active ? 'Active' : 'Inactive';
  }

  List<Map<String, dynamic>> optionsFor(String field) {
    final currentId = '${editValues[field] ?? ''}';
    List<Map<String, dynamic>> options;
    switch (field) {
      case 'branch':
        options = branches;
      case 'department':
        options = availableDepartments;
      case 'designation':
        options = availableDesignations;
      case 'employee_type':
        options = employeeTypes;
      case 'payroll_group':
        options = payrollGroups;
      default:
        return const [];
    }
    return options
        .where(
          (option) =>
              option['is_active'] != false || '${option['id']}' == currentId,
        )
        .toList();
  }

  List<Map<String, dynamic>> get availableDepartments => departments
      .where((item) => '${item['branch']}' == '${editValues['branch'] ?? ''}')
      .toList();

  List<Map<String, dynamic>> get availableDesignations => designations
      .where(
        (item) =>
            '${item['department']}' == '${editValues['department'] ?? ''}',
      )
      .toList();

  Future<void> saveProfile() async {
    final id = _employeeId;
    if (id == null || isSaving.value || !isEditing.value) return;

    fieldErrors.clear();
    final payload = _buildPatch();
    for (final field in payload.keys) {
      validateField(field);
    }
    if (fieldErrors.isNotEmpty) {
      saveErrorMessage.value = fieldErrors.values.first;
      Get.snackbar('Check the profile fields', saveErrorMessage.value);
      return;
    }
    if (payload.isEmpty) {
      Get.snackbar('No changes', 'There are no profile changes to save.');
      return;
    }

    isSaving.value = true;
    saveErrorMessage.value = '';
    try {
      await _api.updateEmployee(id, payload);
      isEditing.value = false;
      editValues.clear();

      if (await refreshProfile()) {
        Get.snackbar('Profile updated', 'Employee details were refreshed.');
      } else {
        saveErrorMessage.value =
            'Changes were saved, but the latest profile could not be loaded. Retry to verify the updated data.';
        Get.snackbar('Saved, refresh failed', saveErrorMessage.value);
      }
    } catch (error) {
      saveErrorMessage.value = _errorMessage(
        error,
        fallback: 'Unable to save the employee profile.',
      );
      Get.snackbar('Unable to save profile', saveErrorMessage.value);
    } finally {
      isSaving.value = false;
    }
  }

  Map<String, dynamic> _buildPatch() {
    final data = profile.value?.data;
    if (data == null) return {};

    final payload = <String, dynamic>{};
    for (final field in _editableFields) {
      if (_sensitiveFields.contains(field) &&
          (!canViewSensitive || !canChangeSensitive)) {
        continue;
      }
      final rawValue = editValues[field];
      if (rawValue == null) continue;
      if (field != 'bank_account_number' &&
          _valuesEqual(data[field], rawValue)) {
        continue;
      }
      final value = _patchValue(field, rawValue);
      if (field == 'bank_account_number' &&
          (value == null || '$value'.trim().isEmpty)) {
        continue;
      }
      if (!_valuesEqual(data[field], value)) {
        payload[field] = value;
      }
    }
    return payload;
  }

  dynamic _patchValue(String field, dynamic value) {
    if (field == 'door_lock_permission') return value;
    if (const [
      'branch',
      'department',
      'designation',
      'employee_type',
      'payroll_group'
    ].contains(field)) {
      final text = '$value'.trim();
      return text.isEmpty ? null : int.tryParse(text);
    }
    if (const ['date_of_birth', 'joining_date'].contains(field)) {
      final text = '$value'.trim();
      return text.isEmpty ? null : text;
    }
    if (field == 'monthly_salary') {
      final text = '$value'.trim();
      return text.isEmpty ? null : text;
    }
    if (field == 'bank_account_number') {
      return '$value'.replaceAll(RegExp(r'\s+'), '');
    }
    final text = '$value'.trim();
    return field == 'bank_ifsc_code' ? text.toUpperCase() : text;
  }

  bool _valuesEqual(dynamic current, dynamic next) {
    if (next == null) return current == null || current == '';
    if (current is bool || next is bool) return current == next;
    if (current == null || current == '') return next == '';
    final currentNumber = num.tryParse('$current');
    final nextNumber = num.tryParse('$next');
    if (currentNumber != null && nextNumber != null) {
      return currentNumber == nextNumber;
    }
    return '$current' == '$next';
  }

  bool _optionExists(
    List<Map<String, dynamic>> options,
    String id, {
    bool allowInactive = true,
  }) {
    return options.any(
      (option) =>
          '${option['id']}' == id &&
          (allowInactive || option['is_active'] != false),
    );
  }

  String? _optionName(
    List<Map<String, dynamic>> options,
    dynamic id,
  ) {
    if (id == null) return null;
    for (final option in options) {
      if ('${option['id']}' == '$id') {
        final name = option['name'];
        return name is String && name.trim().isNotEmpty ? name.trim() : null;
      }
    }
    return null;
  }

  String? _stringValue(dynamic value) {
    if (value == null) return null;
    final text = '$value'.trim();
    return text.isEmpty ? null : text;
  }

  String? _formatDate(dynamic value) {
    if (value == null || '$value'.trim().isEmpty) return null;
    final date = DateTime.tryParse('$value');
    return date == null ? '$value' : DateFormat('d MMM yyyy').format(date);
  }

  EmployeeProfileModel _readProfile(dynamic raw, int expectedId) {
    final result = EmployeeProfileModel.fromJson(
      _readObject(raw, 'employee profile'),
    );
    if (result.id != expectedId) {
      throw FormatException(
        'The employee response ID ${result.id} did not match the selected employee.',
      );
    }
    return result;
  }

  Map<String, dynamic> _readObject(dynamic raw, String name) {
    if (raw is! Map || raw['data'] is! Map) {
      throw FormatException('The $name response was not a valid object.');
    }
    return Map<String, dynamic>.from(raw['data'] as Map);
  }

  List<Map<String, dynamic>> _readOptions(dynamic raw, String name) {
    if (raw is! Map || raw['data'] is! List) {
      throw FormatException('The $name response was not a valid list.');
    }
    return (raw['data'] as List).map((item) {
      if (item is! Map ||
          item['id'] == null ||
          item['name'] is! String ||
          item['is_active'] is! bool) {
        throw FormatException(
            'The $name response contained an invalid option.');
      }
      return Map<String, dynamic>.from(item);
    }).toList();
  }

  String _errorMessage(
    Object error, {
    required String fallback,
  }) {
    if (error is DioException) {
      final response = error.response?.data;
      if (response is Map) {
        final errors = response['errors'];
        if (errors is Map && errors.isNotEmpty) {
          return errors.entries
              .map((entry) => '${entry.key}: ${entry.value}')
              .join('\n');
        }
        final message = response['message'];
        if (message is String && message.trim().isNotEmpty) {
          return message.trim();
        }
        final detail = response['detail'];
        if (detail is String && detail.trim().isNotEmpty) {
          return detail.trim();
        }
      }
      final message = error.message;
      return message == null || message.trim().isEmpty ? fallback : message;
    }
    if (error is FormatException) return error.message;
    return error.toString().isEmpty ? fallback : error.toString();
  }

  @override
  void onClose() {
    for (final textController in textControllers.values) {
      textController.dispose();
    }
    super.onClose();
  }
}
