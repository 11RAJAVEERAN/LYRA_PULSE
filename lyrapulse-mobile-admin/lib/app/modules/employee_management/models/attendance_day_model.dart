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

  int? get workingSeconds => _asInt(raw['working_seconds']);
  int? get creditedWorkingSeconds => _asInt(raw['credited_working_seconds']);
  bool get hasCheckIn =>
      _parseDateTime(checkIn) != null ||
      sessions.any(
        (session) =>
            _parseDateTime(session['check_in_at'] ?? session['check_in']) !=
            null,
      );
  bool get hasOpenSession {
    final daySessions = sessions;
    if (daySessions.isNotEmpty) {
      return daySessions.any((session) {
        final checkIn = _asText(session['check_in_at'] ?? session['check_in']);
        final checkOut =
            _asText(session['check_out_at'] ?? session['check_out']);
        return checkIn != null && checkOut == null;
      });
    }
    return _asText(raw['check_in_at'] ?? raw['check_in']) != null &&
        _asText(raw['check_out_at'] ?? raw['check_out']) == null;
  }

  int? get completedWorkingSeconds {
    if (hasOpenSession) return null;
    final total = workingSeconds;
    if (total != null) return total < 0 ? null : total;

    final daySessions = sessions;
    if (daySessions.isNotEmpty) {
      var seconds = 0;
      for (final session in daySessions) {
        final sessionSeconds = _asInt(session['working_seconds']);
        if (sessionSeconds != null) {
          if (sessionSeconds < 0) return null;
          seconds += sessionSeconds;
          continue;
        }
        final checkIn = _parseDateTime(
          session['check_in_at'] ?? session['check_in'],
        );
        final checkOut = _parseDateTime(
          session['check_out_at'] ?? session['check_out'],
        );
        if (checkIn == null || checkOut == null || checkOut.isBefore(checkIn)) {
          return null;
        }
        seconds += checkOut.difference(checkIn).inSeconds;
      }
      return seconds;
    }

    final checkIn = _parseDateTime(
      raw['check_in_at'] ?? raw['check_in'] ?? raw['first_punch_at'],
    );
    final checkOut = _parseDateTime(
      raw['check_out_at'] ?? raw['check_out'] ?? raw['last_punch_at'],
    );
    if (checkIn == null || checkOut == null || checkOut.isBefore(checkIn)) {
      return null;
    }
    return checkOut.difference(checkIn).inSeconds;
  }

  int? observedWorkingSecondsAt(DateTime instant) {
    if (!hasOpenSession) return completedWorkingSeconds;
    final daySessions = sessions;
    if (daySessions.isEmpty) {
      final checkIn = _parseDateTime(raw['check_in_at'] ?? raw['check_in']);
      if (checkIn == null || instant.isBefore(checkIn)) return null;
      return instant.difference(checkIn).inSeconds;
    }
    var seconds = 0;
    for (final session in daySessions) {
      final checkIn = _parseDateTime(
        session['check_in_at'] ?? session['check_in'],
      );
      final checkOut = _parseDateTime(
        session['check_out_at'] ?? session['check_out'],
      );
      if (checkOut == null) {
        if (checkIn == null || instant.isBefore(checkIn)) return null;
        seconds += instant.difference(checkIn).inSeconds;
        continue;
      }
      if (checkIn == null || checkOut.isBefore(checkIn)) return null;
      final sessionSeconds = _asInt(session['working_seconds']);
      if (sessionSeconds != null && sessionSeconds < 0) return null;
      seconds += sessionSeconds ?? checkOut.difference(checkIn).inSeconds;
    }
    return seconds;
  }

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
    final status = json['status'] ??
        json['classification_display'] ??
        json['classification'] ??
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
