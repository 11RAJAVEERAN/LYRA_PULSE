class AttendanceDayModel {
  const AttendanceDayModel({
    required this.date,
    required this.status,
    this.checkIn,
    this.checkOut,
    this.raw = const {},
  });

  final DateTime date;
  final String status;
  final String? checkIn;
  final String? checkOut;
  final Map<String, dynamic> raw;

  Map<String, dynamic>? get calculation {
    final value = raw['calculation'];
    return value is Map ? Map<String, dynamic>.from(value) : null;
  }

  int? get workingSeconds => _asInt(raw['working_seconds']);
  int? get creditedWorkingSeconds => _asInt(raw['credited_working_seconds']);
  int? get scheduledWorkingSeconds {
    final minutes = _asInt(calculation?['scheduled_net_work_minutes']);
    return minutes == null ? null : minutes * 60;
  }

  bool get isLate => calculation?['is_late'] == true;
  bool get hasMissingPunch => calculation?['is_missing_punch'] == true;

  bool hasCalculationReason(String reason) {
    final reasons = calculation?['review_reasons'];
    return reasons is List && reasons.any((value) => value == reason);
  }

  bool get hasCheckIn =>
      _parseDateTime(checkIn) != null ||
      sessions.any(
        (session) =>
            _parseDateTime(session['check_in_at'] ?? session['check_in']) !=
            null,
      );
  int? get breakSeconds => _asInt(raw['break_seconds']);
  String? get workingHoursDisplay => _asText(raw['working_hours_display']);
  String? get breakHoursDisplay => _asText(raw['break_hours_display']);
  String? get classificationDisplay => _asText(raw['classification_display']);
  bool get editable => raw['editable'] == true;

  List<Map<String, dynamic>> get sessions {
    final value = raw['sessions'];
    if (value is! List) return const [];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  factory AttendanceDayModel.fromJson(Map<String, dynamic> json) {
    final dateValue = json['date'] ??
        json['attendance_date'] ??
        json['work_date'] ??
        json['day'];
    final parsed = _parseDate(dateValue);
    if (parsed == null) {
      throw const FormatException('Attendance record has no valid date.');
    }

    final sessions = json['sessions'];
    Map? latestSession;
    if (sessions is List) {
      for (final session in sessions.reversed) {
        if (session is Map) {
          latestSession = session;
          break;
        }
      }
    }

    final checkIn = _firstText(json, const [
          'first_punch_at',
          'check_in_at',
          'check_in',
          'check_in_time',
          'in_time',
        ]) ??
        (latestSession == null
            ? null
            : _firstText(Map<String, dynamic>.from(latestSession), const [
                'check_in_at',
                'check_in',
                'in_time',
              ]));
    final checkOut = _firstText(json, const [
          'last_punch_at',
          'check_out_at',
          'check_out',
          'check_out_time',
          'out_time',
        ]) ??
        (latestSession == null
            ? null
            : _firstText(Map<String, dynamic>.from(latestSession), const [
                'check_out_at',
                'check_out',
                'out_time',
              ]));
    final calculation = json['calculation'];
    final calculatedStatus =
        calculation is Map ? calculation['primary_status'] : null;
    final status = calculatedStatus ??
        json['classification'] ??
        json['status'] ??
        json['classification_display'] ??
        json['attendance_status'] ??
        json['day_status'];
    return AttendanceDayModel(
      date: parsed,
      status: status == null
          ? ''
          : '$status'.toLowerCase().replaceAll('_', ' ').trim(),
      checkIn: checkIn,
      checkOut: checkOut,
      raw: Map<String, dynamic>.from(json),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    final text = '$value';
    final datePart = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(text);
    if (datePart != null) {
      final year = int.parse(datePart.group(1)!);
      final month = int.parse(datePart.group(2)!);
      final day = int.parse(datePart.group(3)!);
      final result = DateTime(year, month, day);
      if (result.year == year && result.month == month && result.day == day) {
        return result;
      }
      return null;
    }
    return DateTime.tryParse(text)?.toLocal();
  }

  static String? _firstText(Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      final value = json[key];
      if (value != null && '$value'.trim().isNotEmpty) return '$value';
    }
    return null;
  }

  static int? _asInt(dynamic value) {
    if (value is num) return value.toInt();
    return value == null ? null : int.tryParse('$value');
  }

  static DateTime? _parseDateTime(dynamic value) {
    if (value is Map) value = value['time'];
    if (value == null || '$value'.trim().isEmpty) return null;
    return DateTime.tryParse('$value')?.toLocal();
  }

  static String? _asText(dynamic value) =>
      value == null || '$value'.trim().isEmpty ? null : '$value';
}
