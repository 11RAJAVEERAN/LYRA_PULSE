
class LeaveModel {
  final String id;
  final String leaveType;
  final DateTime startDate;
  final DateTime endDate;
  final String duration;
  final double totalDays;
  final String reason;
  final String status;
  final DateTime appliedDate;

  LeaveModel({
    required this.id,
    required this.leaveType,
    required this.startDate,
    required this.endDate,
    required this.duration,
    required this.totalDays,
    required this.reason,
    required this.status,
    required this.appliedDate,
  });

  LeaveModel copyWith({String? status}) {
    return LeaveModel(
      id: id,
      leaveType: leaveType,
      startDate: startDate,
      endDate: endDate,
      duration: duration,
      totalDays: totalDays,
      reason: reason,
      status: status ?? this.status,
      appliedDate: appliedDate,
    );
  }

  factory LeaveModel.fromJson(Map<String, dynamic> json) {
    return LeaveModel(
      id: json['id'].toString(),
      leaveType: json['leave_type'] ?? json['leaveType'] ?? '',
      startDate: DateTime.parse((json['start_date'] ?? json['startDate']).toString()),
      endDate: DateTime.parse((json['end_date'] ?? json['endDate']).toString()),
      duration: (json['duration'] == 'HALF_DAY' || json['duration'] == 'Half Day') ? 'Half Day' : 'Full Day',
      // DRF serializes DecimalField values as strings by default (for example "1.0").
      totalDays: double.tryParse(
            (json['total_days'] ?? json['totalDays'] ?? 1).toString(),
          ) ??
          1.0,
      reason: json['reason'] ?? '',
      status: _displayStatus(json['status'] ?? 'PENDING'),
      appliedDate: DateTime.parse((json['applied_at'] ?? json['appliedDate']).toString()),
    );
  }

  static String _displayStatus(dynamic value) {
    switch (value.toString().toUpperCase()) {
      case 'APPROVED': return 'Approved';
      case 'REJECTED': return 'Rejected';
      case 'WITHDRAWN': return 'Withdrawn';
      default: return 'Pending';
    }
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'leaveType': leaveType,
      'startDate': startDate.toIso8601String(),
      'endDate': endDate.toIso8601String(),
      'duration': duration,
      'totalDays': totalDays,
      'reason': reason,
      'status': status,
      'appliedDate': appliedDate.toIso8601String(),
    };
  }
}
