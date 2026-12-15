import 'package:intl/intl.dart';

enum ApprovalType {
  all,
  leave,
  attendance,
  loginRegularization,
  rewards,
  leaveBalance,
}

extension ApprovalTypeX on ApprovalType {
  String get label {
    switch (this) {
      case ApprovalType.all:
        return 'All';
      case ApprovalType.leave:
        return 'Leave';
      case ApprovalType.attendance:
        return 'Attendance';
      case ApprovalType.loginRegularization:
        return 'Login Regularization';
      case ApprovalType.rewards:
        return 'Rewards';
      case ApprovalType.leaveBalance:
        return 'Leave Balance';
    }
  }

  /// Backend-la ippothaiku Leave approvals API mattum thaan irukku.
  bool get hasApi => this == ApprovalType.all || this == ApprovalType.leave;
}

enum ApprovalStatus { pending, approved, rejected }

extension ApprovalStatusX on ApprovalStatus {
  String get label {
    switch (this) {
      case ApprovalStatus.pending:
        return 'Pending';
      case ApprovalStatus.approved:
        return 'Approved';
      case ApprovalStatus.rejected:
        return 'Rejected';
    }
  }

  String get apiValue => name.toUpperCase();
}

class ApprovalItem {
  final int id;
  final ApprovalType type;
  final ApprovalStatus status;
  final String employeeName;
  final String employeeCode;
  final String title;
  final DateTime? fromDate;
  final DateTime? toDate;
  final DateTime? appliedOn;
  final double? days;
  final String reason;

  const ApprovalItem({
    required this.id,
    required this.type,
    required this.status,
    required this.employeeName,
    required this.employeeCode,
    required this.title,
    this.fromDate,
    this.toDate,
    this.appliedOn,
    this.days,
    this.reason = '',
  });

  static String _requiredString(Map<String, dynamic> json, String key) {
    final value = json[key];
    if (value is! String || value.trim().isEmpty) {
      throw FormatException('Missing or invalid $key field.');
    }
    return value;
  }

  static int _requiredId(dynamic value) {
    final id = value is int ? value : int.tryParse('$value');
    if (id == null || id <= 0) {
      throw const FormatException('Missing or invalid id field.');
    }
    return id;
  }

  static DateTime _requiredDate(Map<String, dynamic> json, String key) {
    final value = json[key];
    final date = value is String ? DateTime.tryParse(value) : null;
    if (date == null) throw FormatException('Missing or invalid $key field.');
    return date;
  }

  static double _requiredDays(dynamic value) {
    final days = value is num ? value.toDouble() : double.tryParse('$value');
    if (days == null || days < 0) {
      throw const FormatException('Missing or invalid total_days field.');
    }
    return days;
  }

  static ApprovalStatus _requiredStatus(dynamic value) {
    if (value is! String) {
      throw const FormatException('Missing or invalid status field.');
    }
    switch (value.toUpperCase()) {
      case 'PENDING':
        return ApprovalStatus.pending;
      case 'APPROVED':
        return ApprovalStatus.approved;
      case 'REJECTED':
        return ApprovalStatus.rejected;
      default:
        throw const FormatException('Unsupported leave approval status.');
    }
  }

  factory ApprovalItem.fromLeaveJson(Map<String, dynamic> json) {
    final fromDate = _requiredDate(json, 'start_date');
    final toDate = _requiredDate(json, 'end_date');
    if (toDate.isBefore(fromDate)) {
      throw const FormatException(
          'The leave end date is before its start date.');
    }

    return ApprovalItem(
      id: _requiredId(json['id']),
      type: ApprovalType.leave,
      status: _requiredStatus(json['status']),
      employeeName: _requiredString(json, 'employee_name'),
      employeeCode: _requiredString(json, 'employee_code'),
      title: _requiredString(json, 'leave_type'),
      fromDate: fromDate,
      toDate: toDate,
      appliedOn: _requiredDate(json, 'applied_at'),
      days: _requiredDays(json['total_days']),
      reason: json['reason'] is String
          ? json['reason'] as String
          : throw const FormatException('Missing or invalid reason field.'),
    );
  }

  String get initials {
    final parts = employeeName.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return (parts.first[0] + parts.last[0]).toUpperCase();
  }

  String get dateLabel {
    final f = DateFormat('d MMM');
    if (fromDate == null) return '-';
    if (toDate == null || toDate == fromDate) return f.format(fromDate!);
    return '${f.format(fromDate!)} - ${f.format(toDate!)}';
  }

  String get daysLabel {
    if (days == null) return '';
    final d = days!;
    final txt = d == d.roundToDouble() ? d.toInt().toString() : d.toString();
    return '$txt ${d == 1 ? 'day' : 'days'}';
  }

  String get submittedOnLabel {
    if (appliedOn == null) return '-';
    return DateFormat('d MMM yyyy').format(appliedOn!);
  }
}
