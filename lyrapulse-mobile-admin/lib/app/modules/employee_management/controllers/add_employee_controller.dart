import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../services/employee_management_api.dart';

class AddEmployeeController extends GetxController {
  AddEmployeeController(this._api);

  final EmployeeManagementApi _api;
  final formKey = GlobalKey<FormState>();

  static const _textFieldNames = [
    'employee_code',
    'name',
    'display_name',
    'phone_number',
    'email',
    'pf_number',
    'uan_number',
    'esic_number',
    'address',
    'monthly_salary',
    'bank_name',
    'bank_branch_name',
    'bank_account_number',
    'bank_ifsc_code',
    'emergency_contact_number',
    'emergency_contact_name',
    'emergency_contact_relation',
    'emergency_contact_address',
  ];

  static const attendancePermissionFields = [
    'mobile_gps_attendance_enabled',
    'location_attendance_enabled',
    'photo_attendance_enabled',
    'biometric_attendance_enabled',
  ];

  static const documentSlots = [
    {'key': 'AADHAAR:FRONT', 'docType': 'AADHAAR', 'side': 'FRONT'},
    {'key': 'AADHAAR:BACK', 'docType': 'AADHAAR', 'side': 'BACK'},
    {
      'key': 'DRIVING_LICENCE:FRONT',
      'docType': 'DRIVING_LICENCE',
      'side': 'FRONT'
    },
    {
      'key': 'DRIVING_LICENCE:BACK',
      'docType': 'DRIVING_LICENCE',
      'side': 'BACK'
    },
    {'key': 'PAN:SINGLE', 'docType': 'PAN', 'side': 'SINGLE'},
    {'key': 'PHOTO:SINGLE', 'docType': 'PHOTO', 'side': 'SINGLE'},
  ];

  final textControllers = {
    for (final name in _textFieldNames) name: TextEditingController(),
  };
  final formValues = <String, dynamic>{}.obs;
  final formAccess = <String, bool>{}.obs;
  final branches = <Map<String, dynamic>>[].obs;
  final departments = <Map<String, dynamic>>[].obs;
  final designations = <Map<String, dynamic>>[].obs;
  final employeeTypes = <Map<String, dynamic>>[].obs;
  final payrollGroups = <Map<String, dynamic>>[].obs;
  final selectedDocuments = <String, PlatformFile>{}.obs;
  final documentErrors = <String, String>{}.obs;
  final fieldErrors = <String, String>{}.obs;
  final isLoading = true.obs;
  final isSaving = false.obs;
  final loadErrorMessage = ''.obs;
  final saveErrorMessage = ''.obs;
  final createdEmployeeId = RxnInt();

  bool _attendancePermissionsSaved = false;
  bool _creationSucceededWithoutId = false;

  bool get canViewSensitive => formAccess['can_view_sensitive'] == true;
  bool get canChangeSensitive => formAccess['can_change_sensitive'] == true;
  bool get canEditAttendancePermissions =>
      formAccess['can_edit_attendance_permissions'] == true;
  bool get sensitiveVisible => canViewSensitive || canChangeSensitive;
  bool get requirePayrollGroup =>
      canChangeSensitive && payrollGroups.isNotEmpty;
  bool get isEmployeeCreated => createdEmployeeId.value != null;

  List<Map<String, dynamic>> get companies {
    final values = <String, Map<String, dynamic>>{};
    for (final branch in branches) {
      final organization = branch['organization'];
      if (organization is! Map ||
          organization['id'] == null ||
          organization['name'] == null ||
          organization['is_active'] == false) {
        continue;
      }
      final value = Map<String, dynamic>.from(organization);
      values['${value['id']}'] = value;
    }
    return values.values.toList()
      ..sort((left, right) => '${left['name']}'.compareTo('${right['name']}'));
  }

  List<Map<String, dynamic>> get availableBranches {
    final selectedCompany = _value('organization');
    final hasCompanyOptions = companies.isNotEmpty;
    if (hasCompanyOptions && selectedCompany.isEmpty) return [];
    return branches.where((branch) {
      if (branch['is_active'] == false) return false;
      if (!hasCompanyOptions) return true;
      final organization = branch['organization'];
      final organizationId =
          organization is Map ? organization['id'] : organization;
      return '$organizationId' == selectedCompany;
    }).toList();
  }

  List<Map<String, dynamic>> get availableDepartments => departments
      .where(
        (item) =>
            item['is_active'] != false &&
            '${item['branch']}' == _value('branch'),
      )
      .toList();

  List<Map<String, dynamic>> get availableDesignations => designations
      .where(
        (item) =>
            item['is_active'] != false &&
            '${item['department']}' == _value('department'),
      )
      .toList();

  @override
  void onInit() {
    super.onInit();
    formValues.assignAll({
      for (final field in _textFieldNames) field: '',
      'organization': '',
      'branch': '',
      'department': '',
      'designation': '',
      'employee_type': '',
      'door_lock_permission': true,
      'joining_date': '',
      'salary_type': 'MONTHLY',
      'payroll_group': '',
      'date_of_birth': '',
      'is_active': true,
      for (final field in attendancePermissionFields) field: false,
    });
    loadFormData();
  }

  Future<void> loadFormData() async {
    isLoading.value = true;
    loadErrorMessage.value = '';
    try {
      final responses = await Future.wait([
        _api.getEmployeeFormAccess(),
        _api.getBranches(),
        _api.getDepartments(),
        _api.getDesignations(),
        _api.getEmployeeTypes(),
        _api.getPayrollGroups(),
      ]);
      final access = _readObject(responses[0], 'employee form access');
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
      formAccess.assignAll({
        for (final field in accessFields) field: access[field] as bool,
      });
      branches.assignAll(_readList(responses[1], 'branches'));
      departments.assignAll(_readList(responses[2], 'departments'));
      designations.assignAll(_readList(responses[3], 'designations'));
      employeeTypes.assignAll(_readList(responses[4], 'employee types'));
      payrollGroups.assignAll(_readList(responses[5], 'payroll groups'));

      if (companies.length == 1 && _value('organization').isEmpty) {
        setValue('organization', companies.single['id'].toString());
      }
    } catch (error) {
      loadErrorMessage.value = _errorMessage(
        error,
        fallback: 'Unable to load employee form options. Please retry.',
      );
    } finally {
      isLoading.value = false;
    }
  }

  void setValue(String field, dynamic value) {
    formValues[field] = value;
    fieldErrors.remove(field);
    saveErrorMessage.value = '';
  }

  void onTextChanged(String field, String value) {
    setValue(field, value);
  }

  void selectCompany(String? organizationId) {
    formValues['organization'] = organizationId ?? '';
    formValues['branch'] = '';
    formValues['department'] = '';
    formValues['designation'] = '';
    fieldErrors.removeWhere(
      (field, _) => ['branch', 'department', 'designation'].contains(field),
    );
  }

  void selectBranch(String? branchId) {
    formValues['branch'] = branchId ?? '';
    formValues['department'] = '';
    formValues['designation'] = '';
    fieldErrors.removeWhere(
      (field, _) => ['branch', 'department', 'designation'].contains(field),
    );
  }

  void selectDepartment(String? departmentId) {
    formValues['department'] = departmentId ?? '';
    formValues['designation'] = '';
    fieldErrors.remove('department');
    fieldErrors.remove('designation');
  }

  void selectDesignation(String? designationId) {
    setValue('designation', designationId ?? '');
  }

  Future<void> selectDate(BuildContext context, String field) async {
    final now = DateTime.now();
    final selected = DateTime.tryParse(_value(field));
    final initialDate = selected ??
        (field == 'date_of_birth'
            ? DateTime(now.year - 25, now.month, now.day)
            : now);
    final lastDate = field == 'date_of_birth'
        ? DateTime(now.year, now.month, now.day).subtract(
            const Duration(days: 1),
          )
        : DateTime(now.year + 20);
    final date = await showDatePicker(
      context: context,
      initialDate: initialDate.isAfter(lastDate) ? lastDate : initialDate,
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
    }
  }

  String? validateField(String field) {
    final value = _value(field);
    final required = switch (field) {
      'employee_code' => 'Employee code is required.',
      'name' => 'Employee name is required.',
      'phone_number' => 'Mobile number is required.',
      'branch' => 'Select a master branch.',
      'department' => 'Select a department.',
      'designation' => 'Select a designation.',
      _ => null,
    };
    if (required != null && value.isEmpty) return required;

    switch (field) {
      case 'employee_code':
        if (value.length > 30) {
          return 'Employee code must be 30 characters or fewer.';
        }
      case 'phone_number':
        if (!RegExp(r'^\d{10}$').hasMatch(value)) {
          return 'Enter a valid 10-digit mobile number.';
        }
      case 'email':
        if (value.isNotEmpty && !GetUtils.isEmail(value)) {
          return 'Enter a valid email address.';
        }
      case 'branch':
        if (value.isNotEmpty &&
            !availableBranches.any((item) => '${item['id']}' == value)) {
          return 'Select an active branch from the available options.';
        }
      case 'department':
        if (value.isNotEmpty &&
            !availableDepartments.any((item) => '${item['id']}' == value)) {
          return 'Select an active department for this branch.';
        }
      case 'designation':
        if (value.isNotEmpty &&
            !availableDesignations.any((item) => '${item['id']}' == value)) {
          return 'Select an active designation for this department.';
        }
      case 'employee_type':
        if (value.isNotEmpty &&
            !employeeTypes.any((item) => '${item['id']}' == value)) {
          return 'Select a valid employee type.';
        }
      case 'door_lock_permission':
        if (formValues[field] is! bool) return 'Select a door lock permission.';
      case 'salary_type':
        if (!['MONTHLY', 'HOURLY', 'COMPLIANCE'].contains(value)) {
          return 'Select a valid salary type.';
        }
      case 'monthly_salary':
        if (canChangeSensitive &&
            _value('salary_type') == 'MONTHLY' &&
            !RegExp(r'^\d{1,10}(\.\d{1,2})?$').hasMatch(value)) {
          return 'Enter a valid monthly salary (up to 2 decimal places).';
        }
      case 'payroll_group':
        if (requirePayrollGroup && value.isEmpty) {
          return 'Select a payroll group.';
        }
        if (value.isNotEmpty &&
            !payrollGroups.any((item) => '${item['id']}' == value)) {
          return 'Select a valid payroll group.';
        }
      case 'uan_number':
        if (value.isNotEmpty && !RegExp(r'^\d{12}$').hasMatch(value)) {
          return 'UAN must contain exactly 12 digits.';
        }
      case 'esic_number':
        if (value.isNotEmpty && !RegExp(r'^\d{10}$').hasMatch(value)) {
          return 'ESIC IP number must contain exactly 10 digits.';
        }
      case 'emergency_contact_number':
        if (value.isNotEmpty && !RegExp(r'^\d{10}$').hasMatch(value)) {
          return 'Enter a valid 10-digit contact number.';
        }
      case 'date_of_birth':
        if (value.isNotEmpty && value.compareTo(_todayIso()) >= 0) {
          return 'Date of birth must be in the past.';
        }
      case 'bank_ifsc_code':
        if (canChangeSensitive &&
            value.isNotEmpty &&
            !RegExp(r'^[A-Z]{4}0[A-Z0-9]{6}$', caseSensitive: false)
                .hasMatch(value)) {
          return 'Enter a valid IFSC code (e.g. SBIN0001234).';
        }
      case 'bank_account_number':
        final compact = value.replaceAll(RegExp(r'\s+'), '');
        if (canChangeSensitive &&
            value.isNotEmpty &&
            !RegExp(r'^[A-Za-z0-9]{6,34}$').hasMatch(compact)) {
          return 'Account number must contain 6–34 letters or digits.';
        }
    }
    return fieldErrors[field];
  }

  Future<void> pickDocument(String key) async {
    if (!canChangeSensitive || isSaving.value || isEmployeeCreated) return;
    documentErrors.remove(key);
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.custom,
        allowedExtensions: const ['png', 'jpg', 'jpeg', 'pdf'],
        withData: true,
      );
      if (result == null || result.files.isEmpty) return;
      final file = result.files.single;
      final extension = file.extension?.toLowerCase() ?? '';
      if (!const ['png', 'jpg', 'jpeg', 'pdf'].contains(extension)) {
        documentErrors[key] = 'Supported formats: PNG, JPG, JPEG and PDF.';
        return;
      }
      if (file.size == 0) {
        documentErrors[key] = 'The selected file is empty.';
        return;
      }
      if (extension == 'pdf' && file.size > 1024 * 1024) {
        documentErrors[key] = 'PDF files must be 1 MB or smaller.';
        return;
      }
      if (extension != 'pdf' && file.size > 10 * 1024 * 1024) {
        documentErrors[key] = 'Images must be 10 MB or smaller.';
        return;
      }
      if (file.bytes == null) {
        documentErrors[key] = 'Unable to read the selected file.';
        return;
      }
      selectedDocuments[key] = file;
    } catch (error) {
      documentErrors[key] = _errorMessage(
        error,
        fallback: 'Unable to select this document.',
      );
    }
  }

  void removeDocument(String key) {
    selectedDocuments.remove(key);
    documentErrors.remove(key);
  }

  Future<void> submitForm() async {
    if (isSaving.value ||
        isLoading.value ||
        loadErrorMessage.isNotEmpty ||
        _creationSucceededWithoutId) {
      return;
    }
    if (!isEmployeeCreated) {
      final form = formKey.currentState;
      if (form == null) {
        saveErrorMessage.value =
            'The employee form is not ready. Please retry.';
        Get.snackbar('Unable to save', saveErrorMessage.value);
        return;
      }
      if (!form.validate()) {
        Get.snackbar(
          'Check required fields',
          'Complete the highlighted fields before saving.',
          snackPosition: SnackPosition.BOTTOM,
        );
        return;
      }
    }

    isSaving.value = true;
    saveErrorMessage.value = '';
    fieldErrors.clear();
    try {
      if (!isEmployeeCreated) {
        final response = await _api.createEmployee(_buildPayload());
        Map<String, dynamic> created;
        try {
          created = _readObject(response, 'created employee');
        } on FormatException {
          _finishCreationWithoutId();
          return;
        }
        final id = int.tryParse('${created['id']}');
        if (id == null || id < 1) {
          _finishCreationWithoutId();
          return;
        }
        createdEmployeeId.value = id;
      }

      final employeeId = createdEmployeeId.value!;
      if (canEditAttendancePermissions && !_attendancePermissionsSaved) {
        final permissions = <String, bool>{
          for (final field in attendancePermissionFields)
            field: formValues[field] == true,
        };
        try {
          await _api.updateAttendancePermissions(employeeId, permissions);
        } catch (error) {
          saveErrorMessage.value =
              'Employee created, but attendance permissions could not be saved: '
              '${_errorMessage(error, fallback: 'Please retry.')}';
          Get.snackbar(
            'Employee setup incomplete',
            saveErrorMessage.value,
            snackPosition: SnackPosition.BOTTOM,
          );
          return;
        }
        _attendancePermissionsSaved = true;
      }

      await _uploadSelectedDocuments(employeeId);
      if (documentErrors.isNotEmpty) {
        saveErrorMessage.value =
            'Employee created, but some documents could not be uploaded. '
            'Review the errors and retry.';
        Get.snackbar(
          'Employee setup incomplete',
          saveErrorMessage.value,
          snackPosition: SnackPosition.BOTTOM,
        );
        return;
      }

      Get.back<bool>(result: true);
      Get.snackbar(
        'Employee added',
        'The employee was created successfully.',
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (error) {
      final parsed = _parseBackendError(error);
      fieldErrors.assignAll(parsed.fieldErrors);
      saveErrorMessage.value = parsed.message?.trim().isNotEmpty == true
          ? parsed.message!
          : parsed.fieldErrors.isNotEmpty
              ? parsed.fieldErrors.values.join(' ')
              : _errorMessage(
                  error,
                  fallback: 'Unable to create the employee. Please retry.',
                );
      Get.snackbar(
        'Unable to save employee',
        saveErrorMessage.value,
        snackPosition: SnackPosition.BOTTOM,
      );
    } finally {
      isSaving.value = false;
    }
  }

  void _finishCreationWithoutId() {
    _creationSucceededWithoutId = true;
    Get.back<bool>(result: true);
    Get.snackbar(
      'Employee created',
      'The server did not return the employee ID. The list was refreshed; '
          'verify the employee before trying again.',
      snackPosition: SnackPosition.BOTTOM,
    );
  }

  Map<String, dynamic> _buildPayload() {
    final nameParts = _value('name').trim().split(RegExp(r'\s+'));
    final firstName = nameParts.first;
    final lastName = nameParts.length > 1 ? nameParts.skip(1).join(' ') : '';
    final payload = <String, dynamic>{
      'employee_code': _value('employee_code').trim(),
      'first_name': firstName,
      'last_name': lastName,
      'display_name': _value('display_name').trim(),
      'phone_number': _value('phone_number'),
      'email': _value('email').trim(),
      'branch': int.parse(_value('branch')),
      'department': int.parse(_value('department')),
      'designation': int.parse(_value('designation')),
      'employee_type': _optionalId('employee_type'),
      'door_lock_permission': formValues['door_lock_permission'] == true,
      'pf_number': _value('pf_number').trim(),
      'uan_number': _value('uan_number'),
      'esic_number': _value('esic_number'),
      'address': _value('address'),
      'joining_date': _optionalDate('joining_date'),
      'date_of_birth': _optionalDate('date_of_birth'),
      'is_active': true,
      'emergency_contact_number': _value('emergency_contact_number'),
      'emergency_contact_name': _value('emergency_contact_name').trim(),
      'emergency_contact_relation': _value('emergency_contact_relation').trim(),
      'emergency_contact_address': _value('emergency_contact_address'),
    };
    if (canChangeSensitive) {
      final salaryType = _value('salary_type');
      payload.addAll({
        'salary_type': salaryType,
        'monthly_salary':
            salaryType == 'MONTHLY' && _value('monthly_salary').isNotEmpty
                ? _value('monthly_salary')
                : null,
        'payroll_group': _optionalId('payroll_group'),
        'bank_name': _value('bank_name').trim(),
        'bank_branch_name': _value('bank_branch_name').trim(),
        'bank_ifsc_code': _value('bank_ifsc_code').trim().toUpperCase(),
      });
      final accountNumber =
          _value('bank_account_number').replaceAll(RegExp(r'\s+'), '');
      if (accountNumber.isNotEmpty) {
        payload['bank_account_number'] = accountNumber;
      }
    }
    return payload;
  }

  Future<void> _uploadSelectedDocuments(int employeeId) async {
    for (final slot in documentSlots) {
      final key = slot['key']!;
      final file = selectedDocuments[key];
      if (file == null) continue;
      final bytes = file.bytes;
      if (bytes == null) {
        documentErrors[key] = 'Unable to read the selected file.';
        continue;
      }
      try {
        await _api.uploadEmployeeDocument(
          employeeId,
          docType: slot['docType']!,
          side: slot['side']!,
          fileName: file.name,
          bytes: bytes,
        );
        selectedDocuments.remove(key);
        documentErrors.remove(key);
      } catch (error) {
        documentErrors[key] = _errorMessage(
          error,
          fallback: 'Upload failed.',
        );
      }
    }
  }

  String _value(String field) => '${formValues[field] ?? ''}'.trim();

  int? _optionalId(String field) {
    final value = _value(field);
    return value.isEmpty ? null : int.tryParse(value);
  }

  String? _optionalDate(String field) {
    final value = _value(field);
    return value.isEmpty ? null : value;
  }

  static String _todayIso() {
    final today = DateTime.now();
    return '${today.year.toString().padLeft(4, '0')}-'
        '${today.month.toString().padLeft(2, '0')}-'
        '${today.day.toString().padLeft(2, '0')}';
  }

  static Map<String, dynamic> _readObject(dynamic raw, String source) {
    dynamic value = raw;
    if (value is Map) value = value['data'] ?? value;
    if (value is Map) return Map<String, dynamic>.from(value);
    throw FormatException('The $source response was not an object.');
  }

  static List<Map<String, dynamic>> _readList(dynamic raw, String source) {
    dynamic value = raw;
    if (value is Map) value = value['data'] ?? value;
    if (value is! List || value.any((item) => item is! Map)) {
      throw FormatException('The $source response was not a list of options.');
    }
    return value.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  static ({Map<String, String> fieldErrors, String? message})
      _parseBackendError(
    Object error,
  ) {
    if (error is! DioException) {
      return (fieldErrors: const {}, message: null);
    }
    final raw = error.response?.data;
    if (raw is! Map) {
      return (fieldErrors: const {}, message: null);
    }
    final body = Map<String, dynamic>.from(raw);
    final data = body['data'];
    dynamic source = body['errors'];
    if (source == null && data is Map) {
      source = data['errors'] ?? data;
    }
    if (source == null &&
        !body.containsKey('detail') &&
        !body.containsKey('message')) {
      source = body;
    }
    final fieldErrors = <String, String>{};
    if (source is Map) {
      for (final entry in source.entries) {
        final field = entry.key == 'first_name' || entry.key == 'last_name'
            ? 'name'
            : '${entry.key}';
        final messages = entry.value;
        fieldErrors[field] = messages is List
            ? messages.map((message) => '$message').join(' ')
            : '$messages';
      }
    }
    final message = body['detail'] ?? body['message'];
    return (
      fieldErrors: fieldErrors,
      message: message == null ? null : '$message',
    );
  }

  static String _errorMessage(
    Object error, {
    required String fallback,
  }) {
    if (error is FormatException) return error.message;
    final parsed = _parseBackendError(error);
    if (parsed.message != null && parsed.message!.trim().isNotEmpty) {
      return parsed.message!;
    }
    if (parsed.fieldErrors.isNotEmpty) {
      return parsed.fieldErrors.values.join(' ');
    }
    if (error is DioException && error.message != null) {
      return error.message!;
    }
    return fallback;
  }

  @override
  void onClose() {
    for (final textController in textControllers.values) {
      textController.dispose();
    }
    super.onClose();
  }
}
