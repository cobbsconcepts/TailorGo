import 'package:flutter/material.dart';

import 'screens/customer_details_screen.dart';

void main() {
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
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF2563EB),
        ),
        fontFamily: 'Arial',
      ),
      home: const TailorGoHome(),
    );
  }
}

class TailorGoHome extends StatefulWidget {
  const TailorGoHome({super.key});

  @override
  State<TailorGoHome> createState() => _TailorGoHomeState();
}

class _TailorGoHomeState extends State<TailorGoHome> {
  int _selectedIndex = 0;

  String get _greeting {
    final hour = DateTime.now().hour;

    if (hour < 12) {
      return 'Good morning, Tailor';
    } else if (hour < 17) {
      return 'Good afternoon, Tailor';
    } else {
      return 'Good evening, Tailor';
    }
  }

  void _openMeasurement() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const CustomerDetailsScreen(),
      ),
    );
  }

  void _onBottomNavigationTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: _buildHome(),
      ),
      bottomNavigationBar: _buildBottomNavigation(),
    );
  }

  Widget _buildHome() {
    return CustomScrollView(
      physics: const BouncingScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            16,
            14,
            16,
            24,
          ),
          sliver: SliverList(
            delegate: SliverChildListDelegate(
              [
                _buildTopHeader(),
                const SizedBox(height: 18),
                _buildSearchBar(),
                const SizedBox(height: 18),
                _buildMeasurementHero(),
                const SizedBox(height: 24),
                _buildSectionHeader(
                  title: 'Quick Actions',
                  actionText: 'See all',
                ),
                const SizedBox(height: 12),
                _buildQuickActions(),
                const SizedBox(height: 26),
                _buildSectionHeader(
                  title: 'Garments',
                  actionText: 'View all',
                ),
                const SizedBox(height: 12),
                _buildGarments(),
                const SizedBox(height: 24),
                _buildLearningCard(),
                const SizedBox(height: 10),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildTopHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 10,
                ),
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xFF172554),
                      Color(0xFF1E40AF),
                    ],
                  ),
                  borderRadius: BorderRadius.all(
                    Radius.circular(14),
                  ),
                ),
                child: const Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TailorGo',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                      ),
                    ),
                    SizedBox(height: 1),
                    Text(
                      "Your tailor's friend",
                      style: TextStyle(
                        color: Color(0xFFBFDBFE),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Text(
                _greeting,
                style: const TextStyle(
                  color: Color(0xFF111827),
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        _buildHeaderIcon(
          icon: Icons.notifications_none_rounded,
          onTap: () {},
        ),
        const SizedBox(width: 8),
        _buildHeaderIcon(
          icon: Icons.person_outline_rounded,
          onTap: () {},
        ),
      ],
    );
  }

  Widget _buildHeaderIcon({
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: const Color(0xFFE2E8F0),
            ),
          ),
          child: Icon(
            icon,
            color: const Color(0xFF334155),
            size: 22,
          ),
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      height: 52,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
        ),
      ),
      child: const Row(
        children: [
          SizedBox(width: 16),
          Icon(
            Icons.search_rounded,
            color: Color(0xFF64748B),
            size: 22,
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'Search customer or order',
              style: TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 14,
              ),
            ),
          ),
          Icon(
            Icons.tune_rounded,
            color: Color(0xFF64748B),
            size: 20,
          ),
          SizedBox(width: 14),
        ],
      ),
    );
  }

  Widget _buildMeasurementHero() {
    return Container(
      height: 245,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF172554),
            Color(0xFF1D4ED8),
          ],
        ),
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF172554)
                .withOpacity(0.18),
            blurRadius: 18,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: -50,
            right: -40,
            child: Container(
              width: 170,
              height: 170,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.05),
              ),
            ),
          ),
          Positioned(
            bottom: -70,
            left: -30,
            child: Container(
              width: 180,
              height: 180,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.04),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(
              20,
              20,
              10,
              18,
            ),
            child: Row(
              children: [
                Expanded(
                  flex: 5,
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding:
                        const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color:
                          Colors.white.withOpacity(0.14),
                          borderRadius:
                          BorderRadius.circular(20),
                        ),
                        child: const Text(
                          'GUIDED MEASUREMENT',
                          style: TextStyle(
                            color: Color(0xFFDBEAFE),
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.7,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Measure a\ncustomer',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 27,
                          height: 1.02,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.7,
                        ),
                      ),
                      const SizedBox(height: 9),
                      const Text(
                        'Use your phone camera\nto guide the measurement.',
                        style: TextStyle(
                          color: Color(0xFFBFDBFE),
                          fontSize: 12.5,
                          height: 1.4,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const Spacer(),
                      SizedBox(
                        height: 42,
                        child: ElevatedButton.icon(
                          onPressed: _openMeasurement,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor:
                            const Color(0xFF1D4ED8),
                            elevation: 0,
                            padding:
                            const EdgeInsets.symmetric(
                              horizontal: 14,
                            ),
                            shape:
                            RoundedRectangleBorder(
                              borderRadius:
                              BorderRadius.circular(13),
                            ),
                          ),
                          icon: const Icon(
                            Icons.camera_alt_rounded,
                            size: 18,
                          ),
                          label: const Text(
                            'Start Measuring',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  flex: 5,
                  child: _buildAssetImage(
                    assetPath:
                    'assets/images/tailor_hero.png',
                    fit: BoxFit.contain,
                    fallback:
                    const _HeroImagePlaceholder(),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics:
      const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      childAspectRatio: 2.1,
      children: [
        _buildQuickActionCard(
          title: 'Measure Customer',
          icon: Icons.straighten_rounded,
          backgroundColor: const Color(0xFFEFF6FF),
          iconColor: const Color(0xFF2563EB),
          onTap: _openMeasurement,
        ),
        _buildQuickActionCard(
          title: 'Customers',
          icon: Icons.people_alt_rounded,
          backgroundColor: const Color(0xFFF0FDF4),
          iconColor: const Color(0xFF16A34A),
          onTap: () {},
        ),
        _buildQuickActionCard(
          title: 'New Order',
          icon: Icons.post_add_rounded,
          backgroundColor: const Color(0xFFFFF7ED),
          iconColor: const Color(0xFFEA580C),
          onTap: () {},
        ),
        _buildQuickActionCard(
          title: 'Deliveries',
          icon: Icons.local_shipping_rounded,
          backgroundColor: const Color(0xFFFDF4FF),
          iconColor: const Color(0xFFA21CAF),
          onTap: () {},
        ),
      ],
    );
  }

  Widget _buildQuickActionCard({
    required String title,
    required IconData icon,
    required Color backgroundColor,
    required Color iconColor,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 13,
            vertical: 10,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: const Color(0xFFE2E8F0),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: backgroundColor,
                  borderRadius:
                  BorderRadius.circular(13),
                ),
                child: Icon(
                  icon,
                  color: iconColor,
                  size: 21,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    color: Color(0xFF1E293B),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader({
    required String title,
    required String actionText,
  }) {
    return Row(
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Color(0xFF111827),
            fontSize: 19,
            fontWeight: FontWeight.w800,
            letterSpacing: -0.3,
          ),
        ),
        const Spacer(),
        TextButton(
          onPressed: () {},
          style: TextButton.styleFrom(
            padding: EdgeInsets.zero,
            minimumSize: Size.zero,
            tapTargetSize:
            MaterialTapTargetSize.shrinkWrap,
          ),
          child: Text(
            actionText,
            style: const TextStyle(
              color: Color(0xFF2563EB),
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildGarments() {
    return SizedBox(
      height: 158,
      child: ListView(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        children: [
          _buildGarmentCard(
            title: "Women's Dress",
            imagePath:
            'assets/images/women_dress.png',
            backgroundColor:
            const Color(0xFFFFF1F2),
          ),
          const SizedBox(width: 12),
          _buildGarmentCard(
            title: "Men's Shirt",
            imagePath:
            'assets/images/men_shirt.png',
            backgroundColor:
            const Color(0xFFEFF6FF),
          ),
          const SizedBox(width: 12),
          _buildGarmentCard(
            title: 'Trousers',
            imagePath:
            'assets/images/trousers.png',
            backgroundColor:
            const Color(0xFFF0FDF4),
          ),
          const SizedBox(width: 12),
          _buildGarmentCard(
            title: 'Skirt',
            imagePath:
            'assets/images/skirt.png',
            backgroundColor:
            const Color(0xFFFFF7ED),
          ),
        ],
      ),
    );
  }

  Widget _buildGarmentCard({
    required String title,
    required String imagePath,
    required Color backgroundColor,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(20),
      child: InkWell(
        onTap: () {},
        borderRadius: BorderRadius.circular(20),
        child: Container(
          width: 142,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: const Color(0xFFE2E8F0),
            ),
          ),
          child: Column(
            children: [
              Expanded(
                child: Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    color: backgroundColor,
                    borderRadius:
                    BorderRadius.circular(15),
                  ),
                  child: _buildAssetImage(
                    assetPath: imagePath,
                    fit: BoxFit.contain,
                    fallback: const Icon(
                      Icons.checkroom_rounded,
                      color: Color(0xFF64748B),
                      size: 44,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Color(0xFF1E293B),
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildLearningCard() {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFFFF7ED),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(
              Icons.school_rounded,
              color: Color(0xFFEA580C),
              size: 26,
            ),
          ),
          const SizedBox(width: 13),
          const Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  'New to TailorGo?',
                  style: TextStyle(
                    color: Color(0xFF111827),
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Learn how camera-assisted measurement works.',
                  style: TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 11.5,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          const Icon(
            Icons.chevron_right_rounded,
            color: Color(0xFF94A3B8),
          ),
        ],
      ),
    );
  }

  Widget _buildAssetImage({
    required String assetPath,
    required BoxFit fit,
    required Widget fallback,
  }) {
    return Image.asset(
      assetPath,
      fit: fit,
      errorBuilder: (
          context,
          error,
          stackTrace,
          ) {
        return fallback;
      },
    );
  }

  Widget _buildBottomNavigation() {
    return Container(
      height: 76,
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(
            color: Color(0xFFE2E8F0),
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildNavItem(
              icon: Icons.home_rounded,
              label: 'Home',
              index: 0,
            ),
          ),
          Expanded(
            child: _buildNavItem(
              icon: Icons.people_alt_rounded,
              label: 'Customers',
              index: 1,
            ),
          ),
          Expanded(
            child: Center(
              child: GestureDetector(
                onTap: _openMeasurement,
                child: Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    gradient:
                    const LinearGradient(
                      colors: [
                        Color(0xFF2563EB),
                        Color(0xFF1D4ED8),
                      ],
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF2563EB)
                            .withOpacity(0.28),
                        blurRadius: 12,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: const Icon(
                    Icons.camera_alt_rounded,
                    color: Colors.white,
                    size: 25,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: _buildNavItem(
              icon: Icons.receipt_long_rounded,
              label: 'Orders',
              index: 3,
            ),
          ),
          Expanded(
            child: _buildNavItem(
              icon: Icons.person_outline_rounded,
              label: 'Account',
              index: 4,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildNavItem({
    required IconData icon,
    required String label,
    required int index,
  }) {
    final bool selected =
        _selectedIndex == index;

    return InkWell(
      onTap: () =>
          _onBottomNavigationTapped(index),
      child: Column(
        mainAxisAlignment:
        MainAxisAlignment.center,
        children: [
          Icon(
            icon,
            size: 22,
            color: selected
                ? const Color(0xFF2563EB)
                : const Color(0xFF94A3B8),
          ),
          const SizedBox(height: 3),
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: selected
                  ? FontWeight.w800
                  : FontWeight.w600,
              color: selected
                  ? const Color(0xFF2563EB)
                  : const Color(0xFF94A3B8),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroImagePlaceholder
    extends StatelessWidget {
  const _HeroImagePlaceholder();

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.08),
        borderRadius: BorderRadius.circular(22),
      ),
      child: const Column(
        mainAxisAlignment:
        MainAxisAlignment.center,
        children: [
          Icon(
            Icons.design_services_rounded,
            color: Color(0xFFBFDBFE),
            size: 58,
          ),
          SizedBox(height: 8),
          Text(
            'Add your tailoring\nillustration here',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFFDBEAFE),
              fontSize: 11,
              height: 1.3,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}