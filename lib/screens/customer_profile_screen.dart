
import 'package:flutter/material.dart';

import '../data/local/tailorgo_database.dart';
import '../main.dart';
import 'edit_customer_screen.dart';
import 'garment_selection_screen.dart';

class CustomerProfileScreen extends StatefulWidget {
  final String customerId;

  const CustomerProfileScreen({
    super.key,
    required this.customerId,
  });

  @override
  State<CustomerProfileScreen> createState() =>
      _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends State<CustomerProfileScreen> {
  Map<String, dynamic>? _customer;
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadCustomer();
  }

  Future<void> _loadCustomer() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final customer = await TailorGoDatabase.instance.getCustomerById(
        widget.customerId,
      );

      if (!mounted) return;

      setState(() {
        _customer = customer;
        _isLoading = false;

        if (customer == null) {
          _errorMessage = 'This customer could not be found.';
        }
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = 'Unable to load customer details.';
      });
    }
  }

  String get _name {
    return _customer?['name']?.toString() ?? 'Customer';
  }

  String get _phone {
    final phone = _customer?['phone']?.toString().trim() ?? '';
    return phone.isEmpty ? 'No phone number added' : phone;
  }

  String get _gender {
    final gender = _customer?['gender']?.toString().toLowerCase();

    if (gender == 'female') return 'Female';
    if (gender == 'male') return 'Male';

    return 'Not specified';
  }

  String _initials(String name) {
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();

    if (parts.isEmpty) return '?';
    if (parts.length == 1) return parts.first[0].toUpperCase();

    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String _formatDate(dynamic value) {
    if (value == null) return 'Not available';

    final date = DateTime.tryParse(value.toString());
    if (date == null) return 'Not available';

    final localDate = date.toLocal();

    const months = [
      'January',
      'February',
      'March',
      'April',
      'May',
      'June',
      'July',
      'August',
      'September',
      'October',
      'November',
      'December',
    ];

    return '${localDate.day} ${months[localDate.month - 1]} ${localDate.year}';
  }

  Future<void> _editCustomer() async {
    if (_customer == null) return;

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => EditCustomerScreen(
          customerId: widget.customerId,
          initialName: _name,
          initialPhone: _customer?['phone']?.toString(),
        ),
      ),
    );

    if (!mounted) return;

    _loadCustomer();
  }

  void _startMeasurement() {
    if (_customer == null) return;

    final gender = _customer?['gender']?.toString() ?? '';

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GarmentSelectionScreen(
          customerId: widget.customerId,
          customerName: _name,
          gender: gender,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: TailorGoColors.page,
      appBar: AppBar(
        backgroundColor: TailorGoColors.page,
        foregroundColor: TailorGoColors.text,
        elevation: 0,
        title: const Text(
          'Customer Profile',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(
          color: TailorGoColors.blue,
        ),
      );
    }

    if (_errorMessage != null || _customer == null) {
      return _buildErrorState();
    }

    return RefreshIndicator(
      color: TailorGoColors.blue,
      onRefresh: _loadCustomer,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 30),
        children: [
          _buildProfileHeader(),
          const SizedBox(height: 22),
          _buildDetailsCard(),
          const SizedBox(height: 22),
          _buildMeasurementButton(),
          const SizedBox(height: 14),
          _buildEditButton(),
        ],
      ),
    );
  }

  Widget _buildProfileHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 20,
        vertical: 25,
      ),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            TailorGoColors.navy,
            Color(0xFF1B3C88),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        children: [
          Container(
            width: 82,
            height: 82,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.15),
              shape: BoxShape.circle,
              border: Border.all(
                color: Colors.white.withValues(alpha: 0.35),
                width: 2,
              ),
            ),
            alignment: Alignment.center,
            child: Text(
              _initials(_name),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 27,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(height: 15),
          Text(
            _name,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            _gender,
            style: const TextStyle(
              color: Color(0xFFBFD3FF),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDetailsCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: TailorGoColors.border,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Customer information',
            style: TextStyle(
              color: TailorGoColors.text,
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 18),
          _detailRow(
            icon: Icons.person_outline_rounded,
            label: 'Full name',
            value: _name,
          ),
          const SizedBox(height: 17),
          _detailRow(
            icon: Icons.phone_outlined,
            label: 'Phone number',
            value: _phone,
          ),
          const SizedBox(height: 17),
          _detailRow(
            icon: Icons.wc_rounded,
            label: 'Gender',
            value: _gender,
          ),
          const SizedBox(height: 17),
          _detailRow(
            icon: Icons.calendar_today_outlined,
            label: 'Customer since',
            value: _formatDate(_customer?['created_at']),
          ),
        ],
      ),
    );
  }

  Widget _detailRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: TailorGoColors.blueLight,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(
            icon,
            color: TailorGoColors.blue,
            size: 19,
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: TailorGoColors.muted,
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  color: TailorGoColors.text,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildMeasurementButton() {
    return SizedBox(
      height: 54,
      child: ElevatedButton.icon(
        onPressed: _startMeasurement,
        icon: const Icon(Icons.straighten_rounded),
        label: const Text(
          'Measure This Customer',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: TailorGoColors.navy,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
    );
  }

  Widget _buildEditButton() {
    return SizedBox(
      height: 52,
      child: OutlinedButton.icon(
        onPressed: _editCustomer,
        icon: const Icon(Icons.edit_outlined),
        label: const Text(
          'Edit Customer Details',
          style: TextStyle(
            fontSize: 13.5,
            fontWeight: FontWeight.w700,
          ),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: TailorGoColors.blue,
          side: const BorderSide(
            color: TailorGoColors.border,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
    );
  }

  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(
              Icons.person_search_rounded,
              color: TailorGoColors.muted,
              size: 48,
            ),
            const SizedBox(height: 15),
            Text(
              _errorMessage ?? 'Customer not found.',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: TailorGoColors.muted,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 18),
            ElevatedButton(
              onPressed: _loadCustomer,
              child: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}
