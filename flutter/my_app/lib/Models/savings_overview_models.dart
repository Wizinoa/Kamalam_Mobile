import 'package:my_app/Models/savings_common_models.dart';

/// Whole response of GET /api/v1/savings/overview.
///   no params          -> level "types"     (schemeType totals)
///   ?schemeType=...    -> level "schemes"   (scheme products)
///   &schemeId=...      -> level "instances" (enrollments; `data` plus
///                         `currentCycle` / `history` splits)
/// Optional filters on every level: join=1|2, status=active|...,
/// assetType=gold|silver. `joinTabs` always carries the unfiltered
/// per-join counts.
class SavingsOverviewResponse {
  final String level;
  final List<SavingsJoinTab> joinTabs;

  /// level "types"
  final List<SavingsOverviewType> types;

  /// level "schemes"
  final List<SavingsOverviewScheme> schemes;

  /// level "instances" — every row in `data`.
  final List<SavingsOverviewInstance> instances;

  /// level "instances" — subset of [instances] with isCurrentCycle.
  final List<SavingsOverviewInstance> currentCycle;

  /// level "instances" — previous cycles / closed records.
  final List<SavingsOverviewInstance> history;

  const SavingsOverviewResponse({
    required this.level,
    required this.joinTabs,
    required this.types,
    required this.schemes,
    required this.instances,
    required this.currentCycle,
    required this.history,
  });

  factory SavingsOverviewResponse.fromJson(Map<String, dynamic> json) {
    final level = (json['level'] ?? '').toString().toLowerCase();
    final data = (json['data'] as List<dynamic>? ?? []);

    List<SavingsOverviewInstance> parseInstances(dynamic raw) =>
        (raw as List<dynamic>? ?? [])
            .whereType<Map<String, dynamic>>()
            .map(SavingsOverviewInstance.fromJson)
            .toList();

    final all = level == 'instances'
        ? data
              .whereType<Map<String, dynamic>>()
              .map(SavingsOverviewInstance.fromJson)
              .toList()
        : const <SavingsOverviewInstance>[];

    // The backend may omit currentCycle/history — derive them from
    // isCurrentCycle so callers always get a usable split.
    var current = parseInstances(json['currentCycle']);
    var history = parseInstances(json['history']);
    if (level == 'instances' && current.isEmpty && history.isEmpty) {
      current = all.where((e) => e.isCurrentCycle).toList();
      history = all.where((e) => !e.isCurrentCycle).toList();
    }

    return SavingsOverviewResponse(
      level: level,
      joinTabs: SavingsJoinTab.listFrom(json['joinTabs']),
      types: level == 'types'
          ? data
                .whereType<Map<String, dynamic>>()
                .map(SavingsOverviewType.fromJson)
                .toList()
          : const [],
      schemes: level == 'schemes'
          ? data
                .whereType<Map<String, dynamic>>()
                .map(SavingsOverviewScheme.fromJson)
                .toList()
          : const [],
      instances: all,
      currentCycle: current,
      history: history,
    );
  }
}

/// Level "types" row: totals per schemeType.
class SavingsOverviewType {
  final String schemeType;
  final String schemeTypeLabel;
  final int schemeCount;
  final double totalSavedAmount;
  final double totalGold;

  const SavingsOverviewType({
    required this.schemeType,
    required this.schemeTypeLabel,
    required this.schemeCount,
    required this.totalSavedAmount,
    required this.totalGold,
  });

  factory SavingsOverviewType.fromJson(Map<String, dynamic> json) {
    num toNum(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);
    return SavingsOverviewType(
      schemeType: (json['schemeType'] ?? '').toString().toLowerCase(),
      schemeTypeLabel: (json['schemeTypeLabel'] ?? '').toString(),
      schemeCount: toNum(json['schemeCount']).toInt(),
      totalSavedAmount: toNum(json['totalSavedAmount']).toDouble(),
      totalGold: toNum(json['totalGold']).toDouble(),
    );
  }
}

/// Scheme product row from GET /api/v1/savings/overview?schemeType=...
/// (level "schemes"). Instances come from the flat /savings/summary list,
/// filtered by schemeObjectId — the overview "instances" level is not
/// needed for the dashboard cards.
class SavingsOverviewScheme {
  final String schemeId; // scheme Mongo _id
  final String schemeCode; // e.g. SCH-2026-0021
  final String schemeName; // product name, e.g. "Monthly Scheme"
  final String assetType;
  final String purity;
  final int durationMonths;
  final int schemeCount;
  final double totalSavedAmount;
  final double totalGold;

  const SavingsOverviewScheme({
    required this.schemeId,
    required this.schemeCode,
    required this.schemeName,
    required this.assetType,
    required this.purity,
    required this.durationMonths,
    required this.schemeCount,
    required this.totalSavedAmount,
    required this.totalGold,
  });

  factory SavingsOverviewScheme.fromJson(Map<String, dynamic> json) {
    num toNum(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);

    return SavingsOverviewScheme(
      schemeId: (json['schemeId'] ?? '').toString(),
      schemeCode: (json['schemeCode'] ?? '').toString(),
      schemeName: (json['schemeName'] ?? '').toString(),
      assetType: (json['assetType'] ?? '').toString(),
      purity: (json['purity'] ?? '').toString(),
      durationMonths: toNum(json['durationMonths']).toInt(),
      schemeCount: toNum(json['schemeCount']).toInt(),
      totalSavedAmount: toNum(json['totalSavedAmount']).toDouble(),
      totalGold: toNum(json['totalGold']).toDouble(),
    );
  }
}

/// One savings instance row from
/// GET /api/v1/savings/overview?schemeType=...&schemeId=...
/// (level "instances") — e.g. "Monthly Scheme 1", "Monthly Scheme 2".
class SavingsOverviewInstance {
  final String userSavingsObjectId; // UserSavings Mongo _id
  final String savingsId; // e.g. SAV000008
  final int instanceNo;
  final String schemeName; // e.g. "Monthly Scheme 1"
  final String status;
  final String statusLabel;
  final double totalSavedAmount;
  final double totalGold;
  final DateTime? joinedAt;
  final DateTime? maturityDate;
  final int remainingMonths;
  final bool canDeposit;
  final bool paidThisMonth;
  final bool canPayThisMonth;
  final String claimMessage;

  // ── join / cycle fields (new savings API) ──
  final int joinNo;
  final String joinLabel;
  final int cycleNo;
  final String cycleLabel;
  final bool isCurrentCycle;

  const SavingsOverviewInstance({
    required this.userSavingsObjectId,
    required this.savingsId,
    required this.instanceNo,
    required this.schemeName,
    required this.status,
    required this.statusLabel,
    required this.totalSavedAmount,
    required this.totalGold,
    required this.joinedAt,
    required this.maturityDate,
    required this.remainingMonths,
    required this.canDeposit,
    required this.paidThisMonth,
    required this.canPayThisMonth,
    required this.claimMessage,
    this.joinNo = 0,
    this.joinLabel = '',
    this.cycleNo = 0,
    this.cycleLabel = '',
    this.isCurrentCycle = true,
  });

  factory SavingsOverviewInstance.fromJson(Map<String, dynamic> json) {
    num toNum(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);
    int toInt(dynamic v) => toNum(v).toInt();
    bool toBool(dynamic v) => v == true;
    DateTime? toDate(dynamic v) {
      if (v == null) return null;
      return DateTime.tryParse('$v')?.toLocal();
    }

    return SavingsOverviewInstance(
      userSavingsObjectId: (json['userSavingsObjectId'] ?? '').toString(),
      savingsId: (json['savingsId'] ?? '').toString(),
      instanceNo: toInt(json['instanceNo']),
      schemeName: (json['schemeName'] ?? '').toString(),
      status: (json['status'] ?? '').toString(),
      statusLabel: (json['statusLabel'] ?? '').toString(),
      totalSavedAmount: toNum(json['totalSavedAmount']).toDouble(),
      totalGold: toNum(json['totalGold'] ?? json['totalGoldSaved'])
          .toDouble(),
      joinedAt: toDate(json['joinedAt'] ?? json['startDate']),
      maturityDate: toDate(json['maturityDate']),
      remainingMonths: toInt(json['remainingMonths']),
      canDeposit: toBool(json['canDeposit']),
      paidThisMonth: toBool(json['paidThisMonth']),
      canPayThisMonth: toBool(json['canPayThisMonth']),
      claimMessage: (json['claimMessage'] ?? '').toString(),
      joinNo: toInt(json['joinNo']),
      joinLabel: (json['joinLabel'] ?? '').toString(),
      cycleNo: toInt(json['cycleNo']),
      cycleLabel: (json['cycleLabel'] ?? json['joinLabel'] ?? '')
          .toString(),
      isCurrentCycle: json['isCurrentCycle'] != false,
    );
  }
}
