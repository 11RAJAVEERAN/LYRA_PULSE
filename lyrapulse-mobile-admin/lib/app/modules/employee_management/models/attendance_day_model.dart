class AttendanceDayModel {
  const AttendanceDayModel({required this.date, required this.status});

  final DateTime date;
  final String status;

  factory AttendanceDayModel.fromJson(Map<String, dynamic> json) {
    final dateValue = json['date'] ??
        json['attendance_date'] ??
        json['work_date'] ??
        json['day'];
    final parsed = DateTime.tryParse('$dateValue');
    final status = json['status'] ??
        json['attendance_status'] ??
        json['day_status'] ??
        'unknown';
    return AttendanceDayModel(
      date: parsed ?? DateTime(2000),
      status: '$status'.toString().toLowerCase().replaceAll('_', ' '),
    );
  }
}
