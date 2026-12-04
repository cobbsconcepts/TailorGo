
import 'package:flutter/material.dart';

import 'order_setup_screen.dart';

class OrderSleeveSelectionScreen extends StatefulWidget {
  final String customerId;
  final String customerName;
  final String gender;

  const OrderSleeveSelectionScreen({
    super.key,
    required this.customerId,
    required this.customerName,
    required this.gender,
  });

  @override
  State<OrderSleeveSelectionScreen> createState() =>
      _OrderSleeveSelectionScreenState();
}

class _OrderSleeveSelectionScreenState
    extends State<OrderSleeveSelectionScreen> {
  static const Color _navy = Color(0xFF142A63);
  static const Color _blue = Color(0xFF2167E8);
  static const Color _muted = Color(0xFF60769D);
  static const Color _border = Color(0xFFDDE7F7);
  static const Color _page = Color(0xFFF8FAFE);

  String? _selectedSleeve;

  Future<void> _continue() async {
    if (_selectedSleeve == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please choose a sleeve style.'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    final orderCreated = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => OrderSetupScreen(
          customerId: widget.customerId,
          customerName: widget.customerName,
          gender: widget.gender,
          garmentName: "Men's Shirt - $_selectedSleeve",
        ),
      ),
    );

    if (!mounted) return;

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
          'Choose Sleeve Style',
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
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 25),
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
                          const Icon(
                            Icons.person_rounded,
                            color: _blue,
                            size: 25,
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Customer',
                                  style: TextStyle(
                                    color: _muted,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  widget.customerName,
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
                    const SizedBox(height: 28),
                    const Text(
                      'Which sleeve style?',
                      style: TextStyle(
                        color: _navy,
                        fontSize: 23,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 7),
                    const Text(
                      'Choose the type of shirt sleeve for this order.',
                      style: TextStyle(
                        color: _muted,
                        fontSize: 13.5,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 22),
                    _buildSleeveOption(
                      title: 'Short Sleeve',
                      subtitle: 'A shirt with shorter sleeves',
                      icon: Icons.checkroom_rounded,
                    ),
                    const SizedBox(height: 14),
                    _buildSleeveOption(
                      title: 'Long Sleeve',
                      subtitle: 'A shirt with full-length sleeves',
                      icon: Icons.dry_cleaning_rounded,
                    ),
                  ],
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
              color: Colors.white,
              child: SizedBox(
                width: double.infinity,
                height: 54,
                child: ElevatedButton(
                  onPressed: _continue,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _blue,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                  child: const Text(
                    'Continue',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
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

  Widget _buildSleeveOption({
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final selected = _selectedSleeve == title;

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(17),
      child: InkWell(
        onTap: () {
          setState(() {
            _selectedSleeve = title;
          });
        },
        borderRadius: BorderRadius.circular(17),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(17),
            border: Border.all(
              color: selected ? _blue : _border,
              width: selected ? 2 : 1,
            ),
            color: selected ? const Color(0xFFEAF2FF) : Colors.white,
          ),
          child: Row(
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2FF),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  icon,
                  color: _blue,
                  size: 27,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked_rounded
                    : Icons.radio_button_unchecked_rounded,
                color: selected ? _blue : _muted,
                size: 23,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
