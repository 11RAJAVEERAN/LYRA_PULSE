class EmployeeProfileModel {
  final int id;
  final Map<String, dynamic> data;

  const EmployeeProfileModel({
    required this.id,
    required this.data,
  });

  factory EmployeeProfileModel.fromJson(Map<String, dynamic> json) {
    final id =
        json['id'] is int ? json['id'] as int : int.tryParse('${json['id']}');
    if (id == null || id <= 0) {
      throw const FormatException(
        'The employee profile response did not contain a valid ID.',
      );
    }
    return EmployeeProfileModel(
      id: id,
      data: Map<String, dynamic>.from(json),
    );
  }
}
