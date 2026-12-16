/// One monthly instance from GET /api/v1/monthly/status/`<schemeId>`
/// (level == "schemes" -> data[]).
class SavingsStatusInstance {
  final String userSavingsId;
  final String savingsId;
  final int? instanceNo;
  final String displayName;
  final String status;
  final String statusLabel;
  final DateTime? joinedAt;
  final DateTime? maturityDate;
  final num totalSavedAmount;
  final int paidCount;
  final int dueCount;
  final int missedCount;

  const SavingsStatusInstance({
    required this.userSavingsId,
    required this.savingsId,
    required this.instanceNo,
    required this.displayName,
    required this.status,
    required this.statusLabel,
    required this.joinedAt,
    required this.maturityDate,
    required this.totalSavedAmount,
    required this.paidCount,
    required this.dueCount,
    required this.missedCount,
  });

  factory SavingsStatusInstance.fromJson(Map<String, dynamic> json) {
    return SavingsStatusInstance(
      userSavingsId: (json['userSavingsId'] ?? '').toString(),
      savingsId: (json['savingsId'] ?? '').toString(),
      instanceNo: json['instanceNo'] is num
          ? (json['instanceNo'] as num).toInt()
          : int.tryParse('${json['instanceNo']}'),
      displayName: (json['displayName'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      statusLabel: (json['statusLabel'] ?? '').toString(),
      joinedAt: DateTime.tryParse('${json['joinedAt']}'),
      maturityDate: DateTime.tryParse('${json['maturityDate']}'),
      totalSavedAmount: (json['totalSavedAmount'] ?? 0) as num,
      paidCount: (json['paidCount'] ?? 0) as int,
      dueCount: (json['dueCount'] ?? 0) as int,
      missedCount: (json['missedCount'] ?? 0) as int,
    );
  }
}

/// One payment row from the "details" level (daily / anytime, or
/// monthly with ?savingsId=...).
class SavingsStatusRow {
  final String userSavingsId;
  final String scheme;
  final String month;
  final String status;
  final String message;
  final String date;
  final num amount;

  const SavingsStatusRow({
    required this.userSavingsId,
    required this.scheme,
    required this.month,
    required this.status,
    required this.message,
    required this.date,
    required this.amount,
  });

  factory SavingsStatusRow.fromJson(Map<String, dynamic> json) {
    return SavingsStatusRow(
      userSavingsId: (json['userSavingsId'] ?? '').toString(),
      scheme: (json['scheme'] ?? '').toString(),
      month: (json['month'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      message: (json['message'] ?? '').toString(),
      date: (json['date'] ?? '').toString(),
      amount: (json['amount'] ?? 0) as num,
    );
  }
}

/// Response of GET /api/v1/monthly/status/`<schemeId>`.
///
/// level == "schemes"  -> monthly: [data] holds one entry per
///                        "Monthly Scheme N" instance.
/// level == "details"  -> daily / anytime (or monthly + savingsId):
///                        payment [rows] + paid/due/missed counts.
class SavingsStatusData {
  final String level;
  final String schemeName;
  final String schemeType;
  final int schemeCount;
  final List<SavingsStatusInstance> instances;

  // details-level fields
  final String userSavingsId;
  final String savingsId;
  final int? instanceNo;
  final String displayName;
  final String status;
  final String statusLabel;
  final int paidCount;
  final int dueCount;
  final int missedCount;
  final List<SavingsStatusRow> rows;

  const SavingsStatusData({
    required this.level,
    required this.schemeName,
    required this.schemeType,
    required this.schemeCount,
    required this.instances,
    required this.userSavingsId,
    required this.savingsId,
    required this.instanceNo,
    required this.displayName,
    required this.status,
    required this.statusLabel,
    required this.paidCount,
    required this.dueCount,
    required this.missedCount,
    required this.rows,
  });

  bool get isSchemesLevel => level == 'schemes';

  factory SavingsStatusData.fromJson(Map<String, dynamic> json) {
    final List data = (json['data'] as List?) ?? const [];
    final List rows = (json['rows'] as List?) ?? const [];
    return SavingsStatusData(
      level: (json['level'] ?? '').toString(),
      schemeName: (json['schemeName'] ?? '').toString(),
      schemeType: (json['schemeType'] ?? '').toString(),
      schemeCount: (json['schemeCount'] ?? 0) as int,
      instances: data
          .whereType<Map<String, dynamic>>()
          .map(SavingsStatusInstance.fromJson)
          .toList(),
      userSavingsId: (json['userSavingsId'] ?? '').toString(),
      savingsId: (json['savingsId'] ?? '').toString(),
      instanceNo: json['instanceNo'] is num
          ? (json['instanceNo'] as num).toInt()
          : int.tryParse('${json['instanceNo']}'),
      displayName: (json['displayName'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      statusLabel: (json['statusLabel'] ?? '').toString(),
      paidCount: (json['paidCount'] ?? 0) as int,
      dueCount: (json['dueCount'] ?? 0) as int,
      missedCount: (json['missedCount'] ?? 0) as int,
      rows: rows
          .whereType<Map<String, dynamic>>()
          .map(SavingsStatusRow.fromJson)
          .toList(),
    );
  }
}
