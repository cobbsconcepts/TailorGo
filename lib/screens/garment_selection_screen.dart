import 'package:flutter/material.dart';
import 'measurement_preparation_screen.dart';

class GarmentSelectionScreen extends StatefulWidget {
  final String customerName;
  final String? gender;

  const GarmentSelectionScreen({
    super.key,
    required this.customerName,
    required this.gender,
  });

  @override
  State<GarmentSelectionScreen> createState() =>
      _GarmentSelectionScreenState();
}

class _GarmentSelectionScreenState extends State<GarmentSelectionScreen> {
  int? _selectedIndex;

  final List<_GarmentOption> _garments = const [
    _GarmentOption(
      name: "Women's Dress",
      imageAsset: 'assets/images/women_dress.png',
      icon: Icons.checkroom_rounded,
    ),
    _GarmentOption(
      name: "Men's Shirt",
      imageAsset: 'assets/images/men_shirt.png',
      icon: Icons.checkroom_rounded,
    ),
    _GarmentOption(
      name: 'Trousers',
      imageAsset: 'assets/images/trousers.png',
      icon: Icons.accessibility_new_rounded,
    ),
    _GarmentOption(
      name: 'Skirt',
      imageAsset: 'assets/images/skirt.png',
      icon: Icons.checkroom_rounded,
    ),
  ];

  void _continue() {
    if (_selectedIndex == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please choose a garment first.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final garment = _garments[_selectedIndex!];

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MeasurementPreparationScreen(
          customerName: widget.customerName,
          gender: widget.gender,
          garmentName: garment.name,
          garmentImageAsset: garment.imageAsset,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFFF8FAFC),
        foregroundColor: const Color(0xFF111827),
        title: const Text(
          'Choose Garment',
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 18,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Container(
                            height: 6,
                            decoration: BoxDecoration(
                              color: const Color(0xFF2563EB),
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Container(
                            height: 6,
                            decoration: BoxDecoration(
                              color: const Color(0xFF2563EB),
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Container(
                            height: 6,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE2E8F0),
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Container(
                            height: 6,
                            decoration: BoxDecoration(
                              color: const Color(0xFFE2E8F0),
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 22),

                    const Text(
                      'What are we measuring?',
                      style: TextStyle(
                        fontSize: 27,
                        height: 1.15,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF111827),
                      ),
                    ),

                    const SizedBox(height: 8),

                    Text(
                      'Choose the garment for ${widget.customerName}. '
                          'TailorGo will use it to determine the measurements needed.',
                      style: const TextStyle(
                        fontSize: 15,
                        height: 1.45,
                        color: Color(0xFF64748B),
                      ),
                    ),

                    const SizedBox(height: 22),

                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _garments.length,
                      gridDelegate:
                      const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 2,
                        crossAxisSpacing: 14,
                        mainAxisSpacing: 14,
                        childAspectRatio: 0.92,
                      ),
                      itemBuilder: (context, index) {
                        final garment = _garments[index];
                        final selected = _selectedIndex == index;

                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedIndex = index;
                            });
                          },
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(
                                color: selected
                                    ? const Color(0xFF2563EB)
                                    : const Color(0xFFE2E8F0),
                                width: selected ? 2 : 1,
                              ),
                              boxShadow: selected
                                  ? [
                                const BoxShadow(
                                  color: Color(0x182563EB),
                                  blurRadius: 12,
                                  offset: Offset(0, 5),
                                ),
                              ]
                                  : null,
                            ),
                            child: Stack(
                              children: [
                                Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Expanded(
                                        child: Padding(
                                          padding: const EdgeInsets.all(6),
                                          child: Image.asset(
                                            garment.imageAsset,
                                            fit: BoxFit.contain,
                                            errorBuilder: (_, __, ___) {
                                              return Icon(
                                                garment.icon,
                                                size: 62,
                                                color: const Color(0xFF2563EB),
                                              );
                                            },
                                          ),
                                        ),
                                      ),

                                      const SizedBox(height: 8),

                                      Text(
                                        garment.name,
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontSize: 15,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF111827),
                                        ),
                                      ),

                                      const SizedBox(height: 8),
                                    ],
                                  ),
                                ),

                                if (selected)
                                  const Positioned(
                                    top: 0,
                                    right: 0,
                                    child: CircleAvatar(
                                      radius: 13,
                                      backgroundColor: Color(0xFF2563EB),
                                      child: Icon(
                                        Icons.check_rounded,
                                        size: 17,
                                        color: Colors.white,
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),

            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              decoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x14000000),
                    blurRadius: 12,
                    offset: Offset(0, -4),
                  ),
                ],
              ),
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _continue,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    'Continue',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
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
  final String imageAsset;
  final IconData icon;

  const _GarmentOption({
    required this.name,
    required this.imageAsset,
    required this.icon,
  });
}