class EmployeeModel {
  const EmployeeModel({
    required this.id,
    required this.name,
    required this.employeeCode,
    required this.designation,
    required this.status,
    this.biometricEnrolled = false,
    this.initials = '',
    this.raw = const {},
  });

  final int id;
  final String name;
  final String employeeCode;
  final String designation;
  final String status;
  final bool biometricEnrolled;
  final String initials;
  final Map<String, dynamic> raw;

  factory EmployeeModel.fromJson(Map<String, dynamic> json) {
    final name = _string(json, [
      'full_name', 'name', 'employee_name', 'user_name'
    ], fallback: 'Employee');
    final code = _string(json, [
      'employee_id', 'employee_code', 'emp_code', 'code', 'id'
    ], fallback: '');
    final idValue = json['id'] ?? json['pk'] ?? json['employee_id'];
    final id = int.tryParse('$idValue') ?? 0;
    final designation = _string(json, [
      'designation_name', 'designation', 'job_title', 'role'
    ], fallback: '');
    final status = _string(json, [
      'status', 'employment_status', 'employee_status'
    ], fallback: 'Active');
    final bio = json['biometric_enrolled'] ??
        json['has_fingerprint'] ??
        json['fingerprint_enrolled'] ??
        json['is_biometric_registered'] ??
        false;

    return EmployeeModel(
      id: id,
      name: name,
      employeeCode: code,
      designation: designation,
      status: status,
      biometricEnrolled: bio == true || '$bio'.toLowerCase() == 'true',
      initials: _initials(name),
      raw: json,
    );
  }

  static String _string(
    Map<String, dynamic> json,
    List<String> keys, {
    required String fallback,
  }) {
    for (final key in keys) {
      final value = json[key];
      if (value != null && '$value'.trim().isNotEmpty) return '$value';
      if (value is Map) {
        final nested = value['name'] ?? value['title'] ?? value['label'];
        if (nested != null) return '$nested';
      }
    }
    return fallback;
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }
}
