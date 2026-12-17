// ─────────────────────────────────────────────────────────────
//  savings_common_models.dart
//  Shared pieces of the hierarchical savings GET APIs:
//    GET /savings/summary|overview|passbook|history
//  Every one of them returns `joinTabs` (counts per join number,
//  shown BEFORE any filter is applied) and, on the "instances"
//  level, splits rows into `currentCycle` + `history`.
// ─────────────────────────────────────────────────────────────

/// One chip of `joinTabs`: { joinNo, joinLabel, count }.
/// joinNo == 0 means "All".
class SavingsJoinTab {
  final int joinNo;
  final String joinLabel;
  final int count;

  const SavingsJoinTab({
    required this.joinNo,
    required this.joinLabel,
    required this.count,
  });

  factory SavingsJoinTab.fromJson(Map<String, dynamic> json) {
    num toNum(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);
    return SavingsJoinTab(
      joinNo: toNum(json['joinNo']).toInt(),
      joinLabel: (json['joinLabel'] ?? json['label'] ?? '').toString(),
      count: toNum(json['count']).toInt(),
    );
  }

  /// Parses the `joinTabs` array of a savings response.
  static List<SavingsJoinTab> listFrom(dynamic raw) {
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => SavingsJoinTab.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }
}

/// `claimInfo` object returned when a scheme was closed/claimed early.
class SavingsClaimInfo {
  final String closeType; // e.g. "early"
  final String reason; // e.g. "not_interested"
  final double claimedGrams;
  final double bonusGrams;
  final double claimedAmount;
  final DateTime? claimedAt;

  const SavingsClaimInfo({
    required this.closeType,
    required this.reason,
    required this.claimedGrams,
    required this.bonusGrams,
    required this.claimedAmount,
    required this.claimedAt,
  });

  factory SavingsClaimInfo.fromJson(Map<String, dynamic> json) {
    num toNum(dynamic v) => v is num ? v : (num.tryParse('$v') ?? 0);
    return SavingsClaimInfo(
      closeType: (json['closeType'] ?? '').toString(),
      reason: (json['reason'] ?? '').toString(),
      claimedGrams: toNum(json['claimedGrams']).toDouble(),
      bonusGrams: toNum(json['bonusGrams']).toDouble(),
      claimedAmount: toNum(json['claimedAmount']).toDouble(),
      claimedAt: DateTime.tryParse('${json['claimedAt']}'),
    );
  }

  static SavingsClaimInfo? maybeFrom(dynamic raw) {
    if (raw is! Map) return null;
    return SavingsClaimInfo.fromJson(Map<String, dynamic>.from(raw));
  }
}
