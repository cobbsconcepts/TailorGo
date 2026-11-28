import 'package:flutter/material.dart';

import 'measurement_preparation_screen.dart';

class SleeveSelectionScreen extends StatefulWidget {
  final String customerId;
  final String customerName;
  final String gender;

  const SleeveSelectionScreen({
    super.key,
    required this.customerId,
    required this.customerName,
    required this.gender,
  });

  @override
  State<SleeveSelectionScreen> createState() =>
      _SleeveSelectionScreenState();
}

class _SleeveSelectionScreenState extends State<SleeveSelectionScreen> {
  String? _selectedSleeve;

  static const Color navy = Color(0xFF142A63);
  static const Color blue = Color(0xFF2167E8);
  static const Color background = Color(0xFFF8FAFE);
  static const Color muted = Color(0xFF64748B);

  void _continue() {
    final selected = _selectedSleeve;

    if (selected == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select a sleeve length first.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MeasurementPreparationScreen(
          customerId: widget.customerId,
          customerName: widget.customerName,
          gender: widget.gender,
          garmentName: "Men's Shirt - $selected",
          garmentImageAsset: 'assets/images/men_shirt.png',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: navy,
        centerTitle: true,
        title: const Text(
          'Men\'s Shirt',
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
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildProgress(),
                    const SizedBox(height: 28),

                    const Text(
                      'What sleeve length?',
                      style: TextStyle(
                        color: navy,
                        fontSize: 27,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                      ),
                    ),

                    const SizedBox(height: 8),

                    const Text(
                      'Choose the sleeve style for this shirt so TailorGo can guide the measurement correctly.',
                      style: TextStyle(
                        color: muted,
                        fontSize: 15,
                        height: 1.45,
                        fontWeight: FontWeight.w500,
                      ),
                    ),

                    const SizedBox(height: 26),

                    _buildSleeveCard(
                      title: 'Short Sleeve',
                      subtitle: 'Sleeve ends around the upper arm.',
                      icon: Icons.accessibility_new_rounded,
                      value: 'Short Sleeve',
                      backgroundColor: const Color(0xFFEAF2FF),
                    ),

                    const SizedBox(height: 16),

                    _buildSleeveCard(
                      title: 'Long Sleeve',
                      subtitle: 'Sleeve extends down to the wrist.',
                      icon: Icons.accessibility_new_rounded,
                      value: 'Long Sleeve',
                      backgroundColor: const Color(0xFFF3ECFF),
                    ),

                    const SizedBox(height: 24),

                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(17),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF7E8),
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: const Color(0xFFFFE2A9),
                        ),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            width: 42,
                            height: 42,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFE8B8),
                              borderRadius: BorderRadius.circular(13),
                            ),
                            child: const Icon(
                              Icons.info_outline_rounded,
                              color: Color(0xFF9A6500),
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 12),
                          const Expanded(
                            child: Column(
                              crossAxisAlignment:
                              CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'About sleeve measurement',
                                  style: TextStyle(
                                    color: Color(0xFF765000),
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                SizedBox(height: 5),
                                Text(
                                  'TailorGo will use the selected sleeve style when preparing the camera-assisted measurement. You can review and correct the result later.',
                                  style: TextStyle(
                                    color: Color(0xFF856B3A),
                                    fontSize: 12.5,
                                    height: 1.4,
                                    fontWeight: FontWeight.w500,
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
              ),
            ),

            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
              decoration: const BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(
                    color: Color(0xFFE6EAF1),
                  ),
                ),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  onPressed: _selectedSleeve == null
                      ? null
                      : _continue,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: blue,
                    disabledBackgroundColor:
                    const Color(0xFFD9E1F0),
                    foregroundColor: Colors.white,
                    disabledForegroundColor:
                    const Color(0xFF8A96AA),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(17),
                    ),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        'Continue',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(width: 9),
                      Icon(
                        Icons.arrow_forward_rounded,
                        size: 21,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildProgress() {
    return Row(
      children: [
        Expanded(
          child: Container(
            height: 6,
            decoration: BoxDecoration(
              color: blue,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Container(
            height: 6,
            decoration: BoxDecoration(
              color: blue,
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Container(
            height: 6,
            decoration: BoxDecoration(
              color: blue.withValues(alpha: 0.22),
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSleeveCard({
    required String title,
    required String subtitle,
    required String value,
    required IconData icon,
    required Color backgroundColor,
  }) {
    final bool selected = _selectedSleeve == value;

    return GestureDetector(
      onTap: () {
        setState(() {
          _selectedSleeve = value;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: double.infinity,
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: selected ? blue : const Color(0xFFE1E7F0),
            width: selected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(
                alpha: selected ? 0.06 : 0.025,
              ),
              blurRadius: selected ? 12 : 7,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 72,
              height: 86,
              decoration: BoxDecoration(
                color: backgroundColor,
                borderRadius: BorderRadius.circular(19),
              ),
              child: Icon(
                icon,
                color: blue,
                size: 38,
              ),
            ),

            const SizedBox(width: 16),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      color: navy,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      color: muted,
                      fontSize: 13.5,
                      height: 1.35,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(width: 12),

            AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              width: 27,
              height: 27,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? blue : Colors.transparent,
                border: Border.all(
                  color: selected
                      ? blue
                      : const Color(0xFFB8C3D4),
                  width: 2,
                ),
              ),
              child: selected
                  ? const Icon(
                Icons.check_rounded,
                color: Colors.white,
                size: 18,
              )
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}