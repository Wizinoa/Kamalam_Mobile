// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import 'package:my_app/Api/cashback_api.dart';
import 'package:my_app/Api/monthly_status_api.dart';
import 'package:my_app/Api/savings_overview_api.dart';
import 'package:my_app/Models/monthly_status_models.dart';
import 'package:my_app/Models/savings_models.dart';
import 'package:my_app/Models/savings_overview_models.dart';
import 'package:my_app/Presentation/about_digigold_screen.dart';
import 'package:my_app/Presentation/payment_screen.dart';
import 'package:my_app/Presentation/kyc_screen.dart';
import 'package:my_app/Presentation/monthly_scheme_form_screen.dart';
import 'package:my_app/Providers/banner_provider.dart';
import 'package:my_app/Providers/gold_Provider.dart';
import 'package:my_app/Providers/savings_details_provider.dart';
import 'package:my_app/Providers/savings_history_provider.dart';
import 'package:my_app/Providers/scheme_provider.dart';
import 'package:my_app/Providers/user_provider.dart';
import 'package:my_app/Utils/back_screen.dart';
import 'package:my_app/Utils/bottom_navigation.dart';
import 'package:my_app/Utils/local_storage.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:youtube_player_flutter/youtube_player_flutter.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _DashboardSchemeTabData {
  final String title;
  final List<SavingsSummaryModel> items;
  final IconData icon;

  const _DashboardSchemeTabData({
    required this.title,
    required this.items,
    required this.icon,
  });
}

class _HomeScreenState extends State<HomeScreen> {
  // ── Banner popup ──
  bool _popupShown = false;

  // ── KYC popup (shown once per session when profile has no mobile) ──
  bool _kycPopupShown = false;

  // ── Welcome bonus popup (shown once per session when backend says so) ──
  bool _welcomeBonusShown = false;
  static const Duration _popupDelay = Duration(seconds: 2);
  static const Duration _popupSlide = Duration(milliseconds: 650);

  // ── Dashboard carousel ──
  final PageController _dashboardController = PageController(
    viewportFraction: 1,
  );
  int _dashboardPage = 0;
  int _dashboardSelectedTabIndex = 0;

  // ── Monthly dashboard: scheme names from /savings/overview ──
  // Tap Monthly -> scheme buttons -> "Monthly Scheme N" chips -> cards.
  List<SavingsOverviewScheme> _monthlyOverviewSchemes = [];
  bool _monthlyOverviewLoading = false;
  bool _monthlyOverviewLoaded = false;
  // schemeId of the selected scheme product; null = show all monthly items.
  String? _selectedMonthlySchemeId;

  // Monthly dashboard: instance rows ("Monthly Scheme 1", "2", ...) of the
  // selected scheme product from
  // GET /savings/overview?schemeType=monthly&schemeId=... (level "instances").
  List<SavingsOverviewInstance> _monthlyInstances = [];
  bool _monthlyInstancesLoading = false;
  // schemeId the current _monthlyInstances belongs to (null = not fetched).
  String? _monthlyInstancesFor;

  // ── Metal price carousel ──
  final PageController _metalController = PageController
  
  
  (viewportFraction: 1);
  int _metalPage = 0;

  static const Color _maroonLeft = Color(0xFFC6003A);
  static const Color _maroonRight = Color(0xFF27080D);
  static const Color _silverDark = Color(0xFF29323C);
  bool _isPlaying = false;
  late YoutubePlayerController _controller;

  // ── Karat selection for the top Gold card ──
  static const List<String> _goldKarats = ['18K', '22K', '24K'];
  static const Map<String, double> _goldKaratValue = {
    '18K': 18,
    '22K': 22,
    '24K': 24,
  };
  static const double _goldBaseKarat = 22; // rate returned by the API

  String _selectedKarat = '22K';

  // ── Saving Schemes: Gold / Silver dropdown ──
  static const List<String> _metals = ['Gold', 'Silver'];
  String _selectedMetal = 'Gold';

  // Selected instance chip inside the Monthly card (key = scheme id,
  // value = the chosen row's UserSavings _id). null = first instance.
  final Map<String, String?> _monthlySchemeInstances = {};

  bool get _isSilverSelected => _selectedMetal == 'Silver';

  TextStyle _poppins(double size, FontWeight w, Color c) =>
      GoogleFonts.poppins(fontSize: size, fontWeight: w, color: c, height: 1.2);

  Future<void> _openStoreDirections(BuildContext context) async {
    final Uri appUri = Uri.parse(
      'https://maps.app.goo.gl/fLLZZT4otqzXinhS7?g_st=ac',
    );

    if (await canLaunchUrl(appUri)) {
      await launchUrl(appUri, mode: LaunchMode.externalApplication);
      return;
    }

    if (!context.mounted) return;

    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Unable to open Google Maps')));
  }

  String formatIndianCurrency(num number) {
    final formatter = NumberFormat('#,##,##0', 'en_IN');
    return formatter.format(number);
  }

  void _callNumber() async {
    final Uri phoneUri = Uri(scheme: 'tel', path: '8610676308');

    if (await canLaunchUrl(phoneUri)) {
      await launchUrl(phoneUri);
    } else {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Cannot open dialer')));
    }
  }

  /// Waits for the data and for the 2 second delay, then shows the popup.
  Future<void> _loadAndShowPopup() async {
    await Future.wait([_loadAll(), Future<void>.delayed(_popupDelay)]);
    if (!mounted || _popupShown) return;

    // Do not pop up over another screen the user has already opened.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;

    final banners = Provider.of<BannerProvider>(context, listen: false).banners;
    final images = [for (final b in banners) b.bannerImage];
    if (images.isEmpty) return;

    _popupShown = true;

    showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close banner',
      barrierColor: Colors.black54,
      transitionDuration: _popupSlide,
      pageBuilder: (dialogContext, _, __) => _BannerPopup(images: images),
      transitionBuilder: (context, animation, secondaryAnimation, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return SlideTransition(
          position: Tween<Offset>(
            begin: const Offset(1, 0),
            end: Offset.zero,
          ).animate(curved),
          child: child,
        );
      },
    );
  }

  /// Shows a one-time KYC popup on the home screen when the profile has
  /// no mobile number. "Verify Now" opens the KYC screen.
  void _maybeShowKycPopup() {
    if (_kycPopupShown || !mounted) return;
    // Don't pop up over another screen the user has already opened.
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;

    final user = Provider.of<UserProvider>(context, listen: false).user;
    if ((user?.mobile ?? '').trim().isNotEmpty) return;

    _kycPopupShown = true;

    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                color: Color(0xFFFFF4F7),
              ),
              child: const Icon(
                Icons.verified_user_outlined,
                color: _maroonLeft,
                size: 22,
              ),
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text('KYC Required', style: TextStyle(fontSize: 17)),
            ),
          ],
        ),
        content: const Text(
          'Please add your mobile number to complete KYC and continue.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Later'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _maroonLeft),
            onPressed: () {
              Navigator.of(dialogContext).pop();
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const KYCScreen()),
              );
            },
            child: const Text('Verify Now'),
          ),
        ],
      ),
    );
  }

  /// Welcome bonus popup: GET /api/v1/cashback/welcome-bonus. When the
  /// backend says show=true, greets the user once per session with the
  /// bonus amount (e.g. ₹500 on initial login).
  Future<void> _maybeShowWelcomeBonus() async {
    if (_welcomeBonusShown || !mounted) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;

    WelcomeBonus bonus;
    try {
      bonus = await CashbackApi.fetchWelcomeBonus();
    } catch (_) {
      return;
    }
    if (!bonus.show || !mounted || _welcomeBonusShown) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) return;

    _welcomeBonusShown = true;
    final amount = bonus.amount == bonus.amount.truncate()
        ? bonus.amount.toStringAsFixed(0)
        : bonus.amount.toStringAsFixed(2);

    showDialog<void>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [Color(0xFF3A0013), Color(0xFFD1004C)],
                ),
              ),
              child: const Icon(
                Icons.card_giftcard,
                color: Color(0xFFF4BE45),
                size: 32,
              ),
            ),
            const SizedBox(height: 14),
            Text(
              'Congratulations!',
              style: _poppins(17, FontWeight.w700, const Color(0xFF2B1A0A)),
            ),
            const SizedBox(height: 8),
            Text(
              'You got ₹$amount welcome bonus on your first login.',
              textAlign: TextAlign.center,
              style: _poppins(12.5, FontWeight.w500, const Color(0xFF8A7A5C)),
            ),
          ],
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: _maroonLeft,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Yay!'),
          ),
        ],
      ),
    );
  }

  /// Loads (or reloads) everything shown on the home screen.
  Future<void> _loadAll() async {
    final gold = Provider.of<GoldPriceProvider>(context, listen: false);
    final banners = Provider.of<BannerProvider>(context, listen: false);
    final schemes = Provider.of<SchemeProvider>(context, listen: false);
    final savings = Provider.of<SavingsProvider>(context, listen: false);
    final history = Provider.of<SavingsHistoryProvider>(context, listen: false);

    await Future.wait([
      // Needed to know whether a Daily / Monthly scheme is already paid.
      Future<void>.sync(
        () => history.fetchSavingsHistory(_selectedMetal.toLowerCase()),
      ),
      Future<void>.sync(() => gold.fetchGoldPrice()),
      Future<void>.sync(() => banners.fetchBanners()),
      Future<void>.sync(() => schemes.fetchSchemes()),
      Future<void>.sync(() => savings.fetchSavingsDetails()),
    ]);

    // The dashboard monthly scheme/instance caches are lazy — drop them so
    // the carousel refetches fresh data from /savings/overview.
    if (mounted) {
      setState(() {
        _monthlyOverviewLoaded = false;
        _monthlyOverviewSchemes = [];
        _selectedMonthlySchemeId = null;
        _monthlyInstances = [];
        _monthlyInstancesLoading = false;
        _monthlyInstancesFor = null;
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _controller = YoutubePlayerController(
      initialVideoId: 'jLCQfQCijJw',
      flags: const YoutubePlayerFlags(
        autoPlay: false,
        mute: false,
        disableDragSeek: true,
        enableCaption: false,
      ),
    );
    Future.microtask(_loadAndShowPopup);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final userProvider = Provider.of<UserProvider>(context, listen: false);
      userProvider.fetchUser().then((_) async {
        await _maybeShowWelcomeBonus();
        _maybeShowKycPopup();
      });
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    _dashboardController.dispose();
    _metalController.dispose();
    super.dispose();
  }

  // ── Shared dot-indicator builder ──
  Widget _dotIndicator({
    required int count,
    required int currentPage,
    Color activeColor = _maroonRight,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: List.generate(count, (i) {
        final on = i == currentPage;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          margin: const EdgeInsets.symmetric(horizontal: 4),
          width: on ? 18 : 7,
          height: 7,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(4),
            color: on ? activeColor : Colors.grey.shade300,
          ),
        );
      }),
    );
  }

  // ============================================================
  // KARAT HELPERS (18K / 22K / 24K)
  // ============================================================

  /// Price for one gram of gold at the chosen karat.
  num _goldPriceFor(num base22, String karat) {
    final k = _goldKaratValue[karat] ?? _goldBaseKarat;
    return base22 * k / _goldBaseKarat;
  }

  Future<void> _showPuritySheet({
    required String title,
    required List<String> options,
    required String selected,
    required num Function(String option) priceOf,
    required String Function(String option) labelOf,
    required ValueChanged<String> onSelected,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  title,
                  style: _poppins(17, FontWeight.w700, const Color(0xFF1A1A1A)),
                ),
                const SizedBox(height: 12),
                for (final option in options)
                  _purityTile(
                    label: labelOf(option),
                    price: priceOf(option),
                    isSelected: option == selected,
                    onTap: () {
                      onSelected(option);
                      Navigator.of(sheetContext).pop();
                    },
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _purityTile({
    required String label,
    required num price,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          decoration: BoxDecoration(
            color: isSelected ? const Color(0xFFFFF4F7) : Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: isSelected ? _maroonLeft : Colors.grey.shade300,
              width: isSelected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  style: _poppins(15, FontWeight.w600, const Color(0xFF1A1A1A)),
                ),
              ),
              Text(
                '₹${formatIndianCurrency(price)} / g',
                style: _poppins(14, FontWeight.w600, const Color(0xFF444444)),
              ),
              const SizedBox(width: 10),
              Icon(
                isSelected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_off_rounded,
                color: isSelected ? _maroonLeft : Colors.grey.shade400,
                size: 22,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// One of the two small cards at the top (Gold / Silver).
  Widget _topMetalCard({
    required String backgroundImage,
    required String iconImage,
    required String title,
    required num sellPrice,
    required String unitText,
    required EdgeInsets padding,
    VoidCallback? onTap, // null = card is not tappable
  }) {
    return Expanded(
      child: Padding(
        padding: padding,
        child: GestureDetector(
          onTap: onTap,
          child: SizedBox(
            height: 120,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: Image.asset(backgroundImage, fit: BoxFit.cover),
                  ),
                  Positioned(
                    top: 10,
                    left: 10,
                    child: Image.asset(iconImage, height: 30, width: 30),
                  ),
                  if (onTap != null)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Container(
                        width: 24,
                        height: 24,
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.7),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.keyboard_arrow_down_rounded,
                          size: 18,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                  Positioned(
                    left: 10,
                    bottom: 10,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: const TextStyle(
                            color: Colors.black,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '₹${formatIndianCurrency(sellPrice)}',
                          style: const TextStyle(
                            color: Colors.black,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          unitText,
                          style: const TextStyle(
                            color: Colors.black54,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final navLift = 16.0 + bottomInset;
    return WillPopScope(
      onWillPop: () => ExitDialog.show(context),
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.light.copyWith(
          statusBarColor: Colors.transparent,
        ),
        child: Scaffold(
          backgroundColor: _maroonLeft,
          extendBody: true,
          body: Stack(
            fit: StackFit.expand,
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [_maroonRight, _maroonLeft],
                  ),
                ),
              ),
              SafeArea(
                bottom: false,
                child: Column(
                  children: [
                    Expanded(
                      flex: 42,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(18, 4, 18, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const SizedBox(height: 10),
                            Consumer<GoldPriceProvider>(
                              builder: (context, provider, child) {
                                final goldBase =
                                    provider.goldData?.sellPrice ?? 0;
                                final silverBase =
                                    provider.silverData?.sellPrice ?? 0;

                                return Row(
                                  children: [
                                    /// 🔶 GOLD CARD (tap to pick 18K / 22K / 24K)
                                    _topMetalCard(
                                      backgroundImage: 'assets/images/img6.png',
                                      iconImage: 'assets/images/img11.png',
                                      title: 'Gold $_selectedKarat',
                                      sellPrice: _goldPriceFor(
                                        goldBase,
                                        _selectedKarat,
                                      ),
                                      unitText: '${_selectedKarat}T Per gram',
                                      padding: const EdgeInsets.only(right: 8),
                                      onTap: () => _showPuritySheet(
                                        title: 'Select Gold Purity',
                                        options: _goldKarats,
                                        selected: _selectedKarat,
                                        labelOf: (k) => '$k Gold',
                                        priceOf: (k) =>
                                            _goldPriceFor(goldBase, k),
                                        onSelected: (k) =>
                                            setState(() => _selectedKarat = k),
                                      ),
                                    ),

                                    /// 🔶 SILVER CARD (plain, not tappable)
                                    _topMetalCard(
                                      backgroundImage: 'assets/images/img7.png',
                                      iconImage: 'assets/images/img10.png',
                                      title: 'Silver',
                                      sellPrice: silverBase,
                                      unitText: 'Per gram',
                                      padding: const EdgeInsets.only(right: 8),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),
                    ),
                    Expanded(
                      flex: 150,
                      child: ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(30),
                        ),
                        child: ColoredBox(
                          color: Colors.white,
                          child: RefreshIndicator(
                            color: _maroonLeft,
                            backgroundColor: Colors.white,
                            onRefresh: _loadAll,
                            child: SingleChildScrollView(
                              physics: const BouncingScrollPhysics(
                                parent: AlwaysScrollableScrollPhysics(),
                              ),
                              padding: EdgeInsets.fromLTRB(
                                18,
                                14,
                                18,
                                navLift + 76,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  // ── Live data of the selected metal ──
                                  _metalDataCard(),
                                  const SizedBox(height: 14),

                                  Consumer<GoldPriceProvider>(
                                    builder: (context, provider, child) {
                                      final gold = provider.goldData;
                                      final stamp =
                                          '${gold?.date ?? ''} ${gold?.time ?? ''}'
                                              .trim();
                                      if (stamp.isEmpty) {
                                        return const SizedBox.shrink();
                                      }
                                      return Text(
                                        'Rate updated on $stamp',
                                        textAlign: TextAlign.center,
                                        style: _poppins(
                                          11,
                                          FontWeight.w400,
                                          Colors.grey.shade600,
                                        ),
                                      );
                                    },
                                  ),
                                  const SizedBox(height: 16),

                                  // ── Dashboard carousel + dots ──
                                  _dashboardCarousel(context),
                                  const SizedBox(height: 20),

                                  // ── Saving Schemes header + Gold/Silver dropdown ──
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          'Saving Schemes',
                                          style: _poppins(
                                            17,
                                            FontWeight.w700,
                                            const Color(0xFF1A1A1A),
                                          ),
                                        ),
                                      ),
                                      _metalDropdown(),
                                    ],
                                  ),
                                  const SizedBox(height: 12),

                                  // ── Daily / Monthly / Anytime (selected metal only) ──
                                  _savingSchemeTypeCards(context),
                                  const SizedBox(height: 24),
                                  Text(
                                    'Visit Our Showroom',
                                    style: _poppins(
                                      17,
                                      FontWeight.w700,
                                      const Color(0xFF1A1A1A),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  _showroomCard(context),
                                  const SizedBox(height: 24),
                                  Text(
                                    'Learn About Gold Investment',
                                    style: _poppins(
                                      17,
                                      FontWeight.w700,
                                      const Color(0xFF1A1A1A),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  _learnCard(context),
                                  const SizedBox(height: 20),
                                  _needHelpCard(context),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: 5,
                right: 5,
                bottom: 8,
                child: const AppBottomNavigation(currentIndex: 0),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ── Dashboard: Daily / Monthly / Anytime user savings tabs ──
  /// Lazily fetches the monthly scheme products (names) from
  /// GET /savings/overview?schemeType=monthly — shown as buttons above
  /// the "Monthly Scheme N" chips on the dashboard Monthly tab.
  void _ensureMonthlyOverviewSchemes() {
    if (_monthlyOverviewLoaded || _monthlyOverviewLoading) return;
    _monthlyOverviewLoading = true;

    SavingsOverviewApi.getSchemes('monthly').then((schemes) {
      if (!mounted) return;
      setState(() {
        _monthlyOverviewLoading = false;
        _monthlyOverviewLoaded = true;
        _monthlyOverviewSchemes = schemes ?? [];
        // Auto-select the first scheme so its instances show immediately.
        if (_selectedMonthlySchemeId == null &&
            _monthlyOverviewSchemes.isNotEmpty) {
          _selectedMonthlySchemeId = _monthlyOverviewSchemes.first.schemeId;
        }
      });
    });
  }

  /// Lazily fetches the instances of [schemeId] the first time the monthly
  /// dashboard needs them. Results are cached per schemeId.
  void _ensureMonthlyInstances(String schemeId) {
    if (schemeId.isEmpty || _monthlyInstancesFor == schemeId) return;
    _monthlyInstancesFor = schemeId;
    _monthlyInstancesLoading = true;

    SavingsOverviewApi.getInstances('monthly', schemeId).then((instances) {
      if (!mounted) return;
      setState(() {
        _monthlyInstancesLoading = false;
        _monthlyInstances = instances ?? [];
      });
    });
  }

  /// The scheme product currently selected on the monthly dashboard tab.
  SavingsOverviewScheme? get _selectedMonthlyScheme {
    for (final s in _monthlyOverviewSchemes) {
      if (s.schemeId == _selectedMonthlySchemeId) return s;
    }
    return null;
  }

  Widget _dashboardCarousel(BuildContext context) {
    return Consumer<SavingsProvider>(
      builder: (context, provider, child) {
        if (provider.isLoading) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        final savingsList = provider.savingsList;

        if (savingsList.isEmpty) {
          return const SizedBox.shrink();
        }

        // Only a 2nd-or-later join filters the Monthly tab — a lone 1st
        // join shows everything and its chip is hidden. Counts come
        // from /savings/summary `joinTabs` (unfiltered).
        final latestJoinNo = provider.joinTabs.fold<int>(
          0,
          (m, t) => t.joinNo > m ? t.joinNo : m,
        );
        final int? activeJoin = latestJoinNo > 1 ? latestJoinNo : null;

        // Read the scheme type from the model when available. For older API
        // responses, fall back to the scheme name. This keeps the dashboard
        // independent from the Saving Schemes section below.
        String getDashboardSchemeType(SavingsSummaryModel item) {
          String normalise(dynamic value) {
            final valueText = value?.toString().trim().toLowerCase() ?? '';
            if (valueText == 'daily' ||
                valueText == 'monthly' ||
                valueText == 'anytime') {
              return valueText;
            }
            return '';
          }

          // schemeType is parsed on SavingsSummaryModel now; keep the
          // dynamic fallback for older responses.
          final fromModel = normalise(item.schemeType);
          if (fromModel.isNotEmpty) return fromModel;

          try {
            final dynamic dynamicItem = item;
            final fromSchemaType = normalise(dynamicItem.schemaType);
            if (fromSchemaType.isNotEmpty) return fromSchemaType;
          } catch (_) {
            // Older SavingsSummaryModel versions may not expose schemaType.
          }

          final searchableName = '${item.schemeName} ${item.name}'
              .toLowerCase();

          if (searchableName.contains('monthly')) return 'monthly';
          if (searchableName.contains('anytime')) return 'anytime';
          if (searchableName.contains('daily')) return 'daily';

          // Keep older records visible when their API response does not
          // include a recognisable scheme type.
          return 'daily';
        }

        // Join filter ("Nth time joined") — MONTHLY ONLY: joins exist
        // per scheme cycle and the user only pays monthly schemes, so
        // Daily / Anytime cards are never filtered by it.
        bool matchJoin(int joinNo) =>
            activeJoin == null || joinNo == activeJoin;

        final dailyItems = savingsList
            .where((item) => getDashboardSchemeType(item) == 'daily')
            .toList();
        final monthlyItems = savingsList
            .where((item) =>
                getDashboardSchemeType(item) == 'monthly' &&
                matchJoin(item.joinNo))
            .toList();
        final anytimeItems = savingsList
            .where((item) => getDashboardSchemeType(item) == 'anytime')
            .toList();

        final tabs = <_DashboardSchemeTabData>[
          _DashboardSchemeTabData(
            title: 'Daily',
            items: dailyItems,
            icon: Icons.today_rounded,
          ),
          _DashboardSchemeTabData(
            title: 'Monthly',
            items: monthlyItems,
            icon: Icons.calendar_month_rounded,
          ),
          _DashboardSchemeTabData(
            title: 'Anytime',
            items: anytimeItems,
            icon: Icons.account_balance_wallet_rounded,
          ),
        ];

        return StatefulBuilder(
          builder: (context, setTabState) {
            // The selected tab is local to this dashboard carousel. It does
            // not change the Saving Schemes section or the selected metal.
            int selectedTab = _dashboardSelectedTabIndex;
            final isMonthlyTab = selectedTab == 1;

            // Monthly tab: scheme names come from /savings/overview —
            // fetch them lazily the first time the tab is shown.
            if (isMonthlyTab) _ensureMonthlyOverviewSchemes();

            // Monthly tab: the scheme product chips come from
            // /savings/overview (level "schemes"); the selected scheme's
            // instances (level "instances") become the carousel cards.
            if (isMonthlyTab && _selectedMonthlySchemeId != null) {
              _ensureMonthlyInstances(_selectedMonthlySchemeId!);
            }

            final monthlyCards = <SavingsOverviewInstance>[
              if (isMonthlyTab &&
                  _monthlyInstancesFor == _selectedMonthlySchemeId)
                ..._monthlyInstances.where(
                  (i) => activeJoin == null || i.joinNo == activeJoin,
                ),
            ]..sort((a, b) => a.instanceNo.compareTo(b.instanceNo));

            // Daily / Anytime keep using the flat /savings/summary rows.
            final List<SavingsSummaryModel> selectedItems = isMonthlyTab
                ? const <SavingsSummaryModel>[]
                : tabs[selectedTab].items;

            final int pageCount =
                isMonthlyTab ? monthlyCards.length : selectedItems.length;
            final bool monthlyLoading = isMonthlyTab &&
                _selectedMonthlySchemeId != null &&
                _monthlyInstancesLoading;

            // Scheme name buttons + "Monthly Scheme N" instance chips
            Widget monthlySubTabs() {
              if (!isMonthlyTab) {
                return const SizedBox.shrink();
              }

              // ── Scheme names (overview "schemes" level) ──
              // Shown only when there are 2+ monthly schemes — a lone
              // scheme needs no selector.
              final schemeRow =
                  _monthlyOverviewSchemes.length <= 1
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: SizedBox(
                        height: 34,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          itemCount: _monthlyOverviewSchemes.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(width: 8),
                          itemBuilder: (context, i) {
                            final s = _monthlyOverviewSchemes[i];
                            final on = s.schemeId == _selectedMonthlySchemeId;
                            return GestureDetector(
                              onTap: () {
                                if (on) return;
                                setTabState(() {
                                  _selectedMonthlySchemeId = s.schemeId;
                                  _dashboardPage = 0;
                                  // Drop the previous scheme's instances so
                                  // the new scheme refetches on next build.
                                  _monthlyInstancesFor = null;
                                  _monthlyInstances = [];
                                  _monthlyInstancesLoading = false;
                                });
                                if (_dashboardController.hasClients) {
                                  _dashboardController.jumpToPage(0);
                                }
                              },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 180),
                                alignment: Alignment.center,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                ),
                                decoration: BoxDecoration(
                                  color: on ? _maroonLeft : Colors.white,
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: on
                                        ? _maroonLeft
                                        : const Color(0xFFE2E2E2),
                                  ),
                                ),
                                child: Text(
                                  s.schemeName.isNotEmpty
                                      ? s.schemeName
                                      : s.schemeCode,
                                  style: _poppins(
                                    11,
                                    FontWeight.w600,
                                    on
                                        ? Colors.white
                                        : const Color(0xFF555555),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    );

              if (monthlyCards.isEmpty) {
                return schemeRow;
              }

              // Instance chips ("Monthly Scheme 1", "2", ...) jump the
              // carousel to that instance's card.
              final activeChip = _dashboardPage
                  .clamp(0, monthlyCards.length - 1)
                  .toInt();

              return Column(
                children: [
                  schemeRow,
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: SizedBox(
                      height: 36,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        physics: const BouncingScrollPhysics(),
                        itemCount: monthlyCards.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (context, i) {
                          final inst = monthlyCards[i];
                          final label = inst.schemeName.isNotEmpty
                              ? inst.schemeName
                              : 'Monthly Scheme ${inst.instanceNo}';
                          final on = i == activeChip;
                          return GestureDetector(
                            onTap: () {
                              if (on) return;
                              setTabState(() {
                                _dashboardPage = i;
                              });
                              if (_dashboardController.hasClients) {
                                _dashboardController.jumpToPage(i);
                              }
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 180),
                              alignment: Alignment.center,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              decoration: BoxDecoration(
                                color: on ? _maroonLeft : Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: on
                                      ? _maroonLeft
                                      : const Color(0xFFE2E2E2),
                                ),
                              ),
                              child: Text(
                                label,
                                style: _poppins(
                                  11,
                                  FontWeight.w600,
                                  on
                                      ? Colors.white
                                      : const Color(0xFF555555),
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              );
            }

            Widget tabButton(int index) {
              final tab = tabs[index];
              final isSelected = selectedTab == index;
              final selectedColor = _maroonLeft;

              return Expanded(
                child: GestureDetector(
                  onTap: () {
                    if (selectedTab == index) return;

                    setTabState(() {
                      _dashboardSelectedTabIndex = index;
                      _dashboardPage = 0;
                    });

                    if (_dashboardController.hasClients) {
                      _dashboardController.jumpToPage(0);
                    }
                  },
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    curve: Curves.easeInOut,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 5,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? selectedColor
                          : const Color(0xFFF7F7F8),
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(
                        color: isSelected
                            ? selectedColor
                            : const Color(0xFFE9E9EC),
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          tab.icon,
                          size: 18,
                          color: isSelected ? Colors.white : Colors.black54,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          tab.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: _poppins(
                            11.5,
                            FontWeight.w700,
                            isSelected ? Colors.white : Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            if (pageCount == 0) {
              return Column(
                children: [
                  Row(
                    children: [
                      tabButton(0),
                      const SizedBox(width: 8),
                      tabButton(1),
                      const SizedBox(width: 8),
                      tabButton(2),
                    ],
                  ),
                  // Join chips only on the Monthly tab.
                  if (isMonthlyTab)
                    _dashboardJoinChips(provider, setTabState),
                  monthlySubTabs(),
                  const SizedBox(height: 12),
                  if (monthlyLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 30),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 25,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8F8F9),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xFFEDEDEF)),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          tabs[selectedTab].icon,
                          size: 30,
                          color: Colors.grey.shade400,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'No ${isMonthlyTab ? 'Monthly Scheme' : tabs[selectedTab].title} savings found',
                          textAlign: TextAlign.center,
                          style: _poppins(
                            13,
                            FontWeight.w600,
                            Colors.grey.shade700,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          'Your ${tabs[selectedTab].title.toLowerCase()} savings will appear here.',
                          textAlign: TextAlign.center,
                          style: _poppins(
                            11,
                            FontWeight.w400,
                            Colors.grey.shade500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            }

            return Column(
              children: [
                Row(
                  children: [
                    tabButton(0),
                    const SizedBox(width: 8),
                    tabButton(1),
                    const SizedBox(width: 8),
                    tabButton(2),
                  ],
                ),
                // Join chips only on the Monthly tab.
                if (isMonthlyTab)
                  _dashboardJoinChips(provider, setTabState),
                monthlySubTabs(),
                const SizedBox(height: 12),
                SizedBox(
                  height: 250,
                  child: PageView.builder(
                    key: ValueKey(
                      'dashboard-tab-$selectedTab-'
                      '${isMonthlyTab ? (_selectedMonthlySchemeId ?? '') : ''}',
                    ),
                    controller: _dashboardController,
                    itemCount: pageCount,
                    onPageChanged: (index) {
                      setTabState(() {
                        _dashboardPage = index;
                      });
                    },
                    itemBuilder: (context, index) {
                      return isMonthlyTab
                          ? _dashboardInstanceCard(
                              context,
                              monthlyCards[index],
                            )
                          : _dashboardCard(context, selectedItems[index]);
                    },
                  ),
                ),
                const SizedBox(height: 10),
                _dotIndicator(
                  count: pageCount,
                  currentPage: _dashboardPage
                      .clamp(0, pageCount - 1)
                      .toInt(),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// Join filter chips above the dashboard tabs ("All" / "1st time
  /// joined" / "2nd time joined" ...). Counts come from
  /// /savings/summary `joinTabs` — always the UNFILTERED counts.
  Widget _dashboardJoinChips(
    SavingsProvider provider,
    StateSetter setTabState,
  ) {
    final tabs = provider.joinTabs;
    if (tabs.isEmpty) return const SizedBox.shrink();

    // Only a 2nd-or-later join gets a chip (e.g. "2nd time joined"
    // alone). A lone 1st join is hidden and everything is shown.
    final latestJoinNo = tabs.fold<int>(
      0,
      (m, t) => t.joinNo > m ? t.joinNo : m,
    );
    if (latestJoinNo <= 1) return const SizedBox.shrink();

    final activeJoin = latestJoinNo;
    final entries = <({int? joinNo, String label, int count})>[
      for (final t in tabs)
        if (t.joinNo == latestJoinNo)
          (
            joinNo: t.joinNo,
            label: t.joinLabel,
            count: t.count,
          ),
    ];
    if (entries.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 4),
      child: SizedBox(
        height: 32,
        child: ListView.separated(
          scrollDirection: Axis.horizontal,
          physics: const BouncingScrollPhysics(),
          itemCount: entries.length,
          separatorBuilder: (_, __) => const SizedBox(width: 8),
          itemBuilder: (context, i) {
            final e = entries[i];
            final on = e.joinNo == activeJoin;
            return GestureDetector(
              onTap: () {
                setTabState(() {
                  _dashboardPage = 0;
                });
                if (_dashboardController.hasClients) {
                  _dashboardController.jumpToPage(0);
                }
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                decoration: BoxDecoration(
                  color: on ? _maroonLeft : Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: on ? _maroonLeft : const Color(0xFFE2E2E2),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      e.label.isEmpty ? 'Join ${e.joinNo}' : e.label,
                      style: _poppins(
                        11,
                        FontWeight.w600,
                        on ? Colors.white : const Color(0xFF555555),
                      ),
                    ),
                    const SizedBox(width: 5),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: on ? Colors.white24 : const Color(0xFFEEEEEE),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${e.count}',
                        style: _poppins(
                          9,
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
      ),
    );
  }

  Widget _dashboardCard(BuildContext context, SavingsSummaryModel data) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: data.assetType.toLowerCase() == "silver"
              ? [const Color(0xFF485563), const Color(0xFF29323C)]
              : [_maroonRight, _maroonLeft],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          /// TOP SECTION
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      data.name,
                      style: _poppins(16, FontWeight.w700, Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'ID: ${data.schemeId}',
                      style: _poppins(10, FontWeight.w400, Colors.white70),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    children: [
                      Image.asset(
                        'assets/images/logo.png',
                        width: 18,
                        height: 18,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'SRI KAMALAM',
                        style: _poppins(9, FontWeight.w600, Colors.white70),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.only(right: 4),
                        decoration: BoxDecoration(
                          color: data.status == "completed"
                              ? Colors.green
                              : Colors.orange,
                          shape: BoxShape.circle,
                        ),
                      ),
                      Text(
                        data.status.toUpperCase(),
                        style: _poppins(10, FontWeight.w700, Colors.white),
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 12),

          /// STATS
          Row(
            children: [
              Expanded(
                child: _glassStat(
                  'Weight Saved',
                  '${(data.totalGoldAccumulated * (1 - 0.03)).toStringAsFixed(4)} g',
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _glassStat(
                  'Benefit Earned',
                  '${data.benefitEarned.toStringAsFixed(4)} g',
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _glassStat(
                  'Rewards Earned',
                  '${data.rewardsEarned.toStringAsFixed(4)} g',
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          /// DIVIDER
          Container(height: 1, color: Colors.white.withValues(alpha: 0.2)),

          const SizedBox(height: 12),

          /// BOTTOM SECTION
          Row(
            children: [
              /// LEFT
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Total ${data.assetType} Saved',
                        style: _poppins(10, FontWeight.w500, Colors.white70),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${(data.totalGoldAccumulated).toStringAsFixed(4)} g',
                      style: _poppins(22, FontWeight.w800, Colors.white),
                    ),
                  ],
                ),
              ),

              /// RIGHT
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Scheme',
                      style: _poppins(9, FontWeight.w400, Colors.white70),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      data.schemeName,
                      textAlign: TextAlign.end,
                      style: _poppins(11, FontWeight.w600, Colors.white),
                    ),
                    const SizedBox(height: 6),
                    if (data.targetAchievedPercentage > 0)
                      Text(
                        'Target Achieved',
                        style: _poppins(10, FontWeight.w600, Colors.white),
                      ),
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          /// PROGRESS
          if (data.targetAchievedPercentage > 0)
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: data.targetAchievedPercentage / 100,
                      minHeight: 5,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation(
                        Color(0xFF2ECC71),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${(data.targetAchievedPercentage > 100 ? 100 : data.targetAchievedPercentage).toStringAsFixed(0)}%',
                  style: _poppins(10, FontWeight.w700, Colors.white),
                ),
              ],
            ),
        ],
      ),
    );
  }

  /// Dashboard card for one monthly scheme instance, built from the
  /// /savings/overview "instances" level (Monthly Scheme 1, 2, ...).
  Widget _dashboardInstanceCard(
    BuildContext context,
    SavingsOverviewInstance d,
  ) {
    final scheme = _selectedMonthlyScheme;
    final isSilver = scheme?.assetType.toLowerCase() == 'silver';
    final duration = scheme?.durationMonths ?? 0;
    final progress = duration > 0
        ? ((duration - d.remainingMonths) / duration).clamp(0.0, 1.0)
        : 0.0;
    final maturity = d.maturityDate == null
        ? ''
        : 'Matures ${DateFormat('dd MMM yy').format(d.maturityDate!)}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: isSilver
              ? [const Color(0xFF485563), const Color(0xFF29323C)]
              : [_maroonRight, _maroonLeft],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          /// TOP SECTION
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      d.schemeName.isNotEmpty
                          ? d.schemeName
                          : 'Monthly Scheme ${d.instanceNo}',
                      style: _poppins(16, FontWeight.w700, Colors.white),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'ID: ${d.savingsId}',
                      style: _poppins(10, FontWeight.w400, Colors.white70),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    children: [
                      Image.asset(
                        'assets/images/logo.png',
                        width: 18,
                        height: 18,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'SRI KAMALAM',
                        style: _poppins(9, FontWeight.w600, Colors.white70),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        margin: const EdgeInsets.only(right: 4),
                        decoration: BoxDecoration(
                          color: d.status == 'completed'
                              ? Colors.green
                              : Colors.orange,
                          shape: BoxShape.circle,
                        ),
                      ),
                      Text(
                        (d.statusLabel.isNotEmpty
                                ? d.statusLabel
                                : d.status)
                            .toUpperCase(),
                        style: _poppins(10, FontWeight.w700, Colors.white),
                      ),
                    ],
                  ),
                  if (d.paidThisMonth) ...[
                    const SizedBox(height: 3),
                    Text(
                      'PAID THIS MONTH',
                      style: _poppins(8, FontWeight.w600, Colors.greenAccent),
                    ),
                  ],
                ],
              ),
            ],
          ),

          const SizedBox(height: 12),

          /// STATS
          Row(
            children: [
              Expanded(
                child: _glassStat(
                  'Gold Saved',
                  '${d.totalGold.toStringAsFixed(4)} g',
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _glassStat(
                  'Amount Saved',
                  '₹${formatIndianCurrency(d.totalSavedAmount)}',
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _glassStat(
                  'Months Left',
                  '${d.remainingMonths}',
                ),
              ),
            ],
          ),

          const SizedBox(height: 12),

          /// DIVIDER
          Container(height: 1, color: Colors.white.withValues(alpha: 0.2)),

          const SizedBox(height: 12),

          /// BOTTOM SECTION
          Row(
            children: [
              /// LEFT
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        'Total ${scheme?.assetType ?? 'gold'} Saved',
                        style: _poppins(10, FontWeight.w500, Colors.white70),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      '${d.totalGold.toStringAsFixed(4)} g',
                      style: _poppins(22, FontWeight.w800, Colors.white),
                    ),
                  ],
                ),
              ),

              /// RIGHT
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      'Scheme',
                      style: _poppins(9, FontWeight.w400, Colors.white70),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      scheme?.schemeName ?? '',
                      textAlign: TextAlign.end,
                      style: _poppins(11, FontWeight.w600, Colors.white),
                    ),
                    if (maturity.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        maturity,
                        textAlign: TextAlign.end,
                        style: _poppins(10, FontWeight.w500, Colors.white70),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),

          const SizedBox(height: 10),

          /// PROGRESS (months elapsed of the scheme duration)
          if (duration > 0)
            Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: progress,
                      minHeight: 5,
                      backgroundColor: Colors.white24,
                      valueColor: const AlwaysStoppedAnimation(
                        Color(0xFF2ECC71),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${(progress * 100).toStringAsFixed(0)}%',
                  style: _poppins(10, FontWeight.w700, Colors.white),
                ),
              ],
            ),
        ],
      ),
    );
  }

  Widget _glassStat(String title, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
      ),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: _poppins(9, FontWeight.w400, Colors.white70),
          ),
          const SizedBox(height: 4),
          Text(value, style: _poppins(11, FontWeight.w700, Colors.white)),
        ],
      ),
    );
  }

  // ============================================================
  // SAVING SCHEMES  -  Gold / Silver dropdown
  // ============================================================

  /// Small dropdown (Gold / Silver) shown next to "Saving Schemes".
  Widget _metalDropdown() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF4F7),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _isSilverSelected ? Colors.grey.shade500 : _maroonLeft,
          width: 1.2,
        ),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _selectedMetal,
          isDense: true,
          dropdownColor: Colors.white,
          borderRadius: BorderRadius.circular(14),
          icon: Icon(
            Icons.keyboard_arrow_down_rounded,
            color: _isSilverSelected ? Colors.grey.shade700 : _maroonLeft,
          ),
          items: [
            for (final m in _metals)
              DropdownMenuItem<String>(
                value: m,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 10,
                      height: 10,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: m == 'Silver'
                            ? const Color(0xFFB0B7C3)
                            : const Color(0xFFD4AF37),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      m,
                      style: _poppins(
                        13,
                        FontWeight.w600,
                        const Color(0xFF1A1A1A),
                      ),
                    ),
                  ],
                ),
              ),
          ],
          onChanged: (v) {
            if (v == null || v == _selectedMetal) return;
            setState(() => _selectedMetal = v);
            // Load this metal's transactions for the "already paid" check.
            context.read<SavingsHistoryProvider>().fetchSavingsHistory(
              v.toLowerCase(),
            );
          },
        ),
      ),
    );
  }

  /// Live data carousel for Gold and Silver prices.
  Widget _metalDataCard() {
    return Consumer<GoldPriceProvider>(
      builder: (context, provider, child) {
        return Column(
          children: [
            SizedBox(
              height: 90,
              child: PageView.builder(
                controller: _metalController,
                itemCount: 2,
                onPageChanged: (i) {
                  setState(() {
                    _metalPage = i;
                  });
                },
                itemBuilder: (context, index) {
                  final isSilver = index == 1;

                  final num base = isSilver
                      ? (provider.silverData?.sellPrice ?? 0)
                      : (provider.goldData?.sellPrice ?? 0);
                  final String date =
                      (isSilver
                          ? provider.silverData?.date
                          : provider.goldData?.date) ??
                      '';
                  final String time =
                      (isSilver
                          ? provider.silverData?.time
                          : provider.goldData?.time) ??
                      '';
                  final stamp = '$date $time'.trim();

                  final num price = isSilver
                      ? base
                      : _goldPriceFor(base, _selectedKarat);
                  final label = isSilver
                      ? '999 Live Silver Rate'
                      : '$_selectedKarat Live Gold Rate';

                  return Container(
                    margin: const EdgeInsets.symmetric(horizontal: 2),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    decoration: BoxDecoration(
                      color: isSilver
                          ? const Color(0xFFF4F5F7)
                          : const Color(0xFFF8F1E5),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: isSilver
                            ? const Color(0xFFD7DCE2)
                            : const Color(0xFFE9DAB8),
                      ),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 46,
                          height: 46,
                          padding: const EdgeInsets.all(9),
                          decoration: BoxDecoration(
                            color: isSilver
                                ? const Color(0xFFE2E6EC)
                                : const Color(0xFFF2DA96),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Image.asset(
                            isSilver
                                ? 'assets/images/img10.png'
                                : 'assets/images/img11.png',
                            fit: BoxFit.contain,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                label,
                                style: _poppins(
                                  12,
                                  FontWeight.w500,
                                  const Color(0xFF6F6F6F),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '₹${formatIndianCurrency(price)}',
                                    style: _poppins(
                                      22,
                                      FontWeight.w700,
                                      const Color(0xFF101010),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  Padding(
                                    padding: const EdgeInsets.only(bottom: 2),
                                    child: Text(
                                      '/gram',
                                      style: _poppins(
                                        12,
                                        FontWeight.w500,
                                        const Color(0xFF7B7B7B),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              if (stamp.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Row(
                                  children: [
                                    Container(
                                      height: 7,
                                      width: 7,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFF18C45C),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Flexible(
                                      child: Text(
                                        'Updated $stamp',
                                        overflow: TextOverflow.ellipsis,
                                        style: _poppins(
                                          10.5,
                                          FontWeight.w400,
                                          const Color(0xFF888888),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 10),
            _dotIndicator(count: 2, currentPage: _metalPage),
          ],
        );
      },
    );
  }

  /// Active schemes (isActive == true) that belong to the metal selected in
  /// the dropdown. Inactive schemes are never shown.
  List<dynamic> _schemesForSelectedMetal(SchemeProvider provider) {
    final metal = _selectedMetal.toLowerCase();
    return provider.schemes
        .where(
          (s) =>
              s.assetType.toString().toLowerCase() == metal &&
              s.isActive == true,
        )
        .toList();
  }

  /// Which card a scheme belongs to: 'daily' / 'monthly' / 'anytime'.
  /// Uses the backend `schema_type`. Old schemes (schema_type "gold" or
  /// "silver") fall back to the name, and then to 'daily'.
  String _typeOf(dynamic s) {
    final t = s.schemaType.toString().toLowerCase();
    if (t == 'daily' || t == 'monthly' || t == 'anytime') return t;
    final n = s.name.toString().toLowerCase();
    if (n.contains('monthly')) return 'monthly';
    if (n.contains('anytime')) return 'anytime';
    return 'daily';
  }

  /// Duration in months (durationMonths, else durationDays / 30, else 11).
  int _monthsOf(dynamic s) {
    final int m = (s.durationMonths ?? 0) as int;
    if (m > 0) return m;
    final int d = (s.durationDays ?? 0) as int;
    return d >= 30 ? (d / 30).round() : 11;
  }

  /// "22K gold" / "18K gold" / "silver" - shown inside the card text.
  String _assetLabel(dynamic s) {
    final p = (s.purity ?? '').toString().trim();
    if (_isSilverSelected || p.isEmpty) return _selectedMetal.toLowerCase();
    return '${p.toUpperCase()} gold';
  }

  /// Purity of a scheme ("18k" / "22k" / "24k"), or null if not available.
  String? _purityOfScheme(dynamic s) {
    try {
      final p = s.purity;
      if (p == null) return null;
      final text = p.toString().trim();
      return text.isEmpty ? null : text;
    } catch (_) {
      return null; // model has no purity field
    }
  }

  /// All schemes of one type (daily / monthly / anytime),
  /// sorted by minimum amount - lowest first.
  List<dynamic> _schemesOfType(List<dynamic> schemes, String type) {
    final list = schemes.where((s) => _typeOf(s) == type).toList();
    list.sort((a, b) {
      final num x = (a.minDailyDeposit ?? 0) as num;
      final num y = (b.minDailyDeposit ?? 0) as num;
      return x.compareTo(y);
    });
    return list;
  }

  // ============================================================
  // ONE PAYMENT PER PERIOD  (Daily = once a day, Monthly = once a month)
  // ============================================================

  /// Reads a field that may not exist on the model. Returns null if missing.
  dynamic _tryField(dynamic Function() read) {
    try {
      return read();
    } catch (_) {
      return null;
    }
  }

  DateTime? _asDate(dynamic v) {
    if (v == null) return null;
    if (v is DateTime) return v.toLocal();
    return DateTime.tryParse(v.toString())?.toLocal();
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  bool _isSameMonth(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month;

  /// Does this history row belong to the given scheme?
  bool _txMatchesScheme(dynamic tx, dynamic scheme) {
    final txScheme = (_tryField(() => tx.schemeId) ?? '').toString().trim();
    final ids = <String>{
      (_tryField(() => scheme.id) ?? '').toString().trim(),
      (_tryField(() => scheme.schemeId) ?? '').toString().trim(),
    }..remove('');
    if (txScheme.isNotEmpty && ids.contains(txScheme)) return true;

    final txName = (_tryField(() => tx.schemeName) ?? '')
        .toString()
        .trim()
        .toLowerCase();
    final name = (_tryField(() => scheme.name) ?? '')
        .toString()
        .trim()
        .toLowerCase();
    return txName.isNotEmpty && txName == name;
  }

  /// Date of the last SUCCESSFUL payment of a scheme (or null).
  /// 1) uses a field on the scheme if your API sends one,
  /// 2) otherwise looks at the user's transaction history.
  DateTime? _lastSuccessfulPayment(dynamic scheme) {
    DateTime? last;

    void keepLatest(DateTime? d) {
      if (d == null) return;
      if (last == null || d.isAfter(last!)) last = d;
    }

    // 1) fields that may exist on the scheme model
    keepLatest(_asDate(_tryField(() => scheme.lastPaymentDate)));
    keepLatest(_asDate(_tryField(() => scheme.lastPaidAt)));
    keepLatest(_asDate(_tryField(() => scheme.lastPaymentAt)));
    keepLatest(_asDate(_tryField(() => scheme.lastDepositDate)));

    // 2) transaction history (success only)
    final List<dynamic> txs = context
        .read<SavingsHistoryProvider>()
        .transactions;
    for (final tx in txs) {
      final status = (_tryField(() => tx.paymentStatus) ?? '')
          .toString()
          .toLowerCase();
      if (status != 'success') continue;
      if (!_txMatchesScheme(tx, scheme)) continue;
      keepLatest(_asDate(_tryField(() => tx.createdAt)));
    }
    return last;
  }

  /// true  -> Daily/Anytime already paid today / Monthly already paid
  ///          this month. Monthly is checked per instance on the card.
  bool _alreadyPaidThisPeriod(dynamic scheme) {
    if (scheme.joined != true) return false;
    final type = _typeOf(scheme);
    if (type != 'daily' && type != 'monthly' && type != 'anytime') {
      return false;
    }

    final last = _lastSuccessfulPayment(scheme);
    if (last == null) return false;

    final now = DateTime.now();
    // Daily & Anytime = once a day; Monthly = once a month.
    return type == 'monthly' ? _isSameMonth(last, now) : _isSameDay(last, now);
  }

  String _paidLabel(dynamic scheme) =>
      _typeOf(scheme) == 'monthly' ? 'Paid This Month' : 'Paid Today';

  String _paidMessage(dynamic scheme) => _typeOf(scheme) == 'monthly'
      ? 'This month\'s payment is already done. You can pay again next month.'
      : 'Today\'s payment is already done. You can pay again tomorrow.';

  /// "Dec 2026" style label.
  String _monthLabel(DateTime d) {
    const names = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${names[d.month - 1]} ${d.year}';
  }

  // ============================================================
  // CLOSED SCHEMES  (status comes from fetchSavingsDetails)
  //   status == "active"      -> JOINED badge + PAY NOW works
  //   any other status        -> CLOSED badge + button "Closed" (blocked)
  // ============================================================

  String _normStatus(dynamic v) => (v ?? '').toString().trim().toLowerCase();

  /// The user's rows from /savings/summary that belong to the monthly
  /// [scheme] (one row = one "Monthly Scheme N" instance), oldest first.
  /// Matches on the scheme id / schemeObjectId. If the app has only ONE
  /// monthly scheme for the selected metal, every monthly row of that metal
  /// belongs to it, so it is used as a fallback.
  List<SavingsSummaryModel> _monthlySavingsOf(
    dynamic scheme, {
    bool soleMonthlyScheme = false,
  }) {
    final List<dynamic> savings = context.read<SavingsProvider>().savingsList;
    if (savings.isEmpty) return const [];

    // Match on every id the backend may send: Mongo _id, the "SCH-..."
    // display code (schemeCode) and schemeId.
    final ids = <String>{
      (_tryField(() => scheme.id) ?? '').toString().trim(),
      (_tryField(() => scheme.schemeId) ?? '').toString().trim(),
      (_tryField(() => scheme.schemeCode) ?? '').toString().trim(),
    }..remove('');
    final metal = _selectedMetal.toLowerCase();

    // Name fallback: the backend appends " N" to schemeName for monthly
    // instances ("Monthly Test 2" -> base "Monthly Test"), same rule the
    // monthly scheme form uses.
    String baseName(String n) =>
        n.trim().toLowerCase().replaceAll(RegExp(r'\s+\d+$'), '');
    final schemeBase = baseName(
      (_tryField(() => scheme.name) ?? '').toString(),
    );

    final rows = <SavingsSummaryModel>[];
    for (final item in savings) {
      if (item is! SavingsSummaryModel) continue;
      if (item.assetType.toString().toLowerCase() != metal) continue;

      final dynamic d = item;
      final rowSchemeIds = <String>{
        item.schemeId.trim(),
        (_tryField(() => d.schemeObjectId) ?? '').toString().trim(),
        (_tryField(() => d.schemeCode) ?? '').toString().trim(),
      }..remove('');
      final matchesId = rowSchemeIds.any(ids.contains);

      // The row carries scheme ids that belong to a DIFFERENT scheme
      // product -> it is not this scheme's instance, even when the
      // (base) name looks the same. The backend names monthly
      // instances "<schemeName> N", so name matching alone collides
      // across scheme products (e.g. a newly added scheme).
      final idsConflict =
          ids.isNotEmpty && rowSchemeIds.isNotEmpty && !matchesId;

      final type =
          (_tryField(() => d.schemeType) ?? _tryField(() => d.schemaType) ?? '')
              .toString()
              .toLowerCase();
      final looksMonthly =
          type == 'monthly' ||
          (type.isEmpty && item.schemeName.toLowerCase().contains('monthly'));

      final matchesName =
          looksMonthly &&
          schemeBase.isNotEmpty &&
          baseName(item.schemeName) == schemeBase;

      if (matchesId ||
          (!idsConflict &&
              (matchesName || (soleMonthlyScheme && looksMonthly)))) {
        rows.add(item);
      }
    }

    rows.sort((a, b) {
      final an = a.instanceNo ?? 1 << 30;
      final bn = b.instanceNo ?? 1 << 30;
      if (an != bn) return an.compareTo(bn);
      return a.startDate.compareTo(b.startDate);
    });
    return rows;
  }

  /// The savings id of a /savings/summary row (e.g. "SAV000010").
  /// Falls back to the UserSavings _id if the model has no `savingsId`.
  String? _savingsIdOf(SavingsSummaryModel row) {
    final dynamic r = row;
    final id = (_tryField(() => r.savingsId) ?? '').toString().trim();
    if (id.isNotEmpty) return id;
    return row.userSavingsObjectId;
  }

  /// The id POST /api/v1/monthly/pay expects as `userSavingsId`:
  /// the UserSavings Mongo _id (userSavingsObjectId). The "SAV..." code
  /// is only a fallback when the backend did not send the object id.
  String? _monthlyUserSavingsId(SavingsSummaryModel row) {
    final id = row.userSavingsObjectId.trim();
    if (id.isNotEmpty) return id;
    return _savingsIdOf(row);
  }

  /// JOIN NOW / PAY NOW button.
  ///  - Mobile missing (null / empty) -> KYC screen first.
  ///  - Mobile present              -> payment screen directly (no KYC).
  ///  - Schemes are never "closed" here -> payment is always allowed.
  Future<void> _startScheme(
    dynamic scheme, {
    int? schemeInstance,
    String? savingsId,
  }) async {
    final isSilver = scheme.assetType.toString().toLowerCase() == 'silver';

    // Fresh user data so the mobile check is up to date.
    final userProvider = Provider.of<UserProvider>(context, listen: false);
    await userProvider.fetchUser();
    final mobile = userProvider.user?.mobile.trim() ?? '';

    // Mobile missing -> KYC flow, but only ONCE per install.
    // If the user already saw KYC (and skipped / never paid),
    // don't push them to it again — go straight to payment.
    if (mobile.isEmpty && !(await LocalStorage.wasKycPrompted())) {
      await LocalStorage.markKycPrompted();
      if (!mounted) return;
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => KYCScreen(
            isSilverScheme: isSilver,
            schemeId: scheme.id,
            name: scheme.name,
            maturityDate: scheme.maturityDate,
          ),
        ),
      );
      return;
    }

    // Mobile present -> payment screen (same guards as a joined scheme)

    // ✅ Daily & Anytime = one payment a day AND not before the
    //    instance's Date of Joining (passbook `startDate` from
    //    /savings/summary). Monthly = one payment per instance per
    //    month (blocked on the card via paidThisMonth / canPayThisMonth).
    final schemeType = _typeOf(scheme);
    if (schemeType == 'daily' || schemeType == 'anytime') {
      // Joining-date guard: payments start only from the join date.
      final rows = _monthlySavingsOf(scheme);
      final joinDate = rows.isEmpty ? null : rows.first.startDate;
      if (joinDate != null) {
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final join =
            DateTime(joinDate.year, joinDate.month, joinDate.day);
        if (join.isAfter(today)) {
          if (!mounted) return;
          ScaffoldMessenger.of(context)
            ..hideCurrentSnackBar()
            ..showSnackBar(
              SnackBar(
                content: Text(
                  'Payments start from your joining date '
                  '(${joinDate.day} ${_monthLabel(joinDate)}).',
                ),
              ),
            );
          return;
        }
      }
    }

    if ((schemeType == 'daily' || schemeType == 'anytime') &&
        _alreadyPaidThisPeriod(scheme)) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(_paidMessage(scheme))));
      return;
    }

    if (!mounted) return;
    Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => DidigoldScreen(
              isSilverScheme: isSilver,
              schemeId: scheme.id,
              name: scheme.name,
              maturityDate: scheme.maturityDate,
              purity: _purityOfScheme(scheme),
              schemeInstance: schemeInstance,
              savingsId: savingsId,
            ),
          ),
        )
        .then((_) {
          // Refresh so the button shows "Paid" right after a payment.
          if (mounted) _loadAll();
        });
  }

  /// KNOW MORE button -> About screen.
  void _knowMoreScheme({
    required dynamic scheme,
    required String title,
    required List<String> points,
  }) {
    final isSilver = scheme.assetType.toString().toLowerCase() == 'silver';

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AboutDigigoldScreen(
          scheme: AboutSchemeData(
            backgroundImage: isSilver
                ? 'assets/images/img27.png'
                : 'assets/images/img13.png',
            sideImage: isSilver
                ? 'assets/images/img10.png'
                : 'assets/images/img9.png',
            label: isSilver ? 'DigiSilver Savings' : 'DigiGold Savings',
            title: title,
            point1: points[0],
            point2: points[1],
            point3: points[2],
            schemeId: scheme.id,
            name: scheme.name,
            isSilverScheme: isSilver,
            minAmount: scheme.minDailyDeposit,
            durationDays: scheme.durationDays,
            lockInPeriod: scheme.lockInPeriod,
            maturityDate: scheme.maturityDate,
          ),
        ),
      ),
    );
  }

  /// Puts several scheme cards next to each other (swipe sideways) with
  /// dot indicators below. The next card peeks in from the right.
  Widget _sideBySideCards(BuildContext context, List<Widget> cards) {
    return _SideBySideCards(
      cards: cards,
      activeColor: _isSilverSelected ? _silverDark : _maroonLeft,
    );
  }

  /// Daily / Monthly / Anytime cards for the metal chosen in the dropdown.
  /// Only ACTIVE schemes coming from the backend are shown. There are no
  /// static / default cards any more: no data -> no card.
  Widget _savingSchemeTypeCards(BuildContext context) {
    return Consumer<SchemeProvider>(
      builder: (context, provider, child) {
        if (provider.isLoading) {
          return const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: CircularProgressIndicator()),
          );
        }

        // Rebuild when the transaction history changes (paid / not paid).
        context.watch<SavingsHistoryProvider>();
        // Rebuild when the savings status changes (active / closed).
        context.watch<SavingsProvider>();

        final isSilver = _isSilverSelected;

        // Only schemes with isActive == true for the selected metal.
        final schemes = _schemesForSelectedMetal(provider);

        // Schemes for each card (backend data).
        final List<dynamic> dailySchemes = _schemesOfType(schemes, 'daily');
        final List<dynamic> monthlySchemes = _schemesOfType(schemes, 'monthly');
        final List<dynamic> anytimeSchemes = _schemesOfType(schemes, 'anytime');

        if (dailySchemes.isEmpty &&
            monthlySchemes.isEmpty &&
            anytimeSchemes.isEmpty) {
          return Container(
            width: double.infinity,
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: const Color(0xFFF7F7F7),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Text(
              'No $_selectedMetal schemes available right now',
              textAlign: TextAlign.center,
              style: _poppins(13, FontWeight.w500, Colors.grey.shade600),
            ),
          );
        }

        // Colours change with the selected metal.
        final darkGradient = isSilver
            ? const [Color(0xFF485563), Color(0xFF29323C)]
            : const [Color(0xFF8A0A2A), Color(0xFFD1004B)];
        final lightGradient = isSilver
            ? const [Color(0xFFF4F5F7), Color(0xFFD5DAE1)]
            : const [Color(0xFFFFF6DE), Color(0xFFF7DC93)];
        final accent = isSilver ? _silverDark : _maroonLeft;
        final lightAccent = isSilver ? _silverDark : const Color(0xFF8A0A2A);
        final lightButton = isSilver
            ? const [Color(0xFF485563), Color(0xFF29323C)]
            : const [_maroonRight, _maroonLeft];

        // ── One DAILY card per scheme ──
        Widget buildDaily(dynamic d) {
          final paid = _alreadyPaidThisPeriod(d);
          final dailyPoints = [
            'Start from as low as ₹${d.minDailyDeposit}',
            'Automatic daily savings',
            'Flexible & secure',
          ];
          return _schemeTypeCard(
            title: 'Daily $_selectedMetal Scheme',
            description:
                'Save a small amount daily to build your ${_assetLabel(d)} savings.',
            points: dailyPoints,
            buttonText: paid
                ? _paidLabel(d)
                : (d.joined == true ? 'Pay Now' : 'Join Now'),
            isJoined: d.joined == true,
            disabled: paid,
            icon: Icons.savings_outlined,
            illustration: 'assets/images/scheme_daily.png',
            gradient: darkGradient,
            lightCard: false,
            accent: accent,
            buttonGradient: lightButton,
            onTap: () => _startScheme(d),
            onKnowMore: () => _knowMoreScheme(
              scheme: d,
              title: 'Daily $_selectedMetal Scheme',
              points: dailyPoints,
            ),
          );
        }

        // ── ONE MONTHLY card per scheme ──
        // Inside the card: a horizontal scroll list of the user's instances
        // (rows of /savings/summary). The selected instance decides which
        // savings id is sent when Pay Now is tapped.
        Widget buildMonthly(dynamic m) {
          final allRows = _monthlySavingsOf(
            m,
            soleMonthlyScheme: monthlySchemes.length == 1,
          );

          // Pay Now selector: only the CURRENT cycle — previous join
          // cycles (history) and closed/cancelled records are hidden.
          // `allRows` still counts every enrollment for nextNo.
          final rows = allRows
              .where((r) {
                if (!r.isCurrentCycle) return false;
                final s = r.status.toLowerCase();
                return s != 'closed' && s != 'cancelled';
              })
              .toList();

          // Next "Monthly Scheme N": counts only the visible
          // current-cycle instances (hidden history/cycles excluded).
          final nextNo = rows.length + 1;

          // Selected instance = tapped chip, else the first one.
          final storedId = _monthlySchemeInstances[m.id.toString()];
          SavingsSummaryModel? selectedRow;
          for (final r in rows) {
            if (r.userSavingsObjectId == storedId) {
              selectedRow = r;
              break;
            }
          }
          selectedRow ??= rows.isEmpty ? null : rows.first;
          final row = selectedRow;

          final months = _monthsOf(m);
          final monthlyPoints = [
            'Invest ₹${m.minDailyDeposit} monthly for $months months',
            'One time lock-in period',
            'Higher ${_assetLabel(m)} savings',
          ];

          final isJoined = row != null || m.joined == true;

          return _schemeTypeCard(
            title: 'Monthly $_selectedMetal Scheme',
            description:
                'One time payment for $months months with lock-in period.',
            points: monthlyPoints,
            buttonText: isJoined ? 'Pay Now' : 'Join Now',
            isJoined: isJoined,
            icon: Icons.calendar_month_rounded,
            illustration: 'assets/images/scheme_monthly.png',
            gradient: lightGradient,
            lightCard: true,
            accent: lightAccent,
            buttonGradient: lightButton,
            // Scrollable list of the user's schemes, inside the card.
            extraContent: rows.isEmpty
                ? null
                : _monthlySchemeSelector(m, lightAccent, rows, row),
            // Extra button that opens the monthly scheme form (new instance).
            showMonthlySchemeButton: isJoined,
            monthlySchemeButtonText: 'Monthly Scheme $nextNo',
            onMonthlyScheme: () async {
              // Form returns the picked scheme + "Monthly Scheme N" number.
              final selection = await Navigator.of(context)
                  .push<MonthlySchemeSelection>(
                    MaterialPageRoute(
                      builder: (_) => MonthlySchemeFormScreen(
                        preselectedSchemeId: m.id.toString(),
                        // Same "Monthly Scheme N" number as the card
                        // button — keeps both sides in sync.
                        preselectedInstance: nextNo,
                      ),
                    ),
                  );
              if (selection == null || !mounted) return;

              final s = selection.scheme;
              Navigator.of(context)
                  .push(
                    MaterialPageRoute(
                      builder: (_) => DidigoldScreen(
                        isSilverScheme: s.assetType.toLowerCase() == 'silver',
                        schemeId: s.id,
                        name: s.name,
                        maturityDate: s.maturityDate,
                        purity: _purityOfScheme(s),
                        schemeInstance: selection.instance,
                      ),
                    ),
                  )
                  .then((_) {
                    if (mounted) _loadAll();
                  });
            },
            onTap: () {
              // Pay Now -> send the SELECTED instance's savings id.
              // No instance -> new enrollment (no savings id).
              _startScheme(
                m,
                schemeInstance: row?.instanceNo,
                // /monthly/pay needs the UserSavings _id, not "SAV...".
                savingsId: row == null ? null : _monthlyUserSavingsId(row),
              );
            },
            // The card icon opens the paid-instances popup instead.
            onIconTap: () => _showMonthlyStatusPopup(m),
            onKnowMore: () => _knowMoreScheme(
              scheme: m,
              title: 'Monthly $_selectedMetal Scheme',
              points: monthlyPoints,
            ),
          );
        }

        // ── One ANYTIME card per backend scheme (no static default) ──
        Widget buildAnytime(dynamic a) {
          final paid = _alreadyPaidThisPeriod(a);
          final anytimePoints = [
            'Start from as low as ₹${a.minDailyDeposit}',
            'No fixed schedule',
            'Grow your ${_assetLabel(a)} savings',
          ];
          return _schemeTypeCard(
            title: 'Anytime $_selectedMetal Scheme',
            description: 'Save at your convenience with flexible deposits.',
            points: anytimePoints,
            buttonText: paid
                ? _paidLabel(a)
                : (a.joined == true ? 'Pay Now' : 'Join Now'),
            isJoined: a.joined == true,
            disabled: paid,
            icon: Icons.account_balance_wallet_rounded,
            illustration: 'assets/images/scheme_anytime.png',
            gradient: darkGradient,
            lightCard: false,
            accent: accent,
            buttonGradient: lightButton,
            // Joined -> payment screen.
            // Not joined -> KYC screen (first time only).
            onTap: () => _startScheme(a),
            onKnowMore: () => _knowMoreScheme(
              scheme: a,
              title: 'Anytime $_selectedMetal Scheme',
              points: anytimePoints,
            ),
          );
        }

        final cards = <Widget>[];

        // One card -> full width. Two or more -> side by side with dots.
        // An empty section adds nothing.
        void addSection(List<Widget> section) {
          if (section.isEmpty) return;
          if (cards.isNotEmpty) cards.add(const SizedBox(height: 14));
          cards.add(
            section.length == 1
                ? section.first
                : _sideBySideCards(context, section),
          );
        }

        addSection([for (final d in dailySchemes) buildDaily(d)]);
        addSection([for (final m in monthlySchemes) buildMonthly(m)]);
        addSection([for (final a in anytimeSchemes) buildAnytime(a)]);

        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 250),
          child: Column(key: ValueKey(_selectedMetal), children: cards),
        );
      },
    );
  }

  /// Horizontal scroll list INSIDE the monthly card: one chip per user
  /// instance ("Monthly Scheme 1", "Monthly Scheme 2", ...), taken from
  /// /savings/summary. The selected chip's savings id is sent on Pay Now.
  Widget _monthlySchemeSelector(
    dynamic scheme,
    Color accent,
    List<SavingsSummaryModel> instances,
    SavingsSummaryModel? selected,
  ) {
    final schemeId = scheme.id.toString();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 38,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: instances.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final row = instances[index];
              final isSelected =
                  row.userSavingsObjectId == selected?.userSavingsObjectId;
              final label = 'Monthly Scheme ${row.instanceNo ?? index + 1}';

              return GestureDetector(
                onTap: () {
                  setState(() {
                    _monthlySchemeInstances[schemeId] = row.userSavingsObjectId;
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: isSelected ? accent : Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected ? accent : const Color(0xFFE2E2E2),
                    ),
                  ),
                  child: Text(
                    label,
                    style: _poppins(
                      11,
                      FontWeight.w600,
                      isSelected ? Colors.white : const Color(0xFF555555),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  /// Card icon on a monthly scheme: fetches
  /// GET /api/v1/monthly/status/`<schemeId>` (level "schemes" -> one entry
  /// per "Monthly Scheme N" instance) and shows ONE popup. The instances
  /// are tap buttons; tapping one fetches its details
  /// (?savingsId=`<userSavingsId>`, level "details") inline below.
  Future<void> _showMonthlyStatusPopup(dynamic scheme) async {
    String pick(dynamic Function() f) =>
        (_tryField(f) ?? '').toString().trim();
    var schemeId = pick(() => scheme.id);
    if (schemeId.isEmpty) schemeId = pick(() => scheme.schemeCode);
    if (schemeId.isEmpty) schemeId = pick(() => scheme.schemeId);

    SavingsStatusData status;
    try {
      status = await MonthlyStatusApi.fetchStatus(schemeId);
    } catch (e) {
      debugPrint("Monthly status error ($schemeId): $e");
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Failed to load monthly schemes: $e")),
      );
      return;
    }
    if (!mounted) return;

    final instances = status.instances;

    // ── Join filter chips (1st / 2nd time joined) ──
    // Built from this scheme's /savings/summary rows (same source as
    // the card chips): joinNo + count per join, labels from the API.
    final schemeRows = _monthlySavingsOf(scheme);
    final joinTabs = <({int joinNo, String label, int count})>[];
    {
      final byJoin = <int, ({String label, int count})>{};
      for (final r in schemeRows) {
        final n = r.joinNo;
        if (n <= 0) continue;
        final e = byJoin[n];
        final label = r.joinLabel.isNotEmpty
            ? r.joinLabel
            : (r.cycleLabel.isNotEmpty ? r.cycleLabel : 'Join $n');
        byJoin[n] = (
          label: e?.label ?? label,
          count: (e?.count ?? 0) + 1,
        );
      }
      final keys = byJoin.keys.toList()..sort();
      for (final k in keys) {
        joinTabs.add((
          joinNo: k,
          label: byJoin[k]!.label,
          count: byJoin[k]!.count,
        ));
      }
    }

    // Show only a 2nd-or-later join chip (e.g. "2nd time joined" alone).
    // A lone 1st join is hidden and every instance is shown.
    if (joinTabs.isNotEmpty) {
      final latest = joinTabs.fold<int>(
        0,
        (m, t) => t.joinNo > m ? t.joinNo : m,
      );
      if (latest > 1) {
        joinTabs.removeWhere((t) => t.joinNo != latest);
      } else {
        joinTabs.clear();
      }
    }
    final int? defaultJoin = joinTabs.isEmpty ? null : joinTabs.first.joinNo;

    /// joinNo of a status instance, resolved via the summary rows.
    int? joinNoOf(SavingsStatusInstance inst) {
      for (final r in schemeRows) {
        if (inst.savingsId.isNotEmpty && r.savingsId == inst.savingsId) {
          return r.joinNo;
        }
        if (inst.userSavingsId.isNotEmpty &&
            (r.userSavingsObjectId == inst.userSavingsId ||
                r.savingsId == inst.userSavingsId)) {
          return r.joinNo;
        }
      }
      return null;
    }

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        SavingsStatusInstance? selected;
        SavingsStatusData? details;
        var detailsLoading = false;
        var detailsError = '';
        int? selectedJoin = defaultJoin;

        Future<void> loadDetails(
          StateSetter setDialogState,
          SavingsStatusInstance inst,
        ) async {
          setDialogState(() {
            selected = inst;
            details = null;
            detailsLoading = true;
            detailsError = '';
          });
          try {
            final d = await MonthlyStatusApi.fetchStatus(
              schemeId,
              savingsId: inst.userSavingsId,
            );
            if (!dialogContext.mounted) return;
            setDialogState(() {
              details = d;
              detailsLoading = false;
            });
          } catch (e) {
            if (!dialogContext.mounted) return;
            setDialogState(() {
              detailsLoading = false;
              detailsError = e.toString();
            });
          }
        }

        return StatefulBuilder(
          builder: (context, setDialogState) {
            // Instances filtered by the selected join chip
            // (null = all joins).
            final visibleInstances = selectedJoin == null
                ? instances
                : instances
                      .where((i) => joinNoOf(i) == selectedJoin)
                      .toList();

            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              status.schemeName.isEmpty
                                  ? 'Monthly Scheme'
                                  : status.schemeName,
                              style: _poppins(
                                16,
                                FontWeight.w700,
                                const Color(0xFF2B1A0A),
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(dialogContext),
                            icon: const Icon(Icons.close, size: 20),
                            visualDensity: VisualDensity.compact,
                          ),
                        ],
                      ),
                      Text(
                        '${visibleInstances.length} scheme${visibleInstances.length == 1 ? '' : 's'}',
                        style: _poppins(
                          11.5,
                          FontWeight.w500,
                          const Color(0xFF8A7A5C),
                        ),
                      ),
                      const SizedBox(height: 10),

                      // ── Join chips (1st / 2nd time joined) ──
                      if (joinTabs.isNotEmpty)
                        SizedBox(
                          height: 32,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            itemCount: joinTabs.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, i) {
                              final t = joinTabs[i];
                              final on = selectedJoin == t.joinNo;
                              return GestureDetector(
                                onTap: () => setDialogState(() {
                                  selectedJoin = t.joinNo;
                                }),
                                child: AnimatedContainer(
                                  duration: const Duration(
                                    milliseconds: 150,
                                  ),
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: on
                                        ? const LinearGradient(
                                            colors: [
                                              Color(0xFF5A0015),
                                              Color(0xFFE6003A),
                                            ],
                                          )
                                        : null,
                                    color: on ? null : Colors.white,
                                    borderRadius: BorderRadius.circular(18),
                                    border: Border.all(
                                      color: on
                                          ? Colors.transparent
                                          : const Color(0xFFE8E2D5),
                                    ),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        t.label.isEmpty
                                            ? 'Join ${t.joinNo}'
                                            : t.label,
                                        style: _poppins(
                                          10.5,
                                          FontWeight.w600,
                                          on
                                              ? Colors.white
                                              : const Color(0xFF555555),
                                        ),
                                      ),
                                      const SizedBox(width: 5),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                          vertical: 1,
                                        ),
                                        decoration: BoxDecoration(
                                          color: on
                                              ? Colors.white24
                                              : const Color(0xFFEEEEEE),
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Text(
                                          '${t.count}',
                                          style: _poppins(
                                            9,
                                            FontWeight.w700,
                                            on
                                                ? Colors.white
                                                : const Color(0xFF888888),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      const SizedBox(height: 12),

                      // ── Instance tap buttons ──
                      if (visibleInstances.isEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 24),
                          child: Center(
                            child: Text(
                              'No monthly schemes found',
                              style: _poppins(
                                12.5,
                                FontWeight.w500,
                                const Color(0xFF8A7A5C),
                              ),
                            ),
                          ),
                        )
                      else
                        SizedBox(
                          height: 38,
                          child: ListView.separated(
                            scrollDirection: Axis.horizontal,
                            physics: const BouncingScrollPhysics(),
                            itemCount: visibleInstances.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(width: 8),
                            itemBuilder: (context, index) {
                              final inst = visibleInstances[index];
                              final isSelected = selected?.userSavingsId ==
                                  inst.userSavingsId;
                              return GestureDetector(
                                onTap: () =>
                                    loadDetails(setDialogState, inst),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 150),
                                  alignment: Alignment.center,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 9,
                                  ),
                                  decoration: BoxDecoration(
                                    gradient: isSelected
                                        ? const LinearGradient(
                                            colors: [
                                              Color(0xFF5A0015),
                                              Color(0xFFE6003A),
                                            ],
                                          )
                                        : null,
                                    color: isSelected ? null : Colors.white,
                                    borderRadius: BorderRadius.circular(20),
                                    border: Border.all(
                                      color: isSelected
                                          ? Colors.transparent
                                          : const Color(0xFFE8E2D5),
                                    ),
                                  ),
                                  child: Text(
                                    inst.displayName.isEmpty
                                        ? 'Monthly Scheme'
                                        : inst.displayName,
                                    style: _poppins(
                                      11.5,
                                      FontWeight.w600,
                                      isSelected
                                          ? Colors.white
                                          : const Color(0xFF555555),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),

                      const SizedBox(height: 14),

                      // ── Selected instance details (payment rows) ──
                      if (detailsLoading)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 24),
                          child: Center(child: CircularProgressIndicator()),
                        )
                      else if (detailsError.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 16),
                          child: Center(
                            child: Text(
                              'Failed to load details',
                              style: _poppins(
                                12,
                                FontWeight.w500,
                                const Color(0xFFC62828),
                              ),
                            ),
                          ),
                        )
                      else if (details != null)
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxHeight: 260),
                          child: details!.rows.isEmpty
                              ? Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 20,
                                  ),
                                  child: Center(
                                    child: Text(
                                      'No payments yet',
                                      style: _poppins(
                                        12,
                                        FontWeight.w500,
                                        const Color(0xFF8A7A5C),
                                      ),
                                    ),
                                  ),
                                )
                              : ListView.separated(
                                  shrinkWrap: true,
                                  itemCount: details!.rows.length,
                                  separatorBuilder: (_, __) =>
                                      const SizedBox(height: 8),
                                  itemBuilder: (context, index) {
                                    final r = details!.rows[index];
                                    final isPaid =
                                        r.status.toLowerCase() == 'paid';
                                    final isMissed =
                                        r.status.toLowerCase() == 'missed';
                                    final statusColor = isPaid
                                        ? const Color(0xFF13A64A)
                                        : isMissed
                                            ? const Color(0xFFC62828)
                                            : const Color(0xFFB8860B);
                                    return Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 12,
                                        vertical: 10,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: const Color(0xFFE8E2D5),
                                        ),
                                      ),
                                      child: Row(
                                        children: [
                                          Icon(
                                            isPaid
                                                ? Icons.check_circle_rounded
                                                : isMissed
                                                    ? Icons.cancel_rounded
                                                    : Icons.schedule_rounded,
                                            size: 20,
                                            color: statusColor,
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  r.month.isEmpty
                                                      ? '-'
                                                      : r.month,
                                                  style: _poppins(
                                                    13,
                                                    FontWeight.w600,
                                                    const Color(0xFF2B1A0A),
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  '${r.message.isEmpty ? r.status : r.message}'
                                                  '${r.date.isEmpty || r.date == '-' ? '' : ' • ${r.date}'}',
                                                  style: _poppins(
                                                    10.5,
                                                    FontWeight.w500,
                                                    const Color(0xFF8A7A5C),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          Text(
                                            r.amount > 0
                                                ? '₹${r.amount}'
                                                : '-',
                                            style: _poppins(
                                              13,
                                              FontWeight.w700,
                                              const Color(0xFF2B1A0A),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text(
                                            r.status,
                                            style: _poppins(
                                              10,
                                              FontWeight.w600,
                                              statusColor,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  },
                                ),
                        ),

                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// One scheme card. [lightCard] = light card with dark text and a coloured
  /// button; otherwise dark card with white text and a white button.
  /// [accent] is the text/border colour used on the buttons.
  /// [isClosed] = the joined scheme is no longer active: the badge shows
  /// CLOSED (red) instead of JOINED (green) and the button is blocked.
  /// [extraContent] = widget shown right under the header (top scroll list).
  /// [showMonthlySchemeButton] = extra outlined button above PAY / KNOW MORE.
  Widget _schemeTypeCard({
    required String title,
    required String description,
    required List<String> points,
    required String buttonText,
    required bool isJoined,
    bool isClosed = false, // true -> savings status is not "active"
    bool disabled = false, // true -> already paid for this day / month / closed
    bool showMonthlySchemeButton = false,
    VoidCallback? onMonthlyScheme,
    String monthlySchemeButtonText = 'Monthly Scheme 2',
    Widget? extraContent,
    required IconData icon,
    required String illustration,
    required List<Color> gradient,
    required bool lightCard,
    required Color accent,
    required List<Color> buttonGradient,
    required VoidCallback onTap,
    required VoidCallback onKnowMore,
    VoidCallback? onIconTap,
  }) {
    final titleColor = lightCard ? const Color(0xFF2B1A0A) : Colors.white;
    final textColor = lightCard ? const Color(0xFF5A4630) : Colors.white;
    final checkColor = lightCard
        ? const Color(0xFFB8860B)
        : const Color(0xFFF4C95D);

    // Badge colours: green for JOINED, red for CLOSED.
    final badgeBg = isClosed
        ? const Color(0xFFFDECEC)
        : const Color(0xFFE8F7EE);
    final badgeBorder = isClosed
        ? const Color(0xFFEFA3A3)
        : const Color(0xFF9AD5AF);
    final badgeFg = isClosed
        ? const Color(0xFFC62828)
        : const Color(0xFF168348);

    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.centerLeft,
            end: Alignment.centerRight,
            colors: gradient,
          ),
        ),
        child: Stack(
          children: [
            // Joined / Closed status badge at the top-right of the card.
            if (isJoined || isClosed)
              Positioned(
                top: 10,
                right: 10,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: badgeBg,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: badgeBorder, width: 0.8),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.08),
                        blurRadius: 5,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        isClosed
                            ? Icons.lock_rounded
                            : Icons.check_circle_rounded,
                        size: 12,
                        color: badgeFg,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        isClosed ? 'CLOSED' : 'JOINED',
                        style: _poppins(9, FontWeight.w800, badgeFg),
                      ),
                    ],
                  ),
                ),
              ),

            // Illustration on the right
            Positioned(
              right: -4,
              top: 0,
              child: Image.asset(
                illustration,
                width: 140,
                height: 150,
                fit: BoxFit.contain,
                alignment: Alignment.topRight,
                errorBuilder: (_, __, ___) =>
                    const SizedBox(width: 140, height: 150),
              ),
            ),

            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      GestureDetector(
                        onTap: onIconTap,
                        child: Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: lightCard
                                ? const Color(0xFFE9B64B)
                                : const Color(0xFFE9A23B),
                            border: Border.all(
                              color: Colors.white.withValues(alpha: 0.6),
                              width: 2,
                            ),
                          ),
                          child: Icon(icon, color: Colors.white, size: 26),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(right: 96),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                title,
                                style: _poppins(
                                  16,
                                  FontWeight.w700,
                                  titleColor,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                description,
                                style: _poppins(11, FontWeight.w400, textColor),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),

                  // ── Top scroll list (Monthly Scheme / 1 / 2 / 3 ...) ──
                  if (extraContent != null) ...[
                    const SizedBox(height: 12),
                    extraContent,
                  ],

                  const SizedBox(height: 10),

                  for (final p in points)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 5, left: 4),
                      child: Row(
                        children: [
                          Icon(
                            Icons.check_circle_rounded,
                            size: 15,
                            color: checkColor,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              p,
                              style: _poppins(11.5, FontWeight.w500, textColor),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // ── Monthly Scheme button (opens the monthly form) ──
                  if (showMonthlySchemeButton) ...[
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      height: 42,
                      child: GestureDetector(
                        onTap: onMonthlyScheme,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(30),
                            border: Border.all(
                              color: const Color.fromARGB(179, 7, 7, 7),
                              width: 1.2,
                            ),
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            monthlySchemeButtonText,
                            overflow: TextOverflow.ellipsis,
                            style: _poppins(
                              12,
                              FontWeight.w700,
                              Colors.black87,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],

                  const SizedBox(height: 10),

                  // ── START / PAY + KNOW MORE ──
                  Row(
                    children: [
                      Expanded(
                        flex: 3,
                        child: GestureDetector(
                          onTap: onTap,
                          child: Opacity(
                            opacity: disabled ? 0.6 : 1,
                            child: Container(
                              height: 42,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                              ),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(30),
                                gradient: lightCard
                                    ? LinearGradient(colors: buttonGradient)
                                    : null,
                                color: lightCard ? null : Colors.white,
                              ),
                              child: Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Flexible(
                                    child: Text(
                                      buttonText,
                                      overflow: TextOverflow.ellipsis,
                                      style: _poppins(
                                        12.5,
                                        FontWeight.w600,
                                        lightCard ? Colors.white : accent,
                                      ),
                                    ),
                                  ),
                                  Icon(
                                    isClosed
                                        ? Icons.lock_rounded
                                        : (disabled
                                              ? Icons.check_circle_rounded
                                              : Icons.arrow_forward_rounded),
                                    size: 17,
                                    color: lightCard ? Colors.white : accent,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 10),

                      Expanded(
                        flex: 2,
                        child: GestureDetector(
                          onTap: onKnowMore,
                          child: Container(
                            height: 42,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(30),
                              border: Border.all(
                                color: lightCard
                                    ? accent
                                    : const Color.fromARGB(179, 7, 7, 7),
                                width: 1.2,
                              ),
                            ),
                            child: Text(
                              'Know More',
                              style: _poppins(
                                12.5,
                                FontWeight.w600,
                                lightCard ? accent : Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _showroomCard(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.07),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 200,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset('assets/images/img16.png', fit: BoxFit.cover),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    color: Color(0xFFFFF4E0),
                  ),
                  child: const Icon(
                    Icons.location_on_rounded,
                    color: Color(0xFFD4AF37),
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Store Location',
                        style: _poppins(
                          15,
                          FontWeight.w700,
                          const Color(0xFF1A1A1A),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Visit our showroom today',
                        style: _poppins(
                          12,
                          FontWeight.w400,
                          Colors.grey.shade600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      GestureDetector(
                        onTap: () => _openStoreDirections(context),
                        child: Text(
                          'Get Directions ->',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFD4AF37),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _learnCard(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.07),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: 200,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.asset('assets/images/img16.png', fit: BoxFit.cover),
                Container(color: Colors.black.withValues(alpha: 0.38)),
                SizedBox(
                  height: 200,
                  child: _isPlaying
                      ? GestureDetector(
                          onVerticalDragUpdate: (_) {},
                          onHorizontalDragUpdate: (_) {},
                          child: YoutubePlayer(
                            controller: _controller,
                            showVideoProgressIndicator: true,
                            bottomActions: const [],
                          ),
                        )
                      : Stack(
                          children: [
                            Image.asset(
                              'assets/images/img16.png',
                              fit: BoxFit.cover,
                              width: double.infinity,
                            ),
                            Container(
                              color: Colors.black.withValues(alpha: 0.38),
                            ),
                            Center(
                              child: GestureDetector(
                                onTap: () {
                                  setState(() => _isPlaying = true);
                                  _controller.play();
                                },
                                child: Container(
                                  width: 54,
                                  height: 54,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    color: Colors.white.withValues(alpha: 0.95),
                                  ),
                                  child: const Icon(
                                    Icons.play_arrow_rounded,
                                    size: 38,
                                    color: Color(0xFFD4AF37),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Why Choose Digital Gold?',
                  style: _poppins(15, FontWeight.w700, const Color(0xFF1A1A1A)),
                ),
                const SizedBox(height: 4),
                Text(
                  'Learn the benefits of digital gold investment',
                  style: _poppins(12, FontWeight.w400, Colors.grey.shade600),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _needHelpCard(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  color: Color(0xFFFFCDD2),
                ),
                child: Icon(
                  Icons.support_agent_rounded,
                  color: _maroonRight,
                  size: 26,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Need Help?',
                      style: _poppins(
                        16,
                        FontWeight.w700,
                        const Color(0xFF1A1A1A),
                      ),
                    ),
                    Text(
                      '24/7 customer support available',
                      style: _poppins(
                        12,
                        FontWeight.w400,
                        Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: ElevatedButton(
                  onPressed: _callNumber,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _maroonRight,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    'Contact',
                    style: _poppins(14, FontWeight.w600, Colors.white),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: OutlinedButton(
                  onPressed: () async {
                    final phone = "918610676308";
                    final url = Uri.parse("https://wa.me/$phone");
                    if (await canLaunchUrl(url)) {
                      await launchUrl(
                        url,
                        mode: LaunchMode.externalApplication,
                      );
                    } else {
                      debugPrint("Could not open WhatsApp");
                    }
                  },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF25D366),
                    side: const BorderSide(
                      color: Color(0xFF25D366),
                      width: 1.5,
                    ),
                    padding: const EdgeInsets.symmetric(vertical: 13),
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                  ),
                  child: Text(
                    'WhatsApp',
                    style: _poppins(
                      14,
                      FontWeight.w600,
                      const Color(0xFF25D366),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ============================================================
// BANNER POPUP
// ============================================================

/// Card with the banner image(s) and a close button.
/// With more than one banner it changes by itself every few seconds.
class _BannerPopup extends StatefulWidget {
  final List<String?> images;

  const _BannerPopup({required this.images});

  @override
  State<_BannerPopup> createState() => _BannerPopupState();
}

class _BannerPopupState extends State<_BannerPopup> {
  final PageController _pageController = PageController();
  Timer? _timer;
  int _page = 0;

  double _aspect = 0.95;
  ImageStream? _aspectStream;
  ImageStreamListener? _aspectListener;

  int get _count => widget.images.length;

  ImageProvider _providerFor(String? url) {
    if (url != null && url.isNotEmpty) return NetworkImage(url);
    return const AssetImage('assets/images/img8.png');
  }

  @override
  void initState() {
    super.initState();
    _startTimer();
    _readAspect();
  }

  /// Reads the real size of the first image to shape the card.
  void _readAspect() {
    final stream = _providerFor(
      widget.images.first,
    ).resolve(const ImageConfiguration());
    final listener = ImageStreamListener((info, _) {
      final w = info.image.width.toDouble();
      final h = info.image.height.toDouble();
      if (mounted && w > 0 && h > 0) setState(() => _aspect = w / h);
    }, onError: (_, __) {});
    stream.addListener(listener);
    _aspectStream = stream;
    _aspectListener = listener;
  }

  @override
  void deactivate() {
    // Element is being removed (dialog dismissed) but dispose() has
    // not run yet — stop the auto-scroll timer immediately, otherwise
    // animateToPage hits a deactivated element ("Looking up a
    // deactivated widget's ancestor is unsafe").
    _timer?.cancel();
    super.deactivate();
  }

  @override
  void dispose() {
    final l = _aspectListener;
    if (l != null) _aspectStream?.removeListener(l);
    _timer?.cancel();
    _pageController.dispose();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    if (_count <= 1) return;

    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted || !_pageController.hasClients) return;
      final current = _pageController.page?.round() ?? 0;
      _pageController.animateToPage(
        current + 1,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);

    double width = size.width * 0.88 > 420 ? 420.0 : size.width * 0.88;
    double height = width / _aspect;
    final maxHeight = size.height * 0.75;
    if (height > maxHeight) {
      height = maxHeight;
      width = height * _aspect;
    }

    return Material(
      type: MaterialType.transparency,
      child: Center(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          width: width,
          height: height,
          child: Stack(
            children: [
              // ── Banner(s) ──
              Positioned.fill(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: Listener(
                    onPointerDown: (_) => _timer?.cancel(),
                    onPointerUp: (_) => _startTimer(),
                    onPointerCancel: (_) => _startTimer(),
                    child: PageView.builder(
                      controller: _pageController,
                      onPageChanged: (i) => setState(() => _page = i % _count),
                      itemBuilder: (context, index) {
                        final url = widget.images[index % _count];
                        final hasUrl = url != null && url.isNotEmpty;

                        return ColoredBox(
                          color: Colors.white,
                          child: hasUrl
                              ? Image.network(
                                  url,
                                  fit: BoxFit.contain,
                                  // Smooth fade-in once the first frame is ready.
                                  frameBuilder:
                                      (context, child, frame, wasSyncLoaded) {
                                        if (wasSyncLoaded) return child;
                                        return AnimatedOpacity(
                                          opacity: frame == null ? 0 : 1,
                                          duration: const Duration(
                                            milliseconds: 350,
                                          ),
                                          curve: Curves.easeOut,
                                          child: child,
                                        );
                                      },
                                  // Shown while the image is downloading.
                                  loadingBuilder: (context, child, progress) {
                                    if (progress == null) return child;
                                    final total = progress.expectedTotalBytes;
                                    return _BannerLoading(
                                      value: total == null
                                          ? null
                                          : progress.cumulativeBytesLoaded /
                                                total,
                                    );
                                  },
                                  errorBuilder: (_, __, ___) => Image.asset(
                                    'assets/images/img8.png',
                                    fit: BoxFit.contain,
                                  ),
                                )
                              : Image.asset(
                                  'assets/images/img8.png',
                                  fit: BoxFit.contain,
                                ),
                        );
                      },
                    ),
                  ),
                ),
              ),

              // ── Dots (only with more than one banner) ──
              if (_count > 1)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 12,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(_count, (i) {
                      final on = i == _page;
                      return AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: on ? 18 : 7,
                        height: 7,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          color: on ? Colors.white : Colors.white54,
                          boxShadow: const [
                            BoxShadow(color: Colors.black26, blurRadius: 3),
                          ],
                        ),
                      );
                    }),
                  ),
                ),

              // ── Close button ──
              Positioned(
                top: 10,
                right: 10,
                child: GestureDetector(
                  onTap: () => Navigator.of(context).pop(),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: const BoxDecoration(
                      color: Colors.black54,
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ============================================================
// SIDE-BY-SIDE CARDS  (horizontal swipe + dot indicator below)
// ============================================================
class _SideBySideCards extends StatefulWidget {
  final List<Widget> cards;
  final Color activeColor;

  const _SideBySideCards({required this.cards, required this.activeColor});

  @override
  State<_SideBySideCards> createState() => _SideBySideCardsState();
}

class _SideBySideCardsState extends State<_SideBySideCards> {
  static const double _gap = 12;

  final ScrollController _scroll = ScrollController();
  int _page = 0;
  double _cardWidth = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    super.dispose();
  }

  int _pageFor(double offset) {
    if (_cardWidth <= 0) return 0;
    return (offset / (_cardWidth + _gap)).round().clamp(
      0,
      widget.cards.length - 1,
    );
  }

  void _onScroll() {
    final i = _pageFor(_scroll.offset);
    if (i != _page) setState(() => _page = i);
  }

  /// Snap to the nearest card when the user stops scrolling.
  bool _onScrollEnd(ScrollEndNotification n) {
    if (!_scroll.hasClients || _cardWidth <= 0) return false;
    final target = (_pageFor(_scroll.offset) * (_cardWidth + _gap)).clamp(
      0.0,
      _scroll.position.maxScrollExtent,
    );
    if ((target - _scroll.offset).abs() > 1) {
      _scroll.animateTo(
        target,
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOut,
      );
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    // 36 = the 18 + 18 horizontal padding of the home scroll view.
    _cardWidth = (MediaQuery.sizeOf(context).width - 36) * 0.9;

    return Column(
      children: [
        NotificationListener<ScrollEndNotification>(
          onNotification: _onScrollEnd,
          child: SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < widget.cards.length; i++) ...[
                    if (i > 0) const SizedBox(width: _gap),
                    SizedBox(width: _cardWidth, child: widget.cards[i]),
                  ],
                ],
              ),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(widget.cards.length, (i) {
            final on = i == _page;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 4),
              width: on ? 18 : 7,
              height: 7,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(4),
                color: on ? widget.activeColor : Colors.grey.shade300,
              ),
            );
          }),
        ),
      ],
    );
  }
}

// ============================================================
// BANNER LOADING PLACEHOLDER (shown while the banner downloads)
// ============================================================
class _BannerLoading extends StatefulWidget {
  /// 0..1 download progress, or null when the size is unknown.
  final double? value;

  const _BannerLoading({this.value});

  @override
  State<_BannerLoading> createState() => _BannerLoadingState();
}

class _BannerLoadingState extends State<_BannerLoading>
    with SingleTickerProviderStateMixin {
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _anim.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (context, child) {
        // Soft pulsing grey so the card never looks like an empty white box.
        final color = Color.lerp(
          const Color(0xFFEDEDED),
          const Color(0xFFF8F8F8),
          _anim.value,
        );
        return ColoredBox(color: color!, child: child);
      },
      child: Center(
        child: SizedBox(
          width: 36,
          height: 36,
          child: CircularProgressIndicator(
            value: widget.value,
            strokeWidth: 3,
            color: const Color(0xFFC6003A),
            backgroundColor: Colors.black12,
          ),
        ),
      ),
    );
  }
}