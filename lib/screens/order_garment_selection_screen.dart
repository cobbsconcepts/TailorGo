
import 'package:flutter/material.dart';

import 'order_setup_screen.dart';
import 'order_sleeve_selection_screen.dart';

class OrderGarmentSelectionScreen extends StatelessWidget {
  final String customerId;
  final String customerName;
  final String gender;

  const OrderGarmentSelectionScreen({
    super.key,
    required this.customerId,
    required this.customerName,
    required this.gender,
  });

  static const Color _navy = Color(0xFF142A63);
  static const Color _blue = Color(0xFF2167E8);
  static const Color _muted = Color(0xFF60769D);
  static const Color _border = Color(0xFFDDE7F7);
  static const Color _page = Color(0xFFF8FAFE);

  static const List<_GarmentOption> _garments = [
    _GarmentOption(
      name: "Women's Dress",
      image: 'assets/images/women_dress.png',
      icon: Icons.checkroom_rounded,
    ),
    _GarmentOption(
      name: "Men's Shirt",
      image: 'assets/images/men_shirt.png',
      icon: Icons.dry_cleaning_rounded,
    ),
    _GarmentOption(
      name: 'Trousers',
      image: 'assets/images/trousers.png',
      icon: Icons.accessibility_rounded,
    ),
    _GarmentOption(
      name: 'Skirt',
      image: 'assets/images/skirt.png',
      icon: Icons.checkroom_rounded,
    ),
  ];

  Future<void> _selectGarment(
    BuildContext context,
    _GarmentOption garment,
  ) async {
    bool? orderCreated;

    if (garment.name == "Men's Shirt") {
      orderCreated = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => OrderSleeveSelectionScreen(
            customerId: customerId,
            customerName: customerName,
            gender: gender,
          ),
        ),
      );
    } else {
      orderCreated = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => OrderSetupScreen(
            customerId: customerId,
            customerName: customerName,
            gender: gender,
            garmentName: garment.name,
          ),
        ),
      );
    }

    if (!context.mounted) return;

    if (orderCreated == true) {
      Navigator.pop(context, true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _page,
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: _navy,
        elevation: 0,
        centerTitle: true,
        title: const Text(
          'Choose Garment',
          style: TextStyle(
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 22, 20, 25),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(17),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(17),
                        border: Border.all(color: _border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 45,
                            height: 45,
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF2FF),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: const Icon(
                              Icons.person_rounded,
                              color: _blue,
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 13),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Creating an order for',
                                  style: TextStyle(
                                    color: _muted,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  customerName,
                                  style: const TextStyle(
                                    color: _navy,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 27),
                    const Text(
                      'What are you making?',
                      style: TextStyle(
                        color: _navy,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 7),
                    const Text(
                      'Choose one garment for this order.',
                      style: TextStyle(
                        color: _muted,
                        fontSize: 13.5,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 20),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _garments.length,
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 13,
                        mainAxisSpacing: 13,
                        childAspectRatio: 0.88,
                      ),
                      itemBuilder: (context, index) {
                        final garment = _garments[index];

                        return _GarmentCard(
                          garment: garment,
                          onTap: () => _selectGarment(context, garment),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GarmentOption {
  final String name;
  final String image;
  final IconData icon;

  const _GarmentOption({
    required this.name,
    required this.image,
    required this.icon,
  });
}

class _GarmentCard extends StatelessWidget {
  final _GarmentOption garment;
  final VoidCallback onTap;

  const _GarmentCard({
    super.key,
    required this.garment,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            border: Border.all(
              color: const Color(0xFFDDE7F7),
            ),
          ),
          padding: const EdgeInsets.all(12),
          child: Column(
            children: [
              Expanded(
                child: Image.asset(
                  garment.image,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return Icon(
                      garment.icon,
                      size: 65,
                      color: const Color(0xFF2167E8),
                    );
                  },
                ),
              ),
              const SizedBox(height: 10),
              Text(
                garment.name,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF142A63),
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    'Select',
                    style: TextStyle(
                      color: Color(0xFF2167E8),
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(width: 4),
                  Icon(
                    Icons.arrow_forward_rounded,
                    size: 14,
                    color: Color(0xFF2167E8),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
