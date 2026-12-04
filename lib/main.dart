import 'dart:async';

import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:connectivity_plus/connectivity_plus.dart';

import 'firebase_options.dart';
import 'services/sync_service.dart';
import 'services/sync_refresh_notifier.dart';

import 'screens/customer_details_screen.dart';
import 'screens/customer_list_screen.dart';
import 'screens/order_garment_selection_screen.dart';
import 'screens/orders_screen.dart';
import 'screens/account_screen.dart';

class TailorGoColors {
  static const Color navy = Color(0xFF142A63);
  static const Color navyDark = Color(0xFF0D1D46);
  static const Color blue = Color(0xFF2167E8);
  static const Color blueLight = Color(0xFFEAF2FF);

  static const Color page = Color(0xFFF8FAFE);
  static const Color text = Color(0xFF10265A);
  static const Color muted = Color(0xFF60769D);
  static const Color border = Color(0xFFDDE7F7);

  static const Color peach = Color(0xFFFFF0E6);
  static const Color green = Color(0xFFEAF8EF);
  static const Color pink = Color(0xFFFFEAF1);
  static const Color lavender = Color(0xFFF0ECFF);

  static const Color orange = Color(0xFFF28C28);
  static const Color greenDark = Color(0xFF32A56A);
  static const Color pinkDark = Color(0xFFE05A86);
  static const Color purple = Color(0xFF8067D8);
}

/// Starts synchronization when the user signs in, connectivity returns,
/// or the app resumes.
///
/// Guest Mode is not synchronized.
class SyncLifecycleManager with WidgetsBindingObserver {
  SyncLifecycleManager();

  final FirebaseAuth _auth = FirebaseAuth.instance;
  final Connectivity _connectivity = Connectivity();

  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<List<ConnectivityResult>>? _connectivitySubscription;

  bool _started = false;
  bool _syncInProgress = false;

  DateTime? _lastSyncAttempt;

  static const Duration _minimumSyncInterval = Duration(seconds: 10);

  void start() {
    if (_started) return;

    _started = true;

    WidgetsBinding.instance.addObserver(this);

    // The auth stream emits the current authentication state and
    // subsequently reports sign-in and sign-out changes.
    _authSubscription = _auth.authStateChanges().listen(
      (user) {
        if (user != null) {
          _requestSync();
        }
      },
      onError: (Object error) {
        debugPrint('TailorGo auth listener error: $error');
      },
    );

    // Retry synchronization when internet connectivity becomes available.
    _connectivitySubscription = _connectivity.onConnectivityChanged.listen(
      (results) {
        final hasConnection = results.any(
          (result) => result != ConnectivityResult.none,
        );

        if (hasConnection && _auth.currentUser != null) {
          _requestSync();
        }
      },
      onError: (Object error) {
        debugPrint('TailorGo connectivity listener error: $error');
      },
    );
  }

  Future<void> _requestSync() async {
    if (!_started || _syncInProgress) return;

    final user = _auth.currentUser;

    // Never synchronize guest records.
    if (user == null || user.uid.trim().isEmpty) return;

    final now = DateTime.now();

    if (_lastSyncAttempt != null &&
        now.difference(_lastSyncAttempt!) < _minimumSyncInterval) {
      return;
    }

    _syncInProgress = true;
    _lastSyncAttempt = now;

    try {
      final connectivityResults = await _connectivity.checkConnectivity();

      final hasConnection = connectivityResults.any(
        (result) => result != ConnectivityResult.none,
      );

      if (!hasConnection) return;

      // Check again in case the account changed while checking connectivity.
      if (_auth.currentUser?.uid != user.uid) return;

      final result = await SyncService.instance.syncNow();

      debugPrint(
        'TailorGo sync completed. '
        'Uploaded: ${result.totalUploaded}. '
        'Downloaded: ${result.totalDownloaded}.',
      );

      if (result.totalDownloaded > 0) {
        SyncRefreshNotifier.notifySyncCompleted();
      }
    } catch (error, stackTrace) {
      // A failed sync does not interrupt the app.
      // The next connectivity event or app resume can retry it.
      debugPrint('TailorGo synchronization failed: $error');
      debugPrintStack(stackTrace: stackTrace);
    } finally {
      _syncInProgress = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _auth.currentUser != null) {
      _requestSync();
    }
  }

  Future<void> dispose() async {
    if (!_started) return;

    _started = false;

    WidgetsBinding.instance.removeObserver(this);

    await _authSubscription?.cancel();
    await _connectivitySubscription?.cancel();

    _authSubscription = null;
    _connectivitySubscription = null;
  }
}

late final SyncLifecycleManager _syncLifecycleManager;

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);

  // Start automatic synchronization only after Firebase is initialized.
  _syncLifecycleManager = SyncLifecycleManager();
  _syncLifecycleManager.start();

  runApp(const TailorGoApp());
}

class TailorGoApp extends StatelessWidget {
  const TailorGoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TailorGo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Inter',
        scaffoldBackgroundColor: TailorGoColors.page,
        colorScheme: ColorScheme.fromSeed(seedColor: TailorGoColors.blue),
      ),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _selectedIndex = 0;

  String _greeting() {
    final hour = DateTime.now().hour;

    if (hour < 12) {
      return 'Good morning, Tailor';
    }

    if (hour < 17) {
      return 'Good afternoon, Tailor';
    }

    return 'Good evening, Tailor';
  }

  void _startMeasurement() {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CustomerDetailsScreen()),
    );
  }

  Future<void> _startNewOrder() async {
    final customer = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (_) => const CustomerListScreen(selectForOrder: true),
      ),
    );

    if (!mounted || customer == null) return;

    final customerId = customer['id']?.toString();

    if (customerId == null || customerId.isEmpty) return;

    final customerName = customer['name']?.toString() ?? 'Customer';
    final gender = customer['gender']?.toString() ?? '';

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OrderGarmentSelectionScreen(
          customerId: customerId,
          customerName: customerName,
          gender: gender,
        ),
      ),
    );

    if (!mounted) return;

    setState(() {
      _selectedIndex = 0;
    });
  }

  Future<void> _openCustomers() async {
    setState(() {
      _selectedIndex = 1;
    });

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const CustomerListScreen()),
    );

    if (!mounted) return;

    setState(() {
      _selectedIndex = 0;
    });
  }

  Future<void> _openOrders() async {
    setState(() {
      _selectedIndex = 2;
    });

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const OrdersScreen()),
    );

    if (!mounted) return;

    setState(() {
      _selectedIndex = 0;
    });
  }

  Future<void> _openAccount() async {
    setState(() {
      _selectedIndex = 3;
    });

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AccountScreen()),
    );

    if (!mounted) return;

    setState(() {
      _selectedIndex = 0;
    });
  }

  void _showComingSoon(String title) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$title is coming soon.'),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TailorGoColors.page,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  _buildBrandHeader(),
                  const SizedBox(height: 20),
                  _buildGreeting(),
                  const SizedBox(height: 16),
                  _buildSearchBar(),
                  const SizedBox(height: 18),
                  _buildHeroCard(),
                  const SizedBox(height: 22),
                  _buildSectionTitle('Quick Actions', null),
                  const SizedBox(height: 12),
                  _buildQuickActions(),
                  const SizedBox(height: 26),
                  _buildSectionTitle('Measure for', 'View all'),
                  const SizedBox(height: 12),
                  _buildGarmentGrid(),
                  const SizedBox(height: 24),
                  _buildLearningCard(),
                  const SizedBox(height: 22),
                  _buildFooter(),
                  const SizedBox(height: 16),
                ]),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomNavigationBar(),
    );
  }

  // ------------------------------------------------------------
  // BRAND HEADER
  // ------------------------------------------------------------

  Widget _buildBrandHeader() {
    return Container(
      height: 72,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [TailorGoColors.navy, Color(0xFF1B3C88)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(17),
        boxShadow: [
          BoxShadow(
            color: TailorGoColors.navy.withValues(alpha: 0.16),
            blurRadius: 12,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Row(
        children: [
          const SizedBox(width: 17),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'TailorGo',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    height: 1,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  "Your tailor's friend",
                  style: TextStyle(
                    color: const Color(0xFFBFD3FF),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.15,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 54,
            height: 54,
            margin: const EdgeInsets.only(right: 9),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.10),
              borderRadius: BorderRadius.circular(15),
              border: Border.all(color: Colors.white.withValues(alpha: 0.16)),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                Transform.rotate(
                  angle: -0.38,
                  child: const Icon(
                    Icons.content_cut_rounded,
                    color: Color(0xFFFFC7D9),
                    size: 31,
                  ),
                ),
                Positioned(
                  bottom: 7,
                  right: 8,
                  child: Container(
                    width: 18,
                    height: 4,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFD38A),
                      borderRadius: BorderRadius.circular(5),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 7),
        ],
      ),
    );
  }

  // ------------------------------------------------------------
  // GREETING
  // ------------------------------------------------------------

  Widget _buildGreeting() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _greeting(),
          style: const TextStyle(
            color: TailorGoColors.text,
            fontSize: 25,
            fontWeight: FontWeight.w800,
            height: 1.1,
          ),
        ),
        const SizedBox(height: 5),
        const Text(
          'Welcome to your studio',
          style: TextStyle(
            color: TailorGoColors.muted,
            fontSize: 14,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  // ------------------------------------------------------------
  // SEARCH
  // ------------------------------------------------------------

  Widget _buildSearchBar() {
    return Container(
      height: 50,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: TailorGoColors.border),
      ),
      child: const Row(
        children: [
          SizedBox(width: 15),
          Icon(Icons.search_rounded, color: TailorGoColors.muted, size: 22),
          SizedBox(width: 10),
          Text(
            'Search customer or order',
            style: TextStyle(
              color: TailorGoColors.muted,
              fontSize: 13.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------
  // HERO
  // ------------------------------------------------------------

  Widget _buildHeroCard() {
    return Container(
      height: 190,
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7EE),
        borderRadius: BorderRadius.circular(22),
        boxShadow: [
          BoxShadow(
            color: TailorGoColors.navy.withValues(alpha: 0.07),
            blurRadius: 16,
            offset: const Offset(0, 7),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/images/tailor_hero.png',
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              return Container(
                color: const Color(0xFFFFF7EE),
                child: const Center(
                  child: Icon(
                    Icons.content_cut_rounded,
                    color: TailorGoColors.blue,
                    size: 55,
                  ),
                ),
              );
            },
          ),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    Colors.white.withValues(alpha: 0.88),
                    Colors.white.withValues(alpha: 0.48),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.42, 0.78],
                ),
              ),
            ),
          ),
          Positioned(
            left: 18,
            top: 20,
            bottom: 18,
            width: 195,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  'Made to fit.',
                  style: TextStyle(
                    color: TailorGoColors.navy,
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    height: 1.05,
                  ),
                ),
                const Text(
                  'Made with confidence.',
                  style: TextStyle(
                    color: TailorGoColors.blue,
                    fontSize: 19,
                    fontWeight: FontWeight.w800,
                    height: 1.18,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Measure smarter.\nStitch beautifully.',
                  style: TextStyle(
                    color: TailorGoColors.text,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------
  // SECTION TITLE
  // ------------------------------------------------------------

  Widget _buildSectionTitle(String title, String? action) {
    return Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            color: TailorGoColors.text,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        const Spacer(),
        if (action != null)
          TextButton(
            onPressed: () {
              _showComingSoon('Garment categories');
            },
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: const Row(
              children: [
                Text(
                  'View all',
                  style: TextStyle(
                    color: TailorGoColors.blue,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(width: 3),
                Icon(
                  Icons.arrow_forward_rounded,
                  color: TailorGoColors.blue,
                  size: 16,
                ),
              ],
            ),
          ),
      ],
    );
  }

  // ------------------------------------------------------------
  // QUICK ACTIONS
  // ------------------------------------------------------------

  Widget _buildQuickActions() {
    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.72,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _quickActionCard(
          title: 'Measure Customer',
          icon: Icons.straighten_rounded,
          iconColor: TailorGoColors.orange,
          backgroundColor: TailorGoColors.peach,
          onTap: _startMeasurement,
        ),
        _quickActionCard(
          title: 'Customers',
          icon: Icons.people_alt_rounded,
          iconColor: TailorGoColors.blue,
          backgroundColor: TailorGoColors.blueLight,
          onTap: _openCustomers,
        ),
        _quickActionCard(
          title: 'New Order',
          icon: Icons.note_add_rounded,
          iconColor: TailorGoColors.greenDark,
          backgroundColor: TailorGoColors.green,
          onTap: _startNewOrder,
        ),
        _quickActionCard(
          title: 'Deliveries',
          icon: Icons.local_shipping_rounded,
          iconColor: TailorGoColors.pinkDark,
          backgroundColor: TailorGoColors.pink,
          onTap: () => _showComingSoon('Deliveries'),
        ),
      ],
    );
  }

  Widget _quickActionCard({
    required String title,
    required IconData icon,
    required Color iconColor,
    required Color backgroundColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: backgroundColor,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.72),
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: iconColor, size: 21),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: TailorGoColors.text,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              Icon(Icons.arrow_forward_rounded, color: iconColor, size: 17),
            ],
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // MEASURE FOR â€” 2 x 2 GRID
  // ------------------------------------------------------------

  Widget _buildGarmentGrid() {
    return GridView.count(
      crossAxisCount: 2,
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.48,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      children: [
        _garmentCard(
          title: "Women's Dress",
          image: 'assets/images/women_dress.png',
          backgroundColor: TailorGoColors.pink,
        ),
        _garmentCard(
          title: "Men's Shirt",
          image: 'assets/images/men_shirt.png',
          backgroundColor: TailorGoColors.blueLight,
        ),
        _garmentCard(
          title: 'Trousers',
          image: 'assets/images/trousers.png',
          backgroundColor: const Color(0xFFFFF4DF),
        ),
        _garmentCard(
          title: 'Skirt',
          image: 'assets/images/skirt.png',
          backgroundColor: TailorGoColors.lavender,
        ),
      ],
    );
  }

  Widget _garmentCard({
    required String title,
    required String image,
    required Color backgroundColor,
  }) {
    return GestureDetector(
      onTap: _startMeasurement,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: TailorGoColors.border),
          boxShadow: [
            BoxShadow(
              color: TailorGoColors.navy.withValues(alpha: 0.035),
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              flex: 5,
              child: Container(
                margin: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: backgroundColor,
                  borderRadius: BorderRadius.circular(14),
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.asset(
                  image,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return const Center(
                      child: Icon(
                        Icons.checkroom_rounded,
                        color: TailorGoColors.blue,
                        size: 42,
                      ),
                    );
                  },
                ),
              ),
            ),
            Expanded(
              flex: 4,
              child: Padding(
                padding: const EdgeInsets.only(left: 3, right: 9),
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: TailorGoColors.text,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ------------------------------------------------------------
  // LEARNING CARD
  // ------------------------------------------------------------

  Widget _buildLearningCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF3FF),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.8),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(
              Icons.school_rounded,
              color: TailorGoColors.blue,
              size: 25,
            ),
          ),
          const SizedBox(width: 13),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'New to TailorGo?',
                  style: TextStyle(
                    color: TailorGoColors.text,
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Learn how camera measurement works in a few simple steps.',
                  style: TextStyle(
                    color: TailorGoColors.muted,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          TextButton(
            onPressed: () {
              _showComingSoon('Learn More');
            },
            style: TextButton.styleFrom(
              backgroundColor: Colors.white.withValues(alpha: 0.75),
              foregroundColor: TailorGoColors.blue,
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: const Row(
              children: [
                Text(
                  'Learn',
                  style: TextStyle(fontSize: 11, fontWeight: FontWeight.w800),
                ),
                SizedBox(width: 3),
                Icon(Icons.arrow_forward_rounded, size: 14),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------
  // FOOTER
  // ------------------------------------------------------------

  Widget _buildFooter() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [TailorGoColors.navy, TailorGoColors.navyDark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        children: [
          const Text(
            'Powered by TailorGo',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            'Helping tailors measure smarter, work beautifully, '
            'and bring every design to life.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: const Color(0xFFBFD3FF),
              fontSize: 10.5,
              fontWeight: FontWeight.w500,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------
  // BOTTOM NAVIGATION
  // ------------------------------------------------------------

  Widget _buildBottomNavigationBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.07),
            blurRadius: 18,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 76,
          child: Row(
            children: [
              Expanded(
                child: _bottomNavItem(
                  icon: Icons.home_rounded,
                  label: 'Home',
                  selected: _selectedIndex == 0,
                  onTap: () {
                    setState(() {
                      _selectedIndex = 0;
                    });
                  },
                ),
              ),
              Expanded(
                child: _bottomNavItem(
                  icon: Icons.people_alt_rounded,
                  label: 'Customers',
                  selected: _selectedIndex == 1,
                  onTap: _openCustomers,
                ),
              ),
              SizedBox(
                width: 76,
                child: Center(
                  child: GestureDetector(
                    onTap: _startMeasurement,
                    child: Container(
                      width: 58,
                      height: 58,
                      decoration: BoxDecoration(
                        color: TailorGoColors.navy,
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: TailorGoColors.navy.withValues(alpha: 0.25),
                            blurRadius: 12,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.camera_alt_rounded,
                        color: Colors.white,
                        size: 27,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _bottomNavItem(
                  icon: Icons.receipt_long_rounded,
                  label: 'Orders',
                  selected: _selectedIndex == 2,
                  onTap: _openOrders,
                ),
              ),
              Expanded(
                child: _bottomNavItem(
                  icon: Icons.person_rounded,
                  label: 'Account',
                  selected: _selectedIndex == 3,
                  onTap: _openAccount,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottomNavItem({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 22,
            color: selected ? TailorGoColors.blue : TailorGoColors.muted,
          ),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: selected ? TailorGoColors.blue : TailorGoColors.muted,
              fontSize: 10.5,
              fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
          const SizedBox(height: 3),
          AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: selected ? 16 : 0,
            height: 3,
            decoration: BoxDecoration(
              color: TailorGoColors.blue,
              borderRadius: BorderRadius.circular(5),
            ),
          ),
        ],
      ),
    );
  }
}
