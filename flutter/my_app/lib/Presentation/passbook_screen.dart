// ignore_for_file: use_build_context_synchronously, prefer_function_declarations_over_variables

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:my_app/Api/passbook_api.dart';
import 'package:my_app/Api/savings_details_api.dart';
import 'package:my_app/Models/passbook_models.dart';
import 'package:my_app/Models/receipt_models.dart';
import 'package:my_app/Models/savings_common_models.dart';
import 'package:my_app/Models/savings_models.dart';
import 'package:my_app/Models/scheme_models.dart';
import 'package:my_app/Presentation/home_screen.dart';
import 'package:my_app/Presentation/monthly_scheme_form_screen.dart';
import 'package:my_app/Presentation/payment_screen.dart';
import 'package:my_app/Providers/payment_provider.dart';
import 'package:my_app/Providers/receipt_provider.dart';
import 'package:my_app/Providers/reward_provider.dart';
import 'package:my_app/Providers/scheme_provider.dart';
import 'package:my_app/Utils/back_screen.dart';
import 'package:my_app/Utils/bottom_navigation.dart';
import 'package:provider/provider.dart';

/// Scheme Passbook backed by the hierarchical savings passbook API:
///   GET /savings/passbook                        -> types
///   GET /savings/passbook?schemeType=...         -> schemes
///   GET /savings/passbook?schemeType=...&schemeId=... -> instances
/// Transactions come from /savings/{id}/receipts, rewards from
/// /savings/{id}/rewards for the selected instance.
class PassbookScreen extends StatefulWidget {
  const PassbookScreen({super.key});

  @override
  State<PassbookScreen> createState() => _PassbookScreenState();
}

class _PassbookScreenState extends State<PassbookScreen> {
  bool _showRewards = false;
  // ── Level 1: scheme type tabs (Daily / Monthly / Anytime) ──
  String _selectedSchemeType = 'daily';
  List<PassbookModels> _typeRows = [];

  // ── Level 2: scheme products of the selected type (buttons) ──
  List<PassbookModels> _schemes = [];
  bool _schemesLoading = false;
  int _schemeCardPage = 0;

  // ── Level 3: instances (enrollments) of the selected scheme ──
  List<PassbookModels> _instances = [];

  /// Latest-cycle rows (isCurrentCycle) — shown as the main chips.
  List<PassbookModels> _currentCycle = [];

  /// Previous cycles / closed records — shown under "History".
  List<PassbookModels> _historyInstances = [];
  bool _instancesLoading = false;
  int _instanceIndex = 0;

  // ── Join filter ("1st time joined" / "2nd time joined" / ...) ──
  // Counts come from `joinTabs` — always the UNFILTERED counts.
  List<SavingsJoinTab> _joinTabs = [];
  // Join filter — MONTHLY only; defaults to the 1st join.
  int? _selectedJoin = 1;

  // ── Monthly payment schedule of the selected monthly instance ──
  MonthlyPaymentsData? _monthlyPayments;
  bool _monthlyPaymentsLoading = false;

  // ---------------------------------------------------------------------------
  // TRANSACTION TABLE COLUMN WIDTHS
  // The header and every row use these SAME flex values, so columns always
  // line up. Change a number here to resize a column everywhere.
  // ---------------------------------------------------------------------------
  static const int _colStatus = 9;
  static const int _colDate = 15;
  static const int _colAmount = 16;
  static const int _colPurity = 12;
  static const int _colRate = 18;
  static const int _colWeight = 22;

  // Horizontal padding inside the row card (10) + border width (1).
  // The header uses the same value so its text starts at the same x-position.
  static const double _rowSidePadding = 10;
  static const double _rowBorderWidth = 1;

  // ============================================================
  // DATA LOADING  (types -> schemes -> instances -> receipts/rewards)
  // ============================================================

  @override
  void initState() {
    super.initState();

    Future.microtask(() async {
      // Needed to resolve the scheme for the monthly Pay button.
      final schemeProvider = context.read<SchemeProvider>();
      if (schemeProvider.schemes.isEmpty) {
        await schemeProvider.fetchSchemes();
      }
      if (!mounted) return;

      // Safety net: ask backend to sync any captured-but-pending deposits
      // (covers missed webhooks / app closed mid-payment), then reload.
      await context.read<PaymentProvider>().syncPendingPayments();
      if (!mounted) return;

      await _loadTypes();
    });
  }

  /// Level "types": schemeType totals. Picks the first tab that has data
  /// (Daily -> Monthly -> Anytime), then loads its schemes.
  Future<void> _loadTypes() async {
    // Types level has no schemeType — join filter is monthly-only and
    // is applied from the schemes/instances calls instead.
    final res = await PassbookApi.fetchPassbook();
    if (!mounted) return;

    setState(() {
      _typeRows = res?.level == 'types' ? res!.data : const [];
    });

    const order = ['daily', 'monthly', 'anytime'];
    for (final type in order) {
      final row = _typeRows
          .where((t) => t.schemeType.toLowerCase() == type)
          .firstOrNull;
      if ((row?.schemeCount ?? 0) > 0) {
        _selectedSchemeType = type;
        break;
      }
    }

    await _loadSchemes();
  }

  /// Level "schemes": scheme products of the selected type.
  Future<void> _loadSchemes() async {
    setState(() {
      _schemesLoading = true;
      _schemes = [];
      _instances = [];
      _currentCycle = [];
      _historyInstances = [];
      _schemeCardPage = 0;
      _instanceIndex = 0;
      _showRewards = false;
      _monthlyPayments = null;
    });
    _clearHistory();

    // Join filter applies to MONTHLY instances only. Schemes are fetched
    // unfiltered; the latest join is applied client-side in _loadInstances.
    final res = await PassbookApi.fetchPassbook(
      schemeType: _selectedSchemeType,
    );
    if (!mounted) return;

    setState(() {
      _schemesLoading = false;
      _schemes = res?.data ?? const [];
      // joinTabs are monthly-scoped — ignore other types' counts.
      if (_selectedSchemeType == 'monthly') {
        if (res != null && res.joinTabs.isNotEmpty) {
          _joinTabs = res.joinTabs;
        }
        _selectedJoin = _visibleJoinNo(_joinTabs);
      }
    });

    await _loadInstances();
  }

  /// Level "instances": enrollments of the scheme shown in the selector.
  /// Highest "Monthly Scheme N" first (same order as the home screen);
  /// rows without instanceNo keep API order at the end.
  Future<void> _loadInstances() async {
    if (_schemes.isEmpty) {
      if (mounted) {
        setState(() {
          _instancesLoading = false;
          _instances = [];
          _currentCycle = [];
          _historyInstances = [];
          _instanceIndex = 0;
          _monthlyPayments = null;
        });
      }
      _clearHistory();
      return;
    }

    final index = _schemeCardPage.clamp(0, _schemes.length - 1).toInt();
    final scheme = _schemes[index];

    setState(() {
      _instancesLoading = true;
      _instances = [];
      _currentCycle = [];
      _historyInstances = [];
      _instanceIndex = 0;
      _showRewards = false;
      _monthlyPayments = null;
    });
    _clearHistory();

    final res = await PassbookApi.fetchPassbook(
      schemeType: _selectedSchemeType,
      schemeId: scheme.schemeId,
    );
    if (!mounted) return;

    List<PassbookModels> sortInstances(List<PassbookModels> list) {
      final copy = List<PassbookModels>.from(list);
      copy.sort((a, b) {
        final an = a.instanceNo ?? -(1 << 30);
        final bn = b.instanceNo ?? -(1 << 30);
        if (an != bn) return bn.compareTo(an);
        final ad = a.dateOfJoining;
        final bd = b.dateOfJoining;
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
    final instanceTabs = (_selectedSchemeType == 'monthly' &&
            res != null &&
            res.joinTabs.isNotEmpty)
        ? res.joinTabs
        : _joinTabs;
    final latestJoin = _selectedSchemeType == 'monthly'
        ? _visibleJoinNo(instanceTabs)
        : null;

    List<PassbookModels> onlyLatest(List<PassbookModels> list) =>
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
      if (_selectedSchemeType == 'monthly') {
        if (res != null && res.joinTabs.isNotEmpty) {
          _joinTabs = res.joinTabs;
        }
        _selectedJoin = latestJoin;
      }
    });

    _fetchHistoryFor(_selectedInstance);
  }

  void _selectSchemeType(String type) {
    if (_selectedSchemeType == type) return;
    setState(() => _selectedSchemeType = type);
    _loadSchemes();
  }

  /// Join filter chips ("All" / "1st time joined" / "2nd time joined" ...).
  /// Counts come from `joinTabs` and are never filtered themselves.
  void _selectJoin(int? joinNo) {
    if (_selectedJoin == joinNo) return;
    setState(() => _selectedJoin = joinNo);
    _loadSchemes();
  }

  void _selectInstance(int index) {
    if (_instanceIndex == index) return;
    setState(() => _instanceIndex = index);
    _fetchHistoryFor(_selectedInstance);
  }

  // ============================================================
  // RECEIPTS / REWARDS of the selected instance
  // ============================================================

  PassbookModels? get _selectedInstance {
    if (_instances.isEmpty) return null;
    final i = _instanceIndex.clamp(0, _instances.length - 1).toInt();
    return _instances[i];
  }

  void _clearHistory() {
    Provider.of<ReceiptsProvider>(context, listen: false).clear();
    Provider.of<RewardProvider>(context, listen: false).clear();
  }

  /// The id used by /savings/:id/receipts|rewards|details|
  /// monthly-payments. Passbook rows carry the UserSavings Mongo id in
  /// `savingsId` and the "SAV..." display code in `userSavingsId`;
  /// the savings endpoints take the display code.
  String _savingsRouteId(PassbookModels inst) {
    if (inst.userSavingsId.isNotEmpty) return inst.userSavingsId;
    return inst.savingsId;
  }

  /// Receipts + rewards of one enrollment, plus the monthly payment
  /// schedule when the instance belongs to a monthly scheme.
  Future<void> _fetchHistoryFor(PassbookModels? inst) async {
    if (!mounted) return;
    _clearHistory();
    setState(() {
      _monthlyPayments = null;
      _monthlyPaymentsLoading = false;
    });
    if (inst == null) return;
    final routeId = _savingsRouteId(inst);
    if (routeId.isEmpty) return;

    final isMonthly =
        inst.schemeType.toLowerCase() == 'monthly' ||
        _selectedSchemeType == 'monthly';

    await Future.wait([
      Provider.of<ReceiptsProvider>(
        context,
        listen: false,
      ).fetchReceipts(routeId),
      Provider.of<RewardProvider>(
        context,
        listen: false,
      ).fetchRewards(routeId),
      if (isMonthly) _fetchMonthlyPayments(routeId),
    ]);
  }

  /// GET /savings/:id/monthly-payments — monthly schemes only.
  Future<void> _fetchMonthlyPayments(String savingsId) async {
    setState(() => _monthlyPaymentsLoading = true);
    try {
      final data = await SavingsApi.getMonthlyPayments(savingsId);
      if (!mounted) return;
      setState(() {
        _monthlyPayments = data;
        _monthlyPaymentsLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _monthlyPaymentsLoading = false);
    }
  }

  // ============================================================
  // MONTHLY PAYMENT  (existing instance -> /monthly/pay)
  // ============================================================

  /// Finds the backend scheme that matches a passbook entry.
  /// Tries schemeId, then the display code, then name+asset, then the
  /// first monthly scheme of the same asset as a fallback.
  SchemeModel? _resolveScheme(List<SchemeModel> schemes, PassbookModels data) {
    if (data.schemeId.isNotEmpty) {
      for (final s in schemes) {
        if (s.id == data.schemeId) return s;
      }
    }
    if (data.allocatedId.isNotEmpty) {
      for (final s in schemes) {
        if (s.schemeCode == data.allocatedId) return s;
      }
    }
    for (final s in schemes) {
      if (s.name == data.schemeName &&
          s.assetType.toLowerCase() == data.assetType.toLowerCase()) {
        return s;
      }
    }
    for (final s in schemes) {
      if (s.schemaType.toLowerCase() == 'monthly' &&
          s.assetType.toLowerCase() == data.assetType.toLowerCase()) {
        return s;
      }
    }
    return null;
  }

  /// MONTHLY tab: opens the "Add Monthly Scheme" form. The user picks a
  /// monthly scheme (again - e.g. scheme 2) and enters an amount; the
  /// limits come from the selected scheme and payment continues in
  /// DidigoldScreen -> POST /api/v1/monthly/pay for existing instances.
  Future<void> _payMonthlyScheme(PassbookModels data) async {
    final schemeProvider = Provider.of<SchemeProvider>(context, listen: false);
    final scheme = _resolveScheme(schemeProvider.schemes, data);
    final existingInstance = data.instanceNo ?? data.schemeInstance;

    final selection = await Navigator.of(context).push<MonthlySchemeSelection>(
      MaterialPageRoute(
        builder: (_) => MonthlySchemeFormScreen(
          preselectedSchemeId: scheme?.id,
          preselectedInstance: existingInstance,
        ),
      ),
    );
    if (selection == null || !mounted) return;

    final s = selection.scheme;

    // Existing "Monthly Scheme N" -> its UserSavings _id so the backend
    // credits that instance. In the passbook response `savingsId` IS the
    // UserSavings _id (userSavingsId holds the "SAV..." display code).
    // New enrollment -> null; the payment screen joins via /monthly/join.
    final savingsId = existingInstance != null && data.savingsId.isNotEmpty
        ? data.savingsId
        : null;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DidigoldScreen(
          isSilverScheme: s.assetType.toLowerCase() == 'silver',
          schemeId: s.id,
          name: s.name,
          maturityDate: s.maturityDate,
          purity: s.purity,
          schemeInstance: selection.instance,
          savingsId: savingsId,
        ),
      ),
    );

    if (mounted) {
      await _loadSchemes();
    }
  }

  // ============================================================
  // HELPERS
  // ============================================================

  String formatAmount(num amount) {
    if (amount >= 10000000) {
      return '${(amount / 10000000).toStringAsFixed(1)}Cr';
    }
    if (amount >= 100000) {
      return '${(amount / 100000).toStringAsFixed(1)}L';
    }
    if (amount >= 1000) {
      return '${(amount / 1000).toStringAsFixed(1)}K';
    }
    return amount.toStringAsFixed(0);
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

  final p = (double s, FontWeight w, Color c) =>
      GoogleFonts.poppins(fontSize: s, fontWeight: w, color: c, height: 1.2);

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: () => ExitDialog.show(context),
      child: Scaffold(
        backgroundColor: const Color(0xFFF7F7F7),
        appBar: PreferredSize(
          preferredSize: const Size.fromHeight(80),
          child: AppBar(
            automaticallyImplyLeading: false,
            flexibleSpace: Container(
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [Color(0xFF3A0A13), Color(0xFFC6003A)],
                ),
              ),
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 20, 14, 20),
                  child: Row(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: const BoxDecoration(
                          color: Colors.white24,
                          shape: BoxShape.circle,
                        ),
                        child: IconButton(
                          padding: EdgeInsets.zero,
                          onPressed: () {
                            Navigator.pushReplacement(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const HomeScreen(),
                              ),
                            );
                          },
                          icon: const Icon(
                            Icons.arrow_back,
                            color: Colors.white,
                            size: 20,
                          ),
                        ),
                      ),
                      const SizedBox(width: 20),
                      Text(
                        "Scheme Passbook",
                        style: GoogleFonts.poppins(
                          color: Colors.white,
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        body: Container(
          margin: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          color: const Color(0xFFF7F7F7),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // ── LEVEL 1: Daily / Monthly / Anytime tabs ──
                _buildSchemeTypeTabs(),
                const SizedBox(height: 10),

                // ── JOIN FILTER: "1st time joined" / "2nd time joined" ──
                _buildJoinTabs(),
                const SizedBox(height: 10),

                // ── LEVEL 2: scheme cards carousel ──
                _buildSchemeCarousel(),
                const SizedBox(height: 12),

                // ── LEVEL 3: instance chips ("Monthly Scheme N" ...) ──
                _buildInstanceChips(),
                const SizedBox(height: 12),

                // ── Selected instance detail ──
                _buildInstanceCard(),
                const SizedBox(height: 12),

                // ── Monthly payment schedule (monthly schemes only) ──
                _buildMonthlyPayments(),
                const SizedBox(height: 12),

                // ── Target achieved (selected instance) ──
                _buildTargetCard(),
                const SizedBox(height: 12),

                // ── Receipts / Rewards toggle ──
                _buildRewardsToggle(),
                const SizedBox(height: 18),

                if (!_showRewards) ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Transaction History',
                      style: p(14, FontWeight.w600, const Color(0xFF2F2F2F)),
                    ),
                  ),
                  const SizedBox(height: 18),
                  // Wider-than-screen table: columns keep a readable
                  // size and the user scrolls sideways for the rest.
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final tableWidth =
                          constraints.maxWidth < 660
                              ? 660.0
                              : constraints.maxWidth;
                      return SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        child: SizedBox(
                          width: tableWidth,
                          child: Column(
                            children: [
                              _buildTxnHeader(p),
                              const SizedBox(height: 10),
                              _buildTransactions(),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ] else ...[
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Rewards History',
                      style: p(14, FontWeight.w600, const Color(0xFF2F2F2F)),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _buildRewards(),
                  const SizedBox(height: 18),
                ],
                const SizedBox(height: 16),
              ],
            ),
          ),
        ),
        bottomNavigationBar: const Padding(
          padding: EdgeInsets.only(bottom: 6),
          child: AppBottomNavigation(currentIndex: 2),
        ),
      ),
    );
  }

  // ============================================================
  // LEVEL 1 — TYPE TABS
  // ============================================================

  Widget _buildSchemeTypeTabs() {
    const tabs = [
      {'type': 'daily', 'label': 'Daily'},
      {'type': 'monthly', 'label': 'Monthly'},
      {'type': 'anytime', 'label': 'Anytime'},
    ];

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFECECEE),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: tabs.map((tab) {
          final type = tab['type']!;
          final label = tab['label']!;
          final isSelected = _selectedSchemeType == type;

          return Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: () => _selectSchemeType(type),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                height: 42,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(
                  gradient: isSelected
                      ? const LinearGradient(
                          colors: [Color(0xFF3A0013), Color(0xFFD1004C)],
                        )
                      : null,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Flexible(
                      child: Text(
                        label,
                        overflow: TextOverflow.ellipsis,
                        style: p(
                          12,
                          FontWeight.w600,
                          isSelected
                              ? Colors.white
                              : const Color(0xFF80869A),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // ============================================================
  // JOIN FILTER TABS  ("All" / joinTabs from the API)
  // Counts are always the UNFILTERED ones — the API computes them
  // before the `join` filter is applied.
  // ============================================================

  Widget _buildJoinTabs() {
    // Join filter is MONTHLY only — joins exist per scheme cycle and
    // only monthly schemes are paid.
    if (_selectedSchemeType != 'monthly' || _joinTabs.isEmpty) {
      return const SizedBox.shrink();
    }

    // Only a 2nd-or-later join gets a chip (e.g. "2nd time joined"
    // alone). A lone 1st join is hidden and everything is shown.
    final visible = _visibleJoinNo(_joinTabs);
    if (visible == null) return const SizedBox.shrink();

    final tabs = <({int? joinNo, String label, int count})>[
      for (final t in _joinTabs)
        if (t.joinNo == visible)
          (joinNo: t.joinNo, label: t.joinLabel, count: t.count),
    ];
    if (tabs.isEmpty) return const SizedBox.shrink();

    return SizedBox(
      height: 34,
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
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                gradient: on
                    ? const LinearGradient(
                        colors: [Color(0xFF3A0013), Color(0xFFD1004C)],
                      )
                    : null,
                color: on ? null : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: on ? Colors.transparent : const Color(0xFFE2E2E2),
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    tab.label.isEmpty ? 'Join ${tab.joinNo}' : tab.label,
                    style: p(
                      11,
                      FontWeight.w600,
                      on ? Colors.white : const Color(0xFF555555),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 1,
                    ),
                    decoration: BoxDecoration(
                      color: on ? Colors.white24 : const Color(0xFFEEEEEE),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      '${tab.count}',
                      style: p(
                        10,
                        FontWeight.w700,
                        on ? Colors.white : const Color(0xFF888888),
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

  // ============================================================
  // LEVEL 2 — SCHEME BUTTONS
  // ============================================================

  Widget _buildSchemeCarousel() {
  if (_schemesLoading) {
    return const SizedBox(
      height: 260,
      child: Center(child: CircularProgressIndicator()),
    );
  }

  if (_schemes.isEmpty) {
    final label = _selectedSchemeType[0].toUpperCase() +
        _selectedSchemeType.substring(1);

    return SizedBox(
      height: 260,
      child: Center(
        child: Text(
          'No $label schemes found',
          style: p(14, FontWeight.w500, Colors.grey.shade500),
        ),
      ),
    );
  }

  // All types (Daily / Monthly / Anytime): tappable scheme buttons,
  // same design as the Monthly tab.
  return _buildSchemeButtons();
}


  /// Scheme products as tappable text buttons — tap one to load its
  /// instances below. Hidden when only one scheme exists.
  Widget _buildSchemeButtons() {
    if (_schemes.length <= 1) {
      return const SizedBox.shrink();
    }

    return SizedBox(
      width: double.infinity,
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        alignment: WrapAlignment.center,
        children: List.generate(_schemes.length, (i) {
          final scheme = _schemes[i];
          final on = i == _schemeCardPage;
          final label = scheme.schemeName.isNotEmpty
              ? scheme.schemeName
              : (scheme.allocatedId.isNotEmpty
                    ? scheme.allocatedId
                    : 'Scheme ${i + 1}');

          return GestureDetector(
            onTap: () {
              if (i == _schemeCardPage) return;
              setState(() => _schemeCardPage = i);
              _loadInstances();
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 10,
              ),
              decoration: BoxDecoration(
                gradient: on
                    ? const LinearGradient(
                        colors: [Color(0xFF3A0013), Color(0xFFD1004C)],
                      )
                    : null,
                color: on ? null : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: on ? Colors.transparent : const Color(0xFFE2E2E2),
                ),
              ),
              child: Text(
                label,
                style: p(
                  12,
                  FontWeight.w600,
                  on ? Colors.white : const Color(0xFF555555),
                ),
              ),
            ),
          );
        }),
      ),
    );
  }

  // ============================================================
  // LEVEL 3 — INSTANCE CHIPS
  // ============================================================

  /// Chips like "Monthly Scheme 1 / 2 / 3" — one per enrollment of the
  /// selected scheme. Current-cycle enrollments come first; previous
  /// cycles / closed records are grouped under a "History" label.
  /// Hidden when there is only one instance in total.
  Widget _buildInstanceChips() {
    // Hide only when there is a single current-cycle instance and no
    // history at all (same rule as before, plus the history case).
    if (_instancesLoading ||
        (_currentCycle.length <= 1 && _historyInstances.isEmpty)) {
      return const SizedBox.shrink();
    }

    Widget chip(PassbookModels inst, int index, {bool isHistory = false}) {
      final on = index == _instanceIndex;
      var label = inst.schemeName.isNotEmpty
          ? inst.schemeName
          : 'Scheme ${inst.instanceNo ?? index + 1}';
      // History chips also carry the join label so previous cycles are
      // distinguishable from the current ones.
      if (isHistory && inst.joinLabel.isNotEmpty) {
        label = '$label · ${inst.joinLabel}';
      }

      return GestureDetector(
        onTap: () => _selectInstance(index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: BoxDecoration(
            gradient: on && !isHistory
                ? const LinearGradient(
                    colors: [Color(0xFF3A0013), Color(0xFFD1004C)],
                  )
                : null,
            color: on
                ? (isHistory ? const Color(0xFF8A8A8A) : null)
                : Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: on
                  ? Colors.transparent
                  : (isHistory
                        ? const Color(0xFFD8D8D8)
                        : const Color(0xFFE2E2E2)),
            ),
          ),
          child: Text(
            label,
            style: p(
              11,
              FontWeight.w600,
              on ? Colors.white : const Color(0xFF555555),
            ),
          ),
        ),
      );
    }

    final current = _currentCycle;
    final history = _historyInstances;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 34,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: current.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) => chip(current[i], i),
          ),
        ),
        if (history.isNotEmpty) ...[
          const SizedBox(height: 1),
          Padding(
            padding: const EdgeInsets.only(left: 2),
            child: Text(
              'History',
              style: p(11, FontWeight.w600, const Color(0xFF80869A)),
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            height: 36,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: history.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (context, j) =>
                  chip(history[j], current.length + j, isHistory: true),
            ),
          ),
        ],
      ],
    );
  }

  // ============================================================
  // SELECTED INSTANCE DETAIL CARD
  // ============================================================

  Widget _buildInstanceCard() {
    if (_instancesLoading) {
      return const SizedBox(
        height: 200,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final data = _selectedInstance;
    if (data == null) {
      return const SizedBox.shrink();
    }

    return _instanceDetailCard(p, data);
  }

  /// Rich detail card of one enrollment (instances level fields).
  Widget _instanceDetailCard(
    TextStyle Function(double, FontWeight, Color) p,
    PassbookModels data,
  ) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        children: [
          // Header banner
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF3A0013), Color(0xFFD1004C)],
              ),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                const Icon(Icons.info, color: Colors.white, size: 14),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    data.schemeName.toUpperCase(),
                    textAlign: TextAlign.center,
                    style: p(12, FontWeight.w700, Colors.white),
                  ), 
                ),
                const Icon(Icons.info_outline, color: Colors.white70, size: 16),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: _kv(p, 'Scheme Name', data.schemeName)),
              Expanded(
                child: _kv(
                  p,
                  'Scheme ID',
                  data.allocatedId.isNotEmpty
                      ? data.allocatedId
                      : data.schemeId,
                  right: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _kv(
                  p,
                  'Total Amount Paid',
                  '₹${data.totalSavedAmount.toStringAsFixed(2)}',
                ),
              ),
              Expanded(
                child: _kv(
                  p,
                  'Average Rate / g',
                  data.averageRate > 0
                      ? '₹${data.averageRate.toStringAsFixed(2)}'
                      : '-',
                  right: true,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _kv(
                  p,
                  'Saved Weight',
                  '${data.savedWeight.toStringAsFixed(4)}g',
                ),
              ),
              Expanded(
                child: _kv(
                  p,
                  'Benefit on Maturity',
                  '₹${data.benefitEarned.toStringAsFixed(2)}',
                  right: true,
                  valueColor: const Color(0xFF00A651),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          // Reward + Total Gold
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F7F7),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: const Color(0xFFE6E6E6)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: _kv(
                    p,
                    'Date of Joining',
                    data.dateOfJoining != null
                        ? '${data.dateOfJoining!.day} '
                              '${_monthName(data.dateOfJoining!.month)} '
                              '${data.dateOfJoining!.year}'
                        : '-',
                  ),
                ),
                Expanded(
                  child: _kv(
                    p,
                    'Date of Maturity',
                    data.maturityDate != null
                        ? '${data.maturityDate!.day} '
                              '${_monthName(data.maturityDate!.month)} '
                              '${data.maturityDate!.year}'
                        : '-',
                    right: true,
                  ),
                ),
              ],
            ),
          ),
          // Remaining time

          // Instance-level scheme status (closed / claimed / claim info)
          // straight from the passbook row.
          ..._instanceStatusSection(p, data),

          // Scheme completion status echoed on the receipts payload
          // (admin completed / closed / claim info).
          ..._schemeStatusSection(p),
        ],
      ),
    );
  }

  /// Scheme status straight from the passbook instance row: status
  /// chip plus claim details (claimMessage / claimInfo). Hidden for
  /// plain active rows with nothing to report.
  List<Widget> _instanceStatusSection(
    TextStyle Function(double, FontWeight, Color) p,
    PassbookModels data,
  ) {
    final status = data.status.toLowerCase();
    final hasClaimInfo = data.claimInfo != null;
    final noteworthy = data.isClosed ||
        data.isClaimed ||
        data.canClaim ||
        data.claimMessage.isNotEmpty ||
        hasClaimInfo ||
        (status.isNotEmpty && status != 'active');
    if (!noteworthy) return const [];

    final label = data.statusLabel.isNotEmpty ? data.statusLabel : data.status;
    final st = status.isEmpty ? 'active' : status;
    final color = st == 'active' || st == 'completed'
        ? const Color(0xFF168348)
        : const Color(0xFFC62828);

    Widget row(String k, String v, {Color? vColor}) => Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(k, style: p(12, FontWeight.w400, const Color(0xFF7A7A7A))),
              ),
              Flexible(
                child: Text(
                  v,
                  textAlign: TextAlign.right,
                  style: p(12, FontWeight.w600, vColor ?? const Color(0xFF2D2D2D)),
                ),
              ),
            ],
          ),
        );

    final ci = data.claimInfo;

    return [
      const SizedBox(height: 14),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: const Color(0xFFF7F7F7),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE6E6E6)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Scheme Status', style: p(12, FontWeight.w600, const Color(0xFF2D2D2D))),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: color.withValues(alpha: 0.4)),
                  ),
                  child: Text(
                    label.isEmpty ? 'Active' : label,
                    style: p(11, FontWeight.w700, color),
                  ),
                ),
              ],
            ),
            if (data.claimMessage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  data.claimMessage,
                  style: p(12, FontWeight.w500, const Color(0xFF7A7A7A)),
                ),
              ),
            if (ci != null) ...[
              if (ci.claimedGrams > 0)
                row('Claimed Grams', ci.claimedGrams.toStringAsFixed(4)),
              if (ci.bonusGrams > 0)
                row('Bonus Grams', ci.bonusGrams.toStringAsFixed(4)),
              if (ci.claimedAmount > 0)
                row('Claimed Amount', '₹${ci.claimedAmount.toStringAsFixed(2)}'),
              if (ci.claimedAt != null)
                row(
                  'Claimed On',
                  DateFormat('dd MMM yyyy').format(ci.claimedAt!.toLocal()),
                ),
              if (ci.reason.isNotEmpty) row('Reason', ci.reason),
            ],
            if (data.canClaim && !data.isClaimed)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(
                  'Claim Available',
                  style: p(12, FontWeight.w700, const Color(0xFF00A651)),
                ),
              ),
          ],
        ),
      ),
    ];
  }

  /// Scheme completion block from the receipts payload: the top-level
  /// `scheme` object (schemeStatus / completedAt / completionReason /
  /// claimMessage), with row-level echoes as fallback. Shown under the
  /// instance card's Status row when present.
  List<Widget> _schemeStatusSection(
    TextStyle Function(double, FontWeight, Color) p,
  ) {
    final provider = context.read<ReceiptsProvider>();
    final info = provider.scheme;

    // Fall back to per-row echoes for older payloads.
    ReceiptModel? rs;
    for (final r in provider.receipts) {
      if ((r.schemeStatusLabel ?? r.schemeStatus ?? '').isNotEmpty) {
        rs = r;
        break;
      }
    }

    final label = (info?.schemeStatusLabel ??
            info?.schemeStatus ??
            rs?.schemeStatusLabel ??
            rs?.schemeStatus ??
            '')
        .toString();
    if (label.isEmpty) return const [];

    final st = (info?.schemeStatus ?? rs?.schemeStatus ?? '')
        .toString()
        .toLowerCase();
    final color = st == 'completed' || st == 'active'
        ? const Color(0xFF168348)
        : const Color(0xFFC62828);

    final completedAt = info?.completedAt ?? rs?.completedAt;
    final completionReason =
        (info?.completionReason ?? rs?.completionReason ?? '').toString();
    final canDeposit = info?.canDeposit ?? rs?.canDeposit;
    final claimMessage =
        (info?.claimMessage ?? rs?.claimMessage ?? '').toString();

    Widget row(String k, String v, {Color? vColor}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Text(k, style: p(11, FontWeight.w400, Colors.grey.shade600)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  v,
                  textAlign: TextAlign.right,
                  style: p(11, FontWeight.w600, vColor ?? const Color(0xFF2D2D2D)),
                ),
              ),
            ],
          ),
        );

    return [
      const SizedBox(height: 14),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFF7F7F7),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFE6E6E6)),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Text(
                  'Scheme Status',
                  style: p(12, FontWeight.w600, const Color(0xFF2D2D2D)),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: color.withValues(alpha: 0.4),
                    ),
                  ),
                  child: Text(
                    label,
                    style: p(11, FontWeight.w700, color),
                  ),
                ),
              ],
            ),
            if (completedAt != null)
              row(
                'Completed On',
                DateFormat('dd MMM yyyy, hh:mm a').format(
                  completedAt.toLocal(),
                ),
              ),
            if (completionReason.isNotEmpty)
              row('Reason', completionReason),
            if (canDeposit == false)
              row('Deposits', 'Closed', vColor: const Color(0xFFC62828)),
            if (claimMessage.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  claimMessage,
                  textAlign: TextAlign.center,
                  style: p(11, FontWeight.w500, Colors.grey.shade600),
                ),
              ),
          ],
        ),
      ),
    ];
  }

  // ============================================================
  // MONTHLY PAYMENTS  (GET /savings/:id/monthly-payments)
  // ============================================================

  /// Compact month-by-month schedule of the selected monthly instance:
  /// paid / due / missed chips from /savings/:id/monthly-payments.
  Widget _buildMonthlyPayments() {
    if (_monthlyPaymentsLoading) {
      return const SizedBox(
        height: 60,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    final mp = _monthlyPayments;
    if (mp == null || mp.months.isEmpty) return const SizedBox.shrink();

    Color statusColor(String s) {
      switch (s.toLowerCase()) {
        case 'paid':
          return const Color(0xFF168348);
        case 'missed':
          return const Color(0xFFC62828);
        default:
          return const Color(0xFFB26A00);
      }
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Monthly Payments',
                style: p(12, FontWeight.w600, const Color(0xFF2D2D2D)),
              ),
              const Spacer(),
              Text(
                '${mp.paidCount}/${mp.totalMonths} paid'
                '${mp.missedCount > 0 ? ' · ${mp.missedCount} missed' : ''}',
                style: p(10, FontWeight.w500, const Color(0xFF7A7A7A)),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: mp.months.map((m) {
              final color = statusColor(m.status);
              final label = m.status.isEmpty
                  ? 'M${m.monthNo}'
                  : '${m.status[0].toUpperCase()}${m.status.substring(1)}';
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: color.withValues(alpha: 0.35)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'M${m.monthNo}',
                      style: p(9, FontWeight.w600, Colors.grey.shade600),
                    ),
                    Text(
                      label,
                      style: p(10, FontWeight.w700, color),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // TARGET ACHIEVED (selected instance)
  // ============================================================

  Widget _buildTargetCard() {
    final data = _selectedInstance;
    if (_instancesLoading || data == null) return const SizedBox();

    final percentage = data.targetAchievedPercentage;
    if (percentage <= 0) return const SizedBox();

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F7),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE5E5E5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Target Achieved',
                style: p(11, FontWeight.w500, const Color(0xFF5A5A5A)),
              ),
              const Spacer(),
              Text(
                '${(percentage > 100 ? 100 : percentage).toStringAsFixed(0)}% Completed',
                style: p(11, FontWeight.w600, const Color(0xFF00A651)),
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              value: percentage / 100,
              minHeight: 6,
              backgroundColor: const Color(0xFFE1E1E1),
              color: const Color(0xFF00A651),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // RECEIPTS / REWARDS TOGGLE
  // ============================================================

  Widget _buildRewardsToggle() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: const Color(0xFFECECEE),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => setState(() => _showRewards = false),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                height: 34,
                decoration: BoxDecoration(
                  gradient: _showRewards
                      ? null
                      : const LinearGradient(
                          colors: [
                            Color(0xFF3A0013),
                            Color(0xFFD1004C),
                          ],
                        ),
                  color: _showRewards ? Colors.transparent : null,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Text(
                    'Receipts',
                    style: p(
                      12,
                      FontWeight.w600,
                      _showRewards
                          ? const Color(0xFF80869A)
                          : Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: InkWell(
              onTap: () => setState(() => _showRewards = true),
              borderRadius: BorderRadius.circular(10),
              child: Container(
                height: 34,
                decoration: BoxDecoration(
                  gradient: _showRewards
                      ? const LinearGradient(
                          colors: [
                            Color(0xFF3A0013),
                            Color(0xFFD1004C),
                          ],
                        )
                      : null,
                  color: _showRewards ? null : Colors.transparent,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Center(
                  child: Text(
                    'Rewards',
                    style: p(
                      12,
                      FontWeight.w600,
                      _showRewards
                          ? Colors.white
                          : const Color(0xFF80869A),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // TRANSACTIONS (receipts of the selected instance)
  // ============================================================

  Widget _buildTransactions() {
    return Consumer<ReceiptsProvider>(
      builder: (context, provider, child) {
        if (provider.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        final txns = provider.receipts;

        if (txns.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(20),
            child: Text('No transactions found'),
          );
        }

        return Column(
          children: txns.map((t) => _buildTxnRow(t, p)).toList(),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // TRANSACTION TABLE HELPERS
  // ---------------------------------------------------------------------------

  /// One header cell. Same flex + same alignment as the matching row cell.
  Widget _txnHeaderCell(
    String label,
    int flex,
    TextStyle Function(double, FontWeight, Color) p,
  ) {
    return Expanded(
      flex: flex,
      child: Align(
        alignment: Alignment.centerLeft,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            label,
            maxLines: 1,
            style: p(10, FontWeight.w500, const Color(0xFF7D7D7D)),
          ),
        ),
      ),
    );
  }

  /// One data cell. Same flex + same alignment as the matching header cell.
  Widget _txnCell(
    String text,
    int flex,
    TextStyle Function(double, FontWeight, Color) p, {
    FontWeight weight = FontWeight.w500,
    Color color = const Color(0xFF2D2D2D),
  }) {
    return Expanded(
      flex: flex,
      child: Align(
        alignment: Alignment.centerLeft,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(text, maxLines: 1, style: p(11, weight, color)),
        ),
      ),
    );
  }

  Widget _buildTxnHeader(TextStyle Function(double, FontWeight, Color) p) {
    return Padding(
      // Match the row card: horizontal padding + border width
      padding: const EdgeInsets.symmetric(
        horizontal: _rowSidePadding + _rowBorderWidth,
      ),
      child: Row(
        children: [
          _txnHeaderCell('Status', _colStatus, p),
          _txnHeaderCell('Date', _colDate, p),
          _txnHeaderCell('Amount', _colAmount, p),
          _txnHeaderCell('Purity', _colPurity, p),
          _txnHeaderCell('Gold Rate', _colRate, p),
          _txnHeaderCell('Saved Weight', _colWeight, p),
        ],
      ),
    );
  }

  Widget _buildTxnRow(
    dynamic t,
    TextStyle Function(double, FontWeight, Color) p,
  ) {
    final date = t.createdAt;

    final purityText = (t.purity == null || t.purity!.trim().isEmpty)
        ? '-'
        : t.purity!.toUpperCase();

    final rateText = t.goldRate != null
        ? '₹${t.goldRate!}'
        : (t.ratePerGram != null ? '₹${t.ratePerGram}' : '-');

    final weightText = '${(t.grams).toStringAsFixed(4)}g';
    final discountPct = t.discountPercentage;
    final hasDiscount = discountPct != null && discountPct > 0;

    // Scheme completion status echoed on the receipt (Completed etc.).
    final schemeStatus =
        (t.schemeStatusLabel ?? t.schemeStatus ?? '').toString();
    final schemeStatusColor =
        (t.schemeStatus ?? '').toString().toLowerCase() == 'completed'
            ? const Color(0xFF1565C0)
            : const Color(0xFFC62828);

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(
        horizontal: _rowSidePadding,
        vertical: 10,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFF9F9F9),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: const Color(0xFFE5E5E5),
          width: _rowBorderWidth,
        ),
      ),
      child: Row(
        children: [
          // Status (+ scheme status label underneath)
          Expanded(
            flex: _colStatus,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Icon(
                    Icons.check_circle,
                    size: 14,
                    color: Color(0xFF79D09C),
                  ),
                ),
                if (schemeStatus.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      schemeStatus,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: p(8, FontWeight.w700, schemeStatusColor),
                    ),
                  ),
              ],
            ),
          ),
          // Date
          _txnCell(
            date != null ? DateFormat('dd MMM').format(date) : '-',
            _colDate,
            p,
          ),
          // Amount (+ discount % underneath)
          Expanded(
            flex: _colAmount,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Align(
                  alignment: Alignment.centerLeft,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      '₹${formatAmount(t.amount)}',
                      maxLines: 1,
                      style: p(11, FontWeight.w500, const Color(0xFF2D2D2D)),
                    ),
                  ),
                ),
                if (hasDiscount)
                  Text(
                    '$discountPct% off',
                    style: p(9, FontWeight.w700, const Color(0xFF00A651)),
                  ),
              ],
            ),
          ),
          // Purity
          _txnCell(purityText, _colPurity, p, weight: FontWeight.w600),
          // Gold Rate
          _txnCell(rateText, _colRate, p),
          // Saved Weight
          _txnCell(weightText, _colWeight, p),
        ],
      ),
    );
  }

  // ============================================================
  // REWARDS
  // ============================================================

  Widget _buildRewards() {
    return Consumer<RewardProvider>(
      builder: (context, provider, child) {
        if (provider.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }

        final rewards = provider.rewards;

        if (rewards.isEmpty) {
          return Column(
            children: [
              const SizedBox(height: 18),
              Image.asset(
                'assets/images/img19.png',
                width: 180,
                height: 180,
                fit: BoxFit.contain,
              ),
              const SizedBox(height: 12),
              Text(
                'No rewards found',
                style: p(13, FontWeight.w500, Colors.grey),
              ),
              const SizedBox(height: 18),
            ],
          );
        }

        return Column(
          children: [
            if (provider.totalTransactionDiscount > 0)
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F7EE),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: const Color(0xFFBFE6CF)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.local_offer_outlined,
                      size: 16,
                      color: Color(0xFF168348),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Total transaction discount earned: '
                        '₹${provider.totalTransactionDiscount.toStringAsFixed(2)}',
                        style: p(11, FontWeight.w600, const Color(0xFF168348)),
                      ),
                    ),
                  ],
                ),
              ),
            ...rewards.map((reward) {
            final date = reward.date;
            final isDiscount =
                reward.type.toLowerCase().contains('discount');
            // Discounts show the percentage (10% first txn, then lower);
            // bonuses / cashback show the rupee amount (e.g. ₹500 welcome).
            final rightText = isDiscount && reward.percentage != null
                ? '${reward.percentage}%'
                : '₹${reward.amount == reward.amount.truncate()
                    ? reward.amount.toStringAsFixed(0)
                    : reward.amount.toStringAsFixed(2)}';
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFE5E5E5)),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.card_giftcard,
                    color: Color(0xFFF4BE45),
                    size: 22,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          reward.type,
                          style: p(
                            13,
                            FontWeight.w600,
                            const Color(0xFF2D2D2D),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          reward.description,
                          style: p(11, FontWeight.w400, Colors.grey),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          date != null
                              ? DateFormat('dd MMM yyyy').format(date)
                              : '-',
                          style: p(10, FontWeight.w400, Colors.grey),
                        ),
                      ],
                    ),
                  ),
                  Text(
                    rightText,
                    style: p(
                      14,
                      FontWeight.w700,
                      const Color(0xFF00A651),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
          ],
        );
      },
    );
  }

  String _monthName(int month) {
    const months = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return months[month];
  }

  Widget _kv(
    TextStyle Function(double, FontWeight, Color) p,
    String k,
    String v, {
    bool right = false,
    Color valueColor = const Color(0xFF2D2D2D),
  }) {
    return Column(
      crossAxisAlignment: right
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      children: [
        Text(k, style: p(10, FontWeight.w400, const Color(0xFF7A7A7A))),
        const SizedBox(height: 4),
        Text(v, style: p(14, FontWeight.w700, valueColor)),
      ],
    );
  }
}
