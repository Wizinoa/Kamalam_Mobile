import 'package:flutter/material.dart';
import 'package:my_app/Api/savings_history_api.dart';
import 'package:my_app/Models/savings_common_models.dart';
import 'package:my_app/Models/savings_history_drilldown_models.dart';
import 'package:my_app/Utils/passbook_invoice.dart';
import 'package:intl/intl.dart';

/// Savings History backed by the hierarchical savings history API:
///   GET /savings/history                        -> types
///   GET /savings/history?schemeType=...         -> schemes
///   GET /savings/history?schemeType=...&schemeId=... -> instances
/// Transactions are embedded inside each instance.
///
/// Flow (same for Daily / Monthly / Anytime):
///   tab (Daily / Monthly / Anytime)
///     -> scheme NAME buttons   (e.g. "Monthly Scheme", "Monthly Testing")
///       -> instance chips      (e.g. "Monthly Scheme 1", "Monthly Scheme 2")
///         -> transactions of the selected instance
class SavingsHistory extends StatefulWidget {
  const SavingsHistory({super.key});

  @override
  State<SavingsHistory> createState() => _SavingsHistoryState();
}

/// A scheme product plus the schemeType it was fetched with
/// (the "schemes" level response does not repeat schemeType).
class _SchemeEntry {
  final HistoryScheme scheme;
  final String schemeType; // 'daily' | 'monthly' | 'anytime'

  const _SchemeEntry({required this.scheme, required this.schemeType});
}

class _SavingsHistoryState extends State<SavingsHistory> {
  int _currentIndex = 0; // 0 = Gold, 1 = Silver
  int _frequencyIndex = 0; // 0 = Daily, 1 = Monthly, 2 = Anytime

  final List<String> _assetTypes = ['gold', 'silver'];
  final List<String> _assetLabels = ['Gold', 'Silver'];
  final List<String> _frequencyLabels = ['Daily', 'Monthly', 'Anytime'];
  static const List<String> _frequencyTypes = ['daily', 'monthly', 'anytime'];

  // ── colours ──
  static const Color _maroonMid = Color(0xFF2A0912);
  static const Color _maroonVivid = Color(0xFFE1094A);

  // ── Level "schemes": all scheme products (both metals, all types) ──
  List<_SchemeEntry> _allSchemes = [];
  bool _schemesLoading = true;

  // ── Level "instances": enrollments of the selected scheme ──
  List<HistoryInstance> _instances = [];

  /// Latest-cycle rows (isCurrentCycle) — main chips.
  List<HistoryInstance> _currentCycle = [];

  /// Previous cycles / closed records — "History" chips.
  List<HistoryInstance> _historyInstances = [];
  bool _instancesLoading = false;
  int _instanceIndex = 0;

  // ── Join filter ("1st time joined" / "2nd time joined" / ...) ──
  // MONTHLY only; defaults to the 1st join. Counts come from
  // `joinTabs` — always the UNFILTERED counts.
  List<SavingsJoinTab> _joinTabs = [];
  int? _selectedJoin = 1;

  // Index into _schemesForCurrentFilters (the tappable scheme buttons).
  int _schemeIndex = 0;

  // ============================================================
  // DATA LOADING  (schemes -> instances)
  // ============================================================

  @override
  void initState() {
    super.initState();
    _loadSchemes();
  }

  /// Fetches the "schemes" level for all three types once; the metal and
  /// frequency filters are applied client-side afterwards.
  Future<void> _loadSchemes() async {
    setState(() {
      _schemesLoading = true;
      _allSchemes = [];
      _instances = [];
      _currentCycle = [];
      _historyInstances = [];
      _schemeIndex = 0;
      _instanceIndex = 0;
    });

    // Join filter applies to MONTHLY instances only. Schemes are fetched
    // unfiltered; the latest join is applied client-side in _loadInstances.
    final results = await Future.wait([
      SavingsHistoryApi.getDrilldown(
        schemeType: 'daily',
      ),
      SavingsHistoryApi.getDrilldown(
        schemeType: 'monthly',
      ),
      SavingsHistoryApi.getDrilldown(
        schemeType: 'anytime',
      ),
      // joinTabs counts for monthly + selected metal (unfiltered counts).
      SavingsHistoryApi.getDrilldown(
        assetType: _assetTypes[_currentIndex],
        schemeType: 'monthly',
      ),
    ]);
    if (!mounted) return;

    final joinRes = results.length > 3 ? results[3] : null;
    if (joinRes != null && joinRes.joinTabs.isNotEmpty) {
      _joinTabs = joinRes.joinTabs;
    }
    _selectedJoin = _visibleJoinNo(_joinTabs);

    final entries = <_SchemeEntry>[];
    const types = ['daily', 'monthly', 'anytime'];
    // Only the first three calls are the per-type scheme lists —
    // results[3] is the monthly joinTabs lookup (also "schemes" level).
    for (var i = 0; i < types.length && i < results.length; i++) {
      final res = results[i];
      if (res == null || res.level != 'schemes') continue;
      for (final s in res.schemes) {
        entries.add(_SchemeEntry(scheme: s, schemeType: types[i]));
      }
    }

    setState(() {
      _schemesLoading = false;
      _allSchemes = entries;
      _schemeIndex = 0;
      _instanceIndex = 0;
      // Default to the first frequency that actually has data.
      for (var i = 0; i < _frequencyLabels.length; i++) {
        if (_countFor(i) > 0) {
          _frequencyIndex = i;
          break;
        }
      }
    });

    _loadInstances();
  }

  /// Schemes of the selected metal + frequency tab.
  List<_SchemeEntry> get _schemesForCurrentFilters {
    final metal = _assetTypes[_currentIndex];
    final type = _frequencyTypes[_frequencyIndex];
    return _allSchemes.where((e) {
      return e.scheme.assetType.toLowerCase() == metal &&
          e.schemeType == type;
    }).toList();
  }

  _SchemeEntry? get _selectedScheme {
    final schemes = _schemesForCurrentFilters;
    if (schemes.isEmpty) return null;
    final i = _schemeIndex.clamp(0, schemes.length - 1).toInt();
    return schemes[i];
  }

  HistoryInstance? get _selectedInstance {
    if (_instances.isEmpty) return null;
    final i = _instanceIndex.clamp(0, _instances.length - 1).toInt();
    return _instances[i];
  }

  /// Level "instances": enrollments (+ embedded transactions) of the
  /// selected scheme. Highest "Monthly Scheme N" first; rows without
  /// instanceNo keep API order at the end.
  Future<void> _loadInstances() async {
    final scheme = _selectedScheme;
    if (scheme == null) {
      if (mounted) {
        setState(() {
          _instancesLoading = false;
          _instances = [];
          _instanceIndex = 0;
        });
      }
      return;
    }

    setState(() {
      _instancesLoading = true;
      _instances = [];
      _currentCycle = [];
      _historyInstances = [];
      _instanceIndex = 0;
    });

    final res = await SavingsHistoryApi.getDrilldown(
      schemeType: scheme.schemeType,
      schemeId: scheme.scheme.schemeId,
    );
    if (!mounted) return;

    List<HistoryInstance> sortInstances(List<HistoryInstance> list) {
      final copy = List<HistoryInstance>.from(list);
      copy.sort((a, b) {
        final an = a.instanceNo ?? -(1 << 30);
        final bn = b.instanceNo ?? -(1 << 30);
        if (an != bn) return bn.compareTo(an);
        final ad = a.joinedAt;
        final bd = b.joinedAt;
        if (ad == null && bd == null) return 0;
        if (ad == null) return 1;
        if (bd == null) return -1;
        return bd.compareTo(ad);
      });
      return copy;
    }

    // Level "instances": `currentCycle` = latest enrollments,
    // `history` = previous cycles / closed records.
    final currentAll = sortInstances(res?.currentCycle ?? const []);
    final historyAll = sortInstances(res?.history ?? const []);

    // joinTabs are monthly-scoped — ignore other types' counts. Only the
    // latest join is displayed; earlier joins stay in the response but
    // are hidden here (not removed).
    final instanceTabs = (scheme.schemeType == 'monthly' &&
            res != null &&
            res.joinTabs.isNotEmpty)
        ? res.joinTabs
        : _joinTabs;
    final latestJoin = scheme.schemeType == 'monthly'
        ? _visibleJoinNo(instanceTabs)
        : null;

    List<HistoryInstance> onlyLatest(List<HistoryInstance> list) =>
        latestJoin == null
            ? list
            : list.where((e) => e.joinNo == latestJoin).toList();

    final current = onlyLatest(currentAll);
    final history = onlyLatest(historyAll);
    final instances = [...current, ...history];

    setState(() {
      _instancesLoading = false;
      _instances = instances;
      _currentCycle = current;
      _historyInstances = history;
      _instanceIndex = 0;
      if (scheme.schemeType == 'monthly') {
        if (res != null && res.joinTabs.isNotEmpty) {
          _joinTabs = res.joinTabs;
        }
        _selectedJoin = latestJoin;
      }
    });
  }

  /// Join filter chips ("All" / joinTabs from the API). Counts are
  /// always the UNFILTERED ones — the API computes them before the
  /// `join` filter is applied.
  void _selectJoin(int? joinNo) {
    if (_selectedJoin == joinNo) return;
    setState(() => _selectedJoin = joinNo);
    _loadSchemes();
  }

  /// Refreshes only the joinTabs counts for monthly + selected metal.
  Future<void> _refreshJoinTabs() async {
    final res = await SavingsHistoryApi.getDrilldown(
      assetType: _assetTypes[_currentIndex],
      schemeType: 'monthly',
    );
    if (!mounted || res == null || res.joinTabs.isEmpty) return;
    setState(() {
      _joinTabs = res.joinTabs;
      _selectedJoin = _visibleJoinNo(res.joinTabs);
    });
  }

  void _selectMetal(int index) {
    if (index == _currentIndex) return;
    setState(() {
      _currentIndex = index;
      _schemeIndex = 0;
      _instanceIndex = 0;
    });
    _refreshJoinTabs().whenComplete(() => _loadInstances());
  }

  void _selectFrequency(int index) {
    if (index == _frequencyIndex) return;
    setState(() {
      _frequencyIndex = index;
      _schemeIndex = 0;
      _instanceIndex = 0;
    });
    _loadInstances();
  }

  void _selectScheme(int index) {
    if (index == _schemeIndex) return;
    setState(() => _schemeIndex = index);
    _loadInstances();
  }

  void _selectInstance(int index) {
    if (index == _instanceIndex) return;
    setState(() => _instanceIndex = index);
  }

  // ============================================================
  // HELPERS
  // ============================================================

  String _formatDate(DateTime dt) =>
      DateFormat('dd MMM, hh:mm a').format(dt.toLocal());

  String _formatCurrency(double amount) => '₹${amount.toStringAsFixed(2)}';

  String _formatWeight(double g) => '+${g.toStringAsFixed(4)}g';

  /// Count shown on each frequency tab = number of schemes (enrollments)
  /// of that type for the selected metal.
  int _countFor(int freqIndex) {
    final metal = _assetTypes[_currentIndex];
    final type = _frequencyTypes[freqIndex];
    var count = 0;
    for (final e in _allSchemes) {
      if (e.scheme.assetType.toLowerCase() != metal) continue;
      if (e.schemeType != type) continue;
      count += e.scheme.schemeCount > 0 ? e.scheme.schemeCount : 1;
    }
    return count;
  }

  /// The join to display: the highest join number, but only when a
  /// 2nd-or-later join exists. A lone 1st join returns null so nothing
  /// is filtered and no chip is shown.
  int? _visibleJoinNo(List<SavingsJoinTab> tabs) {
    var latest = 0;
    for (final t in tabs) {
      if (t.joinNo > latest) latest = t.joinNo;
    }
    return latest > 1 ? latest : null;
  }

  // ============================================================
  // SUMMARY VALUES (current scope: instance > scheme > filtered schemes)
  // ============================================================

  double get _scopeSaved {
    final inst = _selectedInstance;
    if (inst != null) return inst.totalSavedAmount;
    final scheme = _selectedScheme;
    if (scheme != null) return scheme.scheme.totalSavedAmount;
    return _schemesForCurrentFilters.fold<double>(
      0,
      (sum, e) => sum + e.scheme.totalSavedAmount,
    );
  }

  double get _scopeGold {
    final inst = _selectedInstance;
    if (inst != null) return inst.totalGold;
    final scheme = _selectedScheme;
    if (scheme != null) return scheme.scheme.totalGold;
    return _schemesForCurrentFilters.fold<double>(
      0,
      (sum, e) => sum + e.scheme.totalGold,
    );
  }

  String get _scopePill {
    final inst = _selectedInstance;
    if (inst != null) {
      if (inst.schemeName.isNotEmpty) return inst.schemeName;
      return inst.instanceNo != null ? 'Scheme ${inst.instanceNo}' : 'Savings';
    }
    final schemes = _schemesForCurrentFilters;
    if (schemes.length == 1) return schemes.first.scheme.schemeName;
    return '${schemes.length} Schemes';
  }

  // ── trigger PDF for a transaction row ──
  Future<void> _downloadReceipt(
    BuildContext context,
    HistoryTransaction tx, {
    HistoryInstance? inst,
    _SchemeEntry? scheme,
  }) async {
    inst ??= _selectedInstance;
    scheme ??= _selectedScheme;
    final double metalValue = tx.amount / 1.03;
    final double gst = tx.amount - metalValue;
    final double ratePerGram =
        tx.goldRate ?? (tx.grams > 0 ? tx.amount / tx.grams : 0);

    await PassbookInvoice.generateReceipt(
      context: context,
      customerName: 'Customer',
      phone: '',
      metalType: _assetTypes[_currentIndex],
      weight: tx.grams,
      ratePerGram: ratePerGram,
      metalValue: metalValue,
      gst: gst,
      totalAmount: tx.amount,
      transactionId: tx.transactionId.isNotEmpty ? tx.transactionId : tx.id,
      paymentMethod: tx.paymentMethod,
      paymentStatus: 'success',
      createdAt: tx.createdAt ?? DateTime.now(),
      schemeName: inst?.schemeName ?? scheme?.scheme.schemeName ?? '',
      schemeId: scheme?.scheme.schemeCode ?? '',
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final schemes = _schemesForCurrentFilters;
    final hasNoData = _allSchemes.isEmpty;
    final currentLabel = _assetLabels[_currentIndex];

    return Scaffold(
      backgroundColor: const Color(0xFFF8F6F6),
      body: Column(
        children: [
          // ── HEADER ─────────────────────────────────────────────
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(16, 50, 16, 20),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [_maroonMid, _maroonVivid],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    height: 46,
                    width: 46,
                    decoration: const BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.white24,
                    ),
                    child: const Icon(Icons.arrow_back, color: Colors.white),
                  ),
                ),
                const SizedBox(width: 18),
                const Text(
                  'Savings History',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),

          // ── BODY ───────────────────────────────────────────────
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // ── GOLD / SILVER TAB ─────────────────────
                  _metalTabs(),

                  const SizedBox(height: 14),

                  // ── SUMMARY CARD ──────────────────────────
                  _summaryCard(currentLabel, hasNoData),

                  const SizedBox(height: 20),

                  // ── SECTION TITLE ─────────────────────────
                  Text(
                    '$currentLabel Savings History',
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                    ),
                  ),

                  const SizedBox(height: 10),

                  // ── DAILY / MONTHLY / ANYTIME TABS ────────
                  _frequencyTabs(),

                  const SizedBox(height: 10),

                  // ── JOIN FILTER — MONTHLY ONLY ──
                  // (joins exist per scheme cycle; only monthly is paid)
                  if (_frequencyTypes[_frequencyIndex] == 'monthly')
                    _joinTabsRow(),

                  const SizedBox(height: 10),

                  // ── SCHEME NAME BUTTONS (tap a scheme -> its data) ──
                  // Monthly tab: "Monthly Scheme", "Monthly Testing", ...
                  _schemeButtons(schemes),

                  const SizedBox(height: 8),

                  // ── INSTANCE CHIPS ("Monthly Scheme 1 / 2 / 3" ...) ──
                  _instanceChips(),

                  const SizedBox(height: 8),

                  // ── TRANSACTION LIST ──────────────────────
                  _transactionList(hasNoData, currentLabel),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── Gold / Silver segmented tab ─────────────────────────────
  Widget _metalTabs() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(30),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 5)],
      ),
      child: Row(
        children: List.generate(_assetLabels.length, (i) {
          final selected = i == _currentIndex;
          return Expanded(
            child: GestureDetector(
              onTap: () => _selectMetal(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                padding: const EdgeInsets.symmetric(vertical: 10),
                decoration: BoxDecoration(
                  gradient: selected
                      ? const LinearGradient(
                          colors: [_maroonMid, _maroonVivid],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : null,
                  borderRadius: BorderRadius.circular(26),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.monetization_on,
                      size: 16,
                      color: selected
                          ? (i == 0 ? Colors.amber : Colors.blueGrey.shade100)
                          : Colors.grey,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      _assetLabels[i],
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: selected ? Colors.white : Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ── Summary card (totals of the current scope) ──────────────
  Widget _summaryCard(String metalLabel, bool hasNoData) {
    final saved = hasNoData ? 0.0 : _scopeSaved;
    final gold = hasNoData ? 0.0 : _scopeGold;
    final pill = hasNoData ? '0.0%' : _scopePill;
    final title = '${_frequencyLabels[_frequencyIndex]} Saved Value';

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          colors: [_maroonMid, _maroonVivid],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: _summaryCardContent(
        title: title,
        accLabel: 'Total $metalLabel Accumulated',
        savedAmount: _formatCurrency(saved),
        accumulated: '${gold.toStringAsFixed(4)}g',
        percentage: pill,
      ),
    );
  }

  // ── Daily / Monthly / Anytime chips ─────────────────────────
  Widget _frequencyTabs() {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: List.generate(_frequencyLabels.length, (i) {
          final selected = i == _frequencyIndex;
          final count = _countFor(i);
          return GestureDetector(
            onTap: () => _selectFrequency(i),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.only(right: 10),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              decoration: BoxDecoration(
                color: selected ? _maroonVivid : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: selected ? _maroonVivid : Colors.grey.shade300,
                ),
              ),
              child: Row(
                children: [
                  Text(
                    _frequencyLabels[i],
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: selected ? Colors.white : Colors.grey.shade700,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: selected ? Colors.white24 : Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '$count',
                      style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w600,
                        color: selected ? Colors.white : Colors.grey.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        }),
      ),
    );
  }

  // ── Join filter chips ("1st / 2nd time joined" — no "All") ──
  Widget _joinTabsRow() {
    if (_joinTabs.isEmpty) return const SizedBox.shrink();

    // Only a 2nd-or-later join gets a chip (e.g. "2nd time joined"
    // alone). A lone 1st join is hidden and everything is shown.
    final visible = _visibleJoinNo(_joinTabs);
    if (visible == null) return const SizedBox.shrink();

    final tabs = <({int? joinNo, String label, int count})>[
      for (final t in _joinTabs)
        if (t.joinNo == visible)
          (
            joinNo: t.joinNo,
            label: t.joinLabel,
            count: t.count,
          ),
    ];
    if (tabs.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 32,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        itemCount: tabs.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, i) {
          final tab = tabs[i];
          final on = _selectedJoin == tab.joinNo;
          return GestureDetector(
            onTap: () => _selectJoin(tab.joinNo),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: on ? _maroonVivid : Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: on ? _maroonVivid : Colors.grey.shade300,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tab.label.isEmpty ? 'Join ${tab.joinNo}' : tab.label,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: on ? Colors.white : Colors.grey.shade700,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: on ? Colors.white24 : Colors.grey.shade200,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '${tab.count}',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w700,
                        color: on ? Colors.white : Colors.grey.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ── Scheme NAME buttons: tap one -> its instances + transactions ──
  Widget _schemeButtons(List<_SchemeEntry> schemes) {
    if (_schemesLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (schemes.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(12),
        child: Text('No schemes found'),
      );
    }

    // A lone scheme needs no selector — its instances load anyway.
    if (schemes.length <= 1) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const spacing = 8.0;
        const columns = 2;

        final buttonWidth = (constraints.maxWidth - spacing) / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: 10,
          children: List.generate(schemes.length, (i) {
            final entry = schemes[i];
            final on = i == _schemeIndex;

            final label = entry.scheme.schemeName.isNotEmpty
                ? entry.scheme.schemeName
                : entry.scheme.schemeCode;

            return GestureDetector(
              onTap: () => _selectScheme(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: buttonWidth,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 11,
                ),
                decoration: BoxDecoration(
                  color: on ? _maroonMid : Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: on ? _maroonMid : Colors.grey.shade300,
                  ),
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: on ? Colors.white : Colors.grey.shade700,
                  ),
                ),
              ),
            );
          }),
        );
      },
    );
  }

  // ── Instance chips ("Monthly Scheme 1 / 2 / 3" ...) ──────────
  // Shown for the selected scheme. Monthly always shows them (even with a
  // single instance); Daily / Anytime only when there is more than one.
  Widget _instanceChips() {
    final isMonthly = _frequencyTypes[_frequencyIndex] == 'monthly';

    if (_instancesLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 8),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_instances.isEmpty ||
        (!isMonthly && _instances.length <= 1 && _historyInstances.isEmpty)) {
      return const SizedBox.shrink();
    }

    Widget chip(HistoryInstance inst, int index, {bool isHistory = false}) {
      final on = index == _instanceIndex;
      final label = inst.schemeName.isNotEmpty
          ? inst.schemeName
          : 'Scheme ${inst.instanceNo ?? index + 1}';

      return GestureDetector(
        onTap: () => _selectInstance(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            color: on
                ? (isHistory ? Colors.grey.shade600 : _maroonVivid)
                : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: on
                  ? Colors.transparent
                  : (isHistory
                        ? const Color(0xFFD8D8D8)
                        : Colors.grey.shade300),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: on ? Colors.white : Colors.grey.shade700,
            ),
          ),
        ),
      );
    }

    final current = _currentCycle;
    final history = _historyInstances;
    // Fall back to the flat list when the API did not split cycles.
    final currentList = current.isEmpty && history.isEmpty
        ? _instances
        : current;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 30,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: currentList.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) => chip(currentList[i], i),
          ),
        ),
        if (history.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            'History',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: Colors.grey.shade500,
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 30,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: history.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, j) => chip(
                history[j],
                currentList.length + j,
                isHistory: true,
              ),
            ),
          ),
        ],
      ],
    );
  }

  // ── Selected instance summary card ──────────────────────────
  Widget _instanceCard() {
    if (_instancesLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final inst = _selectedInstance;
    if (inst == null) return const SizedBox.shrink();

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 5)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  inst.schemeName.isNotEmpty ? inst.schemeName : 'Savings',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (inst.statusLabel.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: inst.status.toLowerCase() == 'active'
                        ? Colors.green.shade50
                        : Colors.red.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: inst.status.toLowerCase() == 'active'
                          ? Colors.green.shade200
                          : Colors.red.shade200,
                    ),
                  ),
                  child: Text(
                    inst.statusLabel,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: inst.status.toLowerCase() == 'active'
                          ? Colors.green
                          : Colors.red,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _kv('Total Saved', _formatCurrency(inst.totalSavedAmount)),
              ),
              Expanded(
                child: _kv(
                  'Weight Saved',
                  '${inst.totalGold.toStringAsFixed(4)}g',
                  right: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _kv(
                  'Joined',
                  inst.joinedAt != null
                      ? DateFormat('dd MMM yyyy').format(inst.joinedAt!)
                      : '-',
                ),
              ),
              Expanded(
                child: _kv(
                  'Maturity',
                  inst.maturityDate != null
                      ? DateFormat('dd MMM yyyy').format(inst.maturityDate!)
                      : '-',
                  right: true,
                ),
              ),
            ],
          ),
          if (inst.joinLabel.isNotEmpty || inst.savingsId.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              [
                if (inst.joinLabel.isNotEmpty) inst.joinLabel,
                if (inst.savingsId.isNotEmpty) 'ID: ${inst.savingsId}',
              ].join('  ·  '),
              style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
            ),
          ],
        ],
      ),
    );
  }

  Widget _kv(String k, String v, {bool right = false}) {
    return Column(
      crossAxisAlignment:
          right ? CrossAxisAlignment.end : CrossAxisAlignment.start,
      children: [
        Text(
          k,
          style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
        ),
        const SizedBox(height: 2),
        Text(
          v,
          style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }

  // ── Transaction list (embedded in the selected instance) ─────
  Widget _transactionList(bool hasNoData, String label) {
    if (_schemesLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    final inst = _selectedInstance;
    final txns = inst?.transactions ?? const <HistoryTransaction>[];

    if (inst == null || txns.isEmpty) {
      if (hasNoData) return _emptyState(label);
      if (_instancesLoading) {
        return const SizedBox.shrink(); // the chips row shows the spinner
      }
      return _emptyFilterState(label);
    }

    return Column(
      children: txns.map((tx) {
        return GestureDetector(
          onTap: () => _downloadReceipt(context, tx),
          child: _transactionCard(tx),
        );
      }).toList(),
    );
  }

  // ── Summary card inner content ──────────────────────────────
  Widget _summaryCardContent({
    required String title,
    required String accLabel,
    required String savedAmount,
    required String accumulated,
    required String percentage,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(fontSize: 12, color: Colors.white70),
        ),
        const SizedBox(height: 5),
        Text(
          savedAmount,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 15),
        Container(height: 1, color: Colors.white24),
        const SizedBox(height: 15),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  accLabel,
                  style: const TextStyle(fontSize: 11, color: Colors.white70),
                ),
                const SizedBox(height: 5),
                Row(
                  children: [
                    const Icon(
                      Icons.monetization_on,
                      color: Colors.amber,
                      size: 18,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      accumulated,
                      style: const TextStyle(
                        fontSize: 12,
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                percentage,
                style: const TextStyle(fontSize: 11, color: Colors.white),
              ),
            ),
          ],
        ),
      ],
    );
  }

  // ── Single transaction row card ──────────────────────────────
  Widget _transactionCard(
    HistoryTransaction tx, {
    HistoryInstance? inst,
    _SchemeEntry? scheme,
  }) {
    inst ??= _selectedInstance;
    scheme ??= _selectedScheme;
    final schemeType = scheme?.schemeType ?? '';

    // Monthly transactions show which "Monthly Scheme N" they belong to.
    final typeIndex = _frequencyTypes.indexOf(schemeType);
    final freq = schemeType == 'monthly'
        ? (inst?.schemeName.isNotEmpty == true ? inst!.schemeName : 'Monthly')
        : (typeIndex >= 0 ? _frequencyLabels[typeIndex] : '');

    final purity = scheme?.scheme.purity ?? '';
    final productName = scheme?.scheme.schemeName ?? '';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: const [BoxShadow(color: Colors.black12, blurRadius: 5)],
      ),
      child: Row(
        children: [
          // ── DOWNLOAD ICON (tappable) ──
          GestureDetector(
            onTap: () => _downloadReceipt(context, tx),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: Icon(
                Icons.download_rounded,
                color: Colors.orange.shade700,
                size: 20,
              ),
            ),
          ),

          const SizedBox(width: 12),

          // ── LABEL + DATE ──
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'Buy ${_assetLabels[_currentIndex]}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Flexible(
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: _maroonVivid.withValues(alpha: 0.08),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          freq,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w600,
                            color: _maroonVivid,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  tx.createdAt != null ? _formatDate(tx.createdAt!) : '-',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
                const SizedBox(height: 2),
                Text(
                  _formatWeight(tx.grams),
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.green.shade700,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (purity.isNotEmpty || productName.isNotEmpty) ...[
                  const SizedBox(height: 2),
                  Text(
                    [
                      if (productName.isNotEmpty) productName,
                      if (purity.isNotEmpty) purity.toUpperCase(),
                    ].join(' · '),
                    style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
                  ),
                ],
              ],
            ),
          ),

          // ── AMOUNT + STATUS ──
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _formatCurrency(tx.amount),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: const Text(
                  'Success',
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    color: Colors.green,
                  ),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Tap 🧾 for receipt',
                style: TextStyle(fontSize: 9, color: Colors.grey.shade400),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ── Empty state (no data at all) ─────────────────────────────
  Widget _emptyState(String label) {
    return Padding(
      key: const ValueKey('empty_all'),
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.savings_outlined, size: 56, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text(
              'No $label savings found.',
              style: TextStyle(color: Colors.grey.shade500, fontSize: 14),
            ),
            const SizedBox(height: 6),
            Text(
              'Start saving today!',
              style: TextStyle(color: Colors.grey.shade400, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  // ── Empty state (filter has no matches) ──────────────────────
  Widget _emptyFilterState(String metal) {
    final freq = _frequencyLabels[_frequencyIndex];
    return Padding(
      key: ValueKey('empty_${_currentIndex}_${_frequencyIndex}_$_schemeIndex'),
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          children: [
            Icon(Icons.filter_list_off, size: 52, color: Colors.grey.shade300),
            const SizedBox(height: 12),
            Text(
              'No $freq $metal transactions.',
              style: TextStyle(color: Colors.grey.shade500, fontSize: 14),
            ),
          ],
        ),
      ),
    );
  }
}