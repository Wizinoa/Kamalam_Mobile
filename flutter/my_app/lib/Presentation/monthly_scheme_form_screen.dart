
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:my_app/Models/savings_models.dart';
import 'package:my_app/Models/scheme_models.dart';
import 'package:my_app/Providers/passbook_providers.dart';
import 'package:my_app/Providers/savings_details_provider.dart';
import 'package:my_app/Providers/scheme_provider.dart';
import 'package:provider/provider.dart';

/// Result returned by [MonthlySchemeFormScreen]: the scheme the user
/// picked plus which "Monthly Scheme N" number this payment is for.
class MonthlySchemeSelection {
  final SchemeModel scheme;
  final int instance;

  const MonthlySchemeSelection({
    required this.scheme,
    required this.instance,
  });
}

class MonthlySchemeFormScreen extends StatefulWidget {
  const MonthlySchemeFormScreen({
    super.key,
    this.preselectedSchemeId,
    this.preselectedInstance,
  });

  final String? preselectedSchemeId;
  final int? preselectedInstance;

  @override
  State<MonthlySchemeFormScreen> createState() =>
      _MonthlySchemeFormScreenState();
}

class _MonthlySchemeFormScreenState
    extends State<MonthlySchemeFormScreen> {
  static const Color _maroonLeft = Color(0xFFC6003A);
  static const Color _maroonRight = Color(0xFF27080D);
  static const Color _ink = Color(0xFF242126);
  static const Color _background = Color(0xFFF7F6F7);

  static const int _maxMonthlySchemes = 100;

  SchemeModel? _selected;
  int? _instance;
  String? _error;

  TextStyle _font(
    double size,
    FontWeight weight,
    Color color,
  ) {
    return GoogleFonts.poppins(
      fontSize: size,
      fontWeight: weight,
      color: color,
      height: 1.25,
    );
  }

  bool get _hasStaticInstance =>
      widget.preselectedInstance != null;

  List<SchemeModel> _monthlySchemes(List<SchemeModel> all) {
    return all.where((s) {
      if (!s.isActive) return false;

      final type = s.schemaType.toLowerCase();

      if (type == 'monthly') return true;

      return type.isEmpty &&
          s.name.toLowerCase().contains('monthly');
    }).toList();
  }

  int _minOf(SchemeModel s) {
    if (s.minDailyDeposit > 0) {
      return s.minDailyDeposit;
    }

    if (s.minTotalDeposit > 0) {
      return s.minTotalDeposit;
    }

    return 0;
  }

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      final provider = Provider.of<SchemeProvider>(
        context,
        listen: false,
      );

      if (!_hasStaticInstance) {
        final passbookProvider =
            Provider.of<PassbookProviders>(
          context,
          listen: false,
        );

        if (passbookProvider.schemes.isEmpty) {
          await passbookProvider.fetchSavingsDetails();
        }
      }

      if (provider.schemes.isEmpty) {
        await provider.fetchSchemes();
      }

      if (!mounted) return;

      final monthly = _monthlySchemes(provider.schemes);

      SchemeModel? pick;

      if (widget.preselectedSchemeId != null) {
        for (final s in monthly) {
          if (s.id == widget.preselectedSchemeId) {
            pick = s;
            break;
          }
        }
      }

      pick ??= monthly.isNotEmpty ? monthly.first : null;

      setState(() {
        _selected = pick;
        _instance = _instanceFor(pick);
      });
    });
  }

  /// "Monthly Test 2" -> "Monthly Test" (backend appends " N" to
  /// schemeName for monthly instances).
  String _baseSchemeName(String name) =>
      name.replaceAll(RegExp(r'\s+\d+$'), '').trim();

  int _monthlyEnrollmentCount(SchemeModel s) {
    try {
      final passbook = Provider.of<PassbookProviders>(
        context,
        listen: false,
      ).schemes;

      return passbook.where((p) {
        if (p.schemeType.toLowerCase() != 'monthly') {
          return false;
        }

        // p.schemeId / p.allocatedId = "SCH-..." display code,
        // s.schemeCode = same code, s.id = Mongo _id.
        final idMatched =
            (s.schemeCode.isNotEmpty &&
                (p.schemeId == s.schemeCode ||
                    p.allocatedId == s.schemeCode)) ||
            (s.id.isNotEmpty && p.schemeId == s.id);

        // Row ids belong to a DIFFERENT scheme -> the base-name match
        // is coincidental (backend names instances "<scheme> N").
        final rowIds = <String>{p.schemeId, p.allocatedId}..remove('');
        final schemeIds = <String>{s.schemeCode, s.id}..remove('');
        final idsConflict =
            rowIds.isNotEmpty && schemeIds.isNotEmpty && !idMatched;

        if (idMatched ||
            (!idsConflict &&
                _baseSchemeName(p.schemeName) ==
                    _baseSchemeName(s.name) &&
                p.assetType.toLowerCase() ==
                    s.assetType.toLowerCase())) {
          return true;
        }

        return false;
      }).fold<int>(
        // Schemes-level rows: schemeCount = number of enrollments.
        0,
        (sum, p) => sum + (p.schemeCount > 0 ? p.schemeCount : 1),
      );
    } catch (_) {
      return 0;
    }
  }

  /// "Monthly Scheme N" rows of /savings/summary that belong to [s]
  /// (same matching the home card uses: scheme ids, then base name).
  List<SavingsSummaryModel> _summaryRowsOf(SchemeModel s) {
    try {
      final savings =
          Provider.of<SavingsProvider>(context, listen: false)
              .savingsList;
      if (savings.isEmpty) return const [];

      final ids = <String>{
        s.id.trim(),
        s.schemeCode.trim(),
      }..remove('');
      final metal = s.assetType.toLowerCase();
      String baseName(String n) =>
          n.trim().toLowerCase().replaceAll(RegExp(r'\s+\d+$'), '');
      final schemeBase = baseName(s.name);

      return savings.where((item) {
        if (item.assetType.toLowerCase() != metal) return false;
        final type = item.schemeType.toLowerCase();
        final looksMonthly =
            type == 'monthly' ||
            (type.isEmpty &&
                item.schemeName.toLowerCase().contains('monthly'));
        if (!looksMonthly) return false;

        final rowIds = <String>{
          item.schemeId.trim(),
          item.schemeObjectId.trim(),
        }..remove('');
        final matchesId = rowIds.any(ids.contains);
        // Row ids belong to a DIFFERENT scheme -> base-name match is
        // coincidental; don't count it for this scheme.
        final idsConflict =
            ids.isNotEmpty && rowIds.isNotEmpty && !matchesId;
        if (matchesId) return true;
        if (idsConflict) return false;
        return schemeBase.isNotEmpty &&
            baseName(item.schemeName) == schemeBase;
      }).toList();
    } catch (_) {
      return const [];
    }
  }

  int _nextInstanceFor(SchemeModel s) {
    // Same source/numbering as the home card's "Monthly Scheme N"
    // button: highest instanceNo across ALL summary rows (every join
    // cycle), +1. Falls back to the passbook enrollment count.
    final rows = _summaryRowsOf(s);
    if (rows.isNotEmpty) {
      var maxNo = 0;
      for (final r in rows) {
        final n = r.instanceNo ?? 0;
        if (n > maxNo) maxNo = n;
      }
      return maxNo + 1;
    }
    return _monthlyEnrollmentCount(s) + 1;
  }

  /// Instance number for [s]: the home card's preselected number when
  /// it is the same scheme, otherwise computed from the savings rows.
  int? _instanceFor(SchemeModel? s) {
    if (s == null) return null;
    if (widget.preselectedInstance != null &&
        widget.preselectedSchemeId != null &&
        s.id.toString() == widget.preselectedSchemeId) {
      return widget.preselectedInstance;
    }
    return _nextInstanceFor(s);
  }

  void _onSchemeSelected(SchemeModel s) {
    setState(() {
      _selected = s;
      _instance = _instanceFor(s);
      _error = null;
    });
  }

  void _createScheme() {
    final scheme = _selected;

    if (scheme == null) {
      setState(() {
        _error = 'Please select a monthly scheme';
      });
      return;
    }

    final existingCount = _monthlyEnrollmentCount(scheme);

    // An "existing payment" reuses an already-created instance number;
    // the next-new number (count + 1) is a fresh enrollment.
    final isExistingPayment =
        widget.preselectedInstance != null &&
        widget.preselectedInstance == _instance &&
        _instance != null &&
        _instance! <= existingCount;

    if (!isExistingPayment &&
        existingCount >= _maxMonthlySchemes) {
      setState(() {
        _error =
            'You have reached the limit of 100 monthly schemes';
      });
      return;
    }

    Navigator.of(context).pop(
      MonthlySchemeSelection(
        scheme: scheme,
        instance: _instance ?? 1,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: _maroonLeft,
        body: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [_maroonRight, _maroonLeft],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _header(),
                const SizedBox(height: 12),
                Expanded(
                  child: Container(
                    decoration: const BoxDecoration(
                      color: _background,
                      borderRadius: BorderRadius.vertical(
                        top: Radius.circular(24),
                      ),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        Expanded(child: _body()),
                        _bottomBar(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // HEADER

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 2),
      child: Row(
        children: [
          InkWell(
            onTap: () => Navigator.pop(context),
            borderRadius: BorderRadius.circular(30),
            child: Container(
              height: 38,
              width: 38,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withValues(alpha: 0.14),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.22),
                ),
              ),
              child: const Icon(
                Icons.arrow_back_rounded,
                color: Colors.white,
                size: 19,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Add Monthly Scheme',
                  style: _font(
                    16,
                    FontWeight.w700,
                    Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'Create your next savings enrollment',
                  style: _font(
                    10,
                    FontWeight.w400,
                    Colors.white70,
                  ),
                ),
              ],
            ),
          ),
          Container(
            height: 38,
            width: 38,
            decoration: BoxDecoration(
              color: const Color(0xFFE9B64B),
              borderRadius: BorderRadius.circular(11),
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.5),
              ),
            ),
            child: const Icon(
              Icons.calendar_month_rounded,
              color: Colors.white,
              size: 20,
            ),
          ),
        ],
      ),
    );
  }

  // BODY

  Widget _body() {
    return Consumer<SchemeProvider>(
      builder: (context, provider, child) {
        if (provider.isLoading && provider.schemes.isEmpty) {
          return const Center(
            child: CircularProgressIndicator(
              color: _maroonLeft,
              strokeWidth: 2,
            ),
          );
        }

        final monthly = _monthlySchemes(provider.schemes);

        return SingleChildScrollView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 18, 16, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (_selected != null && _instance != null) ...[
                _summaryCard(_selected!, _instance!),
                const SizedBox(height: 20),
              ],

              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Choose Your Scheme',
                      style: _font(
                        14,
                        FontWeight.w700,
                        _ink,
                      ),
                    ),
                  ),
                  if (monthly.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFEAF0),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${monthly.length} Available',
                        style: _font(
                          9,
                          FontWeight.w600,
                          _maroonLeft,
                        ),
                      ),
                    ),
                ],
              ),

              const SizedBox(height: 11),

              if (monthly.isEmpty)
                _emptyState()
              else
                for (final s in monthly) _schemeOption(s),

              const SizedBox(height: 5),

              Container(
                padding: const EdgeInsets.all(11),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFF7E9),
                  borderRadius: BorderRadius.circular(11),
                  border: Border.all(
                    color: const Color(0xFFF2E4C9),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.info_outline_rounded,
                      size: 15,
                      color: Color(0xFFAE812D),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'After creating, you can make the payment '
                        'from the Monthly Scheme card on the home screen.',
                        style: _font(
                          9.5,
                          FontWeight.w500,
                          const Color(0xFF80652F),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              if (_error != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(11),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFDECEC),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFFEFA3A3),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 17,
                        color: Colors.red,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error!,
                          style: _font(
                            10,
                            FontWeight.w600,
                            Colors.red.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }

  Widget _emptyState() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        vertical: 28,
        horizontal: 16,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFEAE8EA)),
      ),
      child: Column(
        children: [
          Icon(
            Icons.event_busy_rounded,
            size: 30,
            color: Colors.grey.shade400,
          ),
          const SizedBox(height: 9),
          Text(
            'No monthly schemes available right now',
            textAlign: TextAlign.center,
            style: _font(
              11,
              FontWeight.w500,
              Colors.grey.shade600,
            ),
          ),
        ],
      ),
    );
  }

  // SUMMARY CARD

  Widget _summaryCard(SchemeModel s, int instance) {
    final creating = widget.preselectedInstance == null;
    final count = _monthlyEnrollmentCount(s);

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(17),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_maroonRight, _maroonLeft],
        ),
        boxShadow: [
          BoxShadow(
            color: _maroonLeft.withValues(alpha: 0.17),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 9,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  creating ? 'NEW ENROLLMENT' : 'EXISTING ENROLLMENT',
                  style: _font(
                    8,
                    FontWeight.w600,
                    Colors.white70,
                  ),
                ),
              ),
              const Spacer(),
              Icon(
                creating
                    ? Icons.add_circle_outline_rounded
                    : Icons.check_circle_outline_rounded,
                color: Colors.white70,
                size: 18,
              ),
            ],
          ),

          const SizedBox(height: 11),

          Text(
            'Monthly Scheme $instance',
            style: _font(
              19,
              FontWeight.w800,
              Colors.white,
            ),
          ),

          const SizedBox(height: 3),

          Text(
            s.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: _font(
              10,
              FontWeight.w500,
              Colors.white70,
            ),
          ),

          const SizedBox(height: 13),

          Container(
            height: 1,
            color: Colors.white.withValues(alpha: 0.18),
          ),

          const SizedBox(height: 11),

          Row(
            children: [
              Expanded(
                child: _glassStat(
                  'Created so far',
                  '$count',
                  Icons.check_circle_outline,
                ),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: _glassStat(
                  'Scheme limit',
                  '$_maxMonthlySchemes',
                  Icons.workspace_premium_outlined,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _glassStat(
    String title,
    String value,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 9,
      ),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(11),
        border: Border.all(
          color: Colors.white.withValues(alpha: 0.15),
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 17,
            color: Colors.white70,
          ),
          const SizedBox(width: 7),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: _font(
                    8,
                    FontWeight.w400,
                    Colors.white70,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  style: _font(
                    12,
                    FontWeight.w700,
                    Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // SCHEME DETAILS

  List<String> _limitChips(SchemeModel s) {
    final min = _minOf(s);
    final parts = <String>[];

    if (min > 0) {
      parts.add('Min ₹$min');
    }

    if (s.maxDailyDeposit > 0) {
      parts.add('Max ₹${s.maxDailyDeposit}');
    }

    if (s.durationMonths > 0) {
      parts.add(
        '${s.durationMonths} Months',
      );
    }

    return parts;
  }

  // SCHEME OPTION CARD

  Widget _schemeOption(SchemeModel s) {
    final isSelected = _selected?.id == s.id;
    final isSilver = s.assetType.toLowerCase() == 'silver';
    final locked = _hasStaticInstance && !isSelected;
    final chips = _limitChips(s);

    final tileGradient = isSilver
        ? const [
            Color(0xFFF1F3F6),
            Color(0xFFE1E5EA),
          ]
        : const [
            Color(0xFFFFF8E7),
            Color(0xFFF9E9BD),
          ];

    final iconColor = isSilver
        ? const Color(0xFF657383)
        : const Color(0xFFB8860B);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Opacity(
        opacity: locked ? 0.5 : 1,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(15),
            onTap: _hasStaticInstance
                ? null
                : () => _onSchemeSelected(s),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: isSelected
                    ? const Color(0xFFFFF3F6)
                    : Colors.white,
                borderRadius: BorderRadius.circular(15),
                border: Border.all(
                  color: isSelected
                      ? _maroonLeft
                      : const Color(0xFFEAE8EA),
                  width: isSelected ? 1.4 : 1,
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(
                      alpha: isSelected ? 0.055 : 0.025,
                    ),
                    blurRadius: 8,
                    offset: const Offset(0, 3),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    width: 43,
                    height: 43,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      gradient: LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: tileGradient,
                      ),
                    ),
                    child: Icon(
                      isSilver
                          ? Icons.brightness_5_outlined
                          : Icons.brightness_7_outlined,
                      color: iconColor,
                      size: 23,
                    ),
                  ),

                  const SizedBox(width: 11),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _font(
                            12,
                            FontWeight.w700,
                            _ink,
                          ),
                        ),

                        const SizedBox(height: 2),

                        Text(
                          isSilver
                              ? 'Silver Savings'
                              : 'Gold Savings',
                          style: _font(
                            9,
                            FontWeight.w500,
                            Colors.grey.shade600,
                          ),
                        ),

                        if (chips.isNotEmpty) ...[
                          const SizedBox(height: 7),
                          Wrap(
                            spacing: 5,
                            runSpacing: 5,
                            children: [
                              for (final chip in chips)
                                Container(
                                  padding:
                                      const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? Colors.white
                                        : const Color(0xFFF4F3F5),
                                    borderRadius:
                                        BorderRadius.circular(20),
                                    border: Border.all(
                                      color: const Color(0xFFE9E7E9),
                                    ),
                                  ),
                                  child: Text(
                                    chip,
                                    style: _font(
                                      8,
                                      FontWeight.w600,
                                      const Color(0xFF55515A),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),

                  const SizedBox(width: 7),

                  Icon(
                    isSelected
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    color: isSelected
                        ? _maroonLeft
                        : Colors.grey.shade400,
                    size: 21,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // BOTTOM BUTTON

  Widget _bottomBar() {
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    final label = widget.preselectedInstance == null
        ? 'Create Monthly Scheme'
        : 'Select Monthly Scheme';

    return Container(
      padding: EdgeInsets.fromLTRB(
        16,
        11,
        16,
        10 + bottomInset,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.045),
            blurRadius: 12,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SizedBox(
        width: double.infinity,
        height: 46,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(25),
            gradient: const LinearGradient(
              colors: [_maroonRight, _maroonLeft],
            ),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(25),
              onTap: _createScheme,
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    label,
                    style: _font(
                      12,
                      FontWeight.w600,
                      Colors.white,
                    ),
                  ),
                  const SizedBox(width: 7),
                  const Icon(
                    Icons.arrow_forward_rounded,
                    color: Colors.white,
                    size: 17,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
