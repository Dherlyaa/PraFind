class ReportNotification {
  final String id;
  final String reportId;
  final String reportTitle;
  final String reportType;
  final String location;
  final DateTime createdAt;
  final bool isRead;

  const ReportNotification({
    required this.id,
    required this.reportId,
    required this.reportTitle,
    required this.reportType,
    required this.location,
    required this.createdAt,
    this.isRead = false,
  });

  ReportNotification copyWith({bool? isRead}) => ReportNotification(
    id: id,
    reportId: reportId,
    reportTitle: reportTitle,
    reportType: reportType,
    location: location,
    createdAt: createdAt,
    isRead: isRead ?? this.isRead,
  );

  factory ReportNotification.fromJson(Map<String, dynamic> json) =>
      ReportNotification(
        id: (json['id'] ?? '').toString(),
        reportId: (json['reportId'] ?? '').toString(),
        reportTitle: (json['reportTitle'] ?? '').toString(),
        reportType: (json['reportType'] ?? 'LOST').toString(),
        location: (json['location'] ?? '').toString(),
        createdAt:
            DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
            DateTime.now(),
        isRead: json['isRead'] == true,
      );

  Map<String, dynamic> toJson() => {
    'id': id,
    'reportId': reportId,
    'reportTitle': reportTitle,
    'reportType': reportType,
    'location': location,
    'createdAt': createdAt.toIso8601String(),
    'isRead': isRead,
  };
}
