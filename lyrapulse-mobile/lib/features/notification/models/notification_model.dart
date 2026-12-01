
class NotificationModel {
  final String? messageId;
  final String title;
  final String body;
  final DateTime receivedAt;
  final Map<String, dynamic> data;
  bool isRead;

  NotificationModel({
    this.messageId,
    required this.title,
    required this.body,
    required this.receivedAt,
    this.data = const {},
    this.isRead = false,
  });

  Map<String, dynamic> toJson() {
    return {
      'messageId': messageId,
      'title': title,
      'body': body,
      'receivedAt': receivedAt.toIso8601String(),
      'data': data,
      'isRead': isRead,
    };
  }

  factory NotificationModel.fromJson(Map<String, dynamic> json) {
    final rawDate = json['receivedAt'];
    final rawData = json['data'];

    return NotificationModel(
      messageId: json['messageId']?.toString(),
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
      receivedAt: DateTime.tryParse(
            rawDate?.toString() ?? '',
          ) ??
          DateTime.now(),
      data: rawData is Map
          ? Map<String, dynamic>.from(rawData)
          : <String, dynamic>{},
      isRead: json['isRead'] == true,
    );
  }
}
