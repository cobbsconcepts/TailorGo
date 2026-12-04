import 'package:flutter/material.dart';

import '../data/local/tailorgo_database.dart';
import '../services/sync_refresh_notifier.dart';
import '../main.dart';
import 'edit_customer_screen.dart';
import 'garment_selection_screen.dart';
import 'manual_measurement_entry_screen.dart';
import 'order_details_screen.dart';
import 'order_garment_selection_screen.dart';

class CustomerProfileScreen extends StatefulWidget {
  final String customerId;

  const CustomerProfileScreen({super.key, required this.customerId});

  @override
  State<CustomerProfileScreen> createState() => _CustomerProfileScreenState();
}

class _CustomerProfileScreenState extends State<CustomerProfileScreen> {
  Map<String, dynamic>? _customer;
  List<Map<String, dynamic>> _measurementSets = [];
  List<Map<String, dynamic>> _orders = [];

  bool _isLoading = true;
  bool _isLoadingMeasurements = true;
  bool _isLoadingOrders = true;

  String? _errorMessage;
  String? _measurementError;
  String? _orderError;

  @override
  void initState() {
    super.initState();
    SyncRefreshNotifier.revision.addListener(_onSyncDataChanged);
    _loadCustomer();
  }

  void _onSyncDataChanged() {
    if (!mounted) return;
    _loadCustomer();
  }

  @override
  void dispose() {
    SyncRefreshNotifier.revision.removeListener(_onSyncDataChanged);
    super.dispose();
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

    if (_customer != null) {
      await Future.wait([_loadMeasurements(), _loadOrders()]);
    }
  }

  Future<void> _loadMeasurements() async {
    if (!mounted) return;

    setState(() {
      _isLoadingMeasurements = true;
      _measurementError = null;
    });

    try {
      final results = await TailorGoDatabase.instance
          .getMeasurementSetsForCustomer(widget.customerId);

      if (!mounted) return;

      setState(() {
        _measurementSets = results
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
        _isLoadingMeasurements = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoadingMeasurements = false;
        _measurementError = 'Unable to load saved measurements.';
      });
    }
  }

  Future<void> _loadOrders() async {
    if (!mounted) return;

    setState(() {
      _isLoadingOrders = true;
      _orderError = null;
    });

    try {
      final results = await TailorGoDatabase.instance.getOrders(
        customerId: widget.customerId,
      );

      if (!mounted) return;

      setState(() {
        _orders = results
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
        _isLoadingOrders = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isLoadingOrders = false;
        _orderError = 'Unable to load this customerâ€™s orders.';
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

  String _formatDateTime(dynamic value) {
    if (value == null) return 'Date not available';

    final date = DateTime.tryParse(value.toString());
    if (date == null) return 'Date not available';

    final localDate = date.toLocal();
    final hour = localDate.hour == 0
        ? 12
        : localDate.hour > 12
        ? localDate.hour - 12
        : localDate.hour;
    final minute = localDate.minute.toString().padLeft(2, '0');
    final period = localDate.hour >= 12 ? 'PM' : 'AM';

    return '${_formatDate(value)} â€¢ $hour:$minute $period';
  }

  String _formatLabel(String value) {
    return value
        .replaceAll('_', ' ')
        .split(' ')
        .where((word) => word.isNotEmpty)
        .map((word) => word[0].toUpperCase() + word.substring(1))
        .join(' ');
  }

  String _formatMeasurementValue(dynamic value) {
    if (value == null) return 'Not entered';
    return value.toString();
  }

  Map<String, dynamic> _getMeasurements(Map<String, dynamic> measurementSet) {
    final rawMeasurements = measurementSet['measurements'];

    if (rawMeasurements is Map) {
      return Map<String, dynamic>.from(rawMeasurements);
    }

    return {};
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

    await _loadCustomer();
  }

  Future<void> _startMeasurement() async {
    if (_customer == null) return;

    final gender = _customer?['gender']?.toString() ?? '';

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => GarmentSelectionScreen(
          customerId: widget.customerId,
          customerName: _name,
          gender: gender,
        ),
      ),
    );

    if (!mounted) return;

    await _loadMeasurements();
  }

  Future<void> _startOrder() async {
    if (_customer == null) return;

    final gender = _customer?['gender']?.toString() ?? '';

    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => OrderGarmentSelectionScreen(
          customerId: widget.customerId,
          customerName: _name,
          gender: gender,
        ),
      ),
    );

    if (!mounted) return;

    await _loadOrders();

    if (result == true) {
      _showMessage('Order created successfully.');
    }
  }

  Future<void> _openOrder(Map<String, dynamic> order) async {
    final orderId = order['id']?.toString();

    if (orderId == null || orderId.isEmpty) {
      _showMessage('Unable to open this order.');
      return;
    }

    await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => OrderDetailsScreen(orderId: orderId)),
    );

    if (!mounted) return;

    await _loadOrders();
  }

  Future<void> _editMeasurementSet(Map<String, dynamic> measurementSet) async {
    final measurementSetId = measurementSet['id']?.toString();

    if (measurementSetId == null || measurementSetId.isEmpty) {
      _showMessage('Unable to open this measurement set.');
      return;
    }

    final garmentName = measurementSet['garment_type']?.toString() ?? 'Garment';

    final gender = _customer?['gender']?.toString() ?? '';

    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ManualMeasurementEntryScreen(
          customerId: widget.customerId,
          customerName: _name,
          gender: gender,
          garmentName: garmentName,
          measurementSetId: measurementSetId,
        ),
      ),
    );

    if (!mounted) return;

    await _loadMeasurements();
  }

  Future<void> _deleteMeasurementSet(
    Map<String, dynamic> measurementSet,
  ) async {
    final measurementSetId = measurementSet['id']?.toString();

    if (measurementSetId == null || measurementSetId.isEmpty) {
      _showMessage('Unable to delete this measurement set.');
      return;
    }

    final garmentName =
        measurementSet['garment_type']?.toString() ?? 'these measurements';

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text(
            'Delete measurements?',
            style: TextStyle(fontWeight: FontWeight.w800),
          ),
          content: Text(
            'Are you sure you want to delete the saved $garmentName measurements for $_name? This action will remove them from the customer profile.',
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              style: TextButton.styleFrom(foregroundColor: Colors.red),
              child: const Text(
                'Delete',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      final deletedCount = await TailorGoDatabase.instance
          .softDeleteMeasurementSet(measurementSetId);

      if (!mounted) return;

      if (deletedCount > 0) {
        await _loadMeasurements();

        if (!mounted) return;

        _showMessage('Measurements deleted.');
      } else {
        _showMessage('These measurements could not be found.');
        await _loadMeasurements();
      }
    } catch (e) {
      if (!mounted) return;

      _showMessage('Unable to delete these measurements. Please try again.');
    }
  }

  String _orderStatusLabel(String? status) {
    switch (status) {
      case 'new':
        return 'New';
      case 'in_progress':
        return 'In Progress';
      case 'ready':
        return 'Ready';
      case 'delivered':
        return 'Delivered';
      default:
        return 'Unknown';
    }
  }

  Color _orderStatusColor(String? status) {
    switch (status) {
      case 'new':
        return const Color(0xFF2563EB);
      case 'in_progress':
        return const Color(0xFFD97706);
      case 'ready':
        return const Color(0xFF059669);
      case 'delivered':
        return const Color(0xFF64748B);
      default:
        return TailorGoColors.muted;
    }
  }

  IconData _orderStatusIcon(String? status) {
    switch (status) {
      case 'new':
        return Icons.fiber_new_rounded;
      case 'in_progress':
        return Icons.sync_rounded;
      case 'ready':
        return Icons.check_circle_outline_rounded;
      case 'delivered':
        return Icons.local_shipping_outlined;
      default:
        return Icons.help_outline_rounded;
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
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
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: TailorGoColors.blue),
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
          const SizedBox(height: 12),
          _buildNewOrderButton(),
          const SizedBox(height: 12),
          _buildEditButton(),
          const SizedBox(height: 28),
          _buildOrdersSection(),
          const SizedBox(height: 28),
          _buildSavedMeasurementsSection(),
        ],
      ),
    );
  }

  Widget _buildProfileHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 25),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [TailorGoColors.navy, Color(0xFF1B3C88)],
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
        border: Border.all(color: TailorGoColors.border),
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
          _detailRow(icon: Icons.wc_rounded, label: 'Gender', value: _gender),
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
          child: Icon(icon, color: TailorGoColors.blue, size: 19),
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
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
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

  Widget _buildNewOrderButton() {
    return SizedBox(
      height: 54,
      child: ElevatedButton.icon(
        onPressed: _startOrder,
        icon: const Icon(Icons.add_shopping_cart_rounded),
        label: const Text(
          'Create New Order',
          style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
        ),
        style: ElevatedButton.styleFrom(
          backgroundColor: TailorGoColors.blue,
          foregroundColor: Colors.white,
          elevation: 0,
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
          style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w700),
        ),
        style: OutlinedButton.styleFrom(
          foregroundColor: TailorGoColors.blue,
          side: const BorderSide(color: TailorGoColors.border),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
          ),
        ),
      ),
    );
  }

  Widget _buildOrdersSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Orders',
                style: TextStyle(
                  color: TailorGoColors.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (!_isLoadingOrders && _orders.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: TailorGoColors.blueLight,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${_orders.length}',
                  style: const TextStyle(
                    color: TailorGoColors.blue,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 5),
        const Text(
          'Garments ordered by this customer.',
          style: TextStyle(color: TailorGoColors.muted, fontSize: 12.5),
        ),
        const SizedBox(height: 15),
        if (_isLoadingOrders)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 25),
            child: Center(
              child: CircularProgressIndicator(color: TailorGoColors.blue),
            ),
          )
        else if (_orderError != null)
          _buildOrderError()
        else if (_orders.isEmpty)
          _buildEmptyOrders()
        else
          ..._orders.map(_buildOrderCard),
      ],
    );
  }

  Widget _buildEmptyOrders() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 25),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TailorGoColors.border),
      ),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: TailorGoColors.blueLight,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.shopping_bag_outlined,
              color: TailorGoColors.blue,
              size: 25,
            ),
          ),
          const SizedBox(height: 13),
          const Text(
            'No orders yet',
            style: TextStyle(
              color: TailorGoColors.text,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Orders created for this customer will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: TailorGoColors.muted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
          const SizedBox(height: 15),
          TextButton.icon(
            onPressed: _startOrder,
            icon: const Icon(Icons.add_rounded),
            label: const Text('Create an order'),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderError() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: TailorGoColors.border),
      ),
      child: Column(
        children: [
          Text(
            _orderError!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: TailorGoColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: _loadOrders,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try Again'),
          ),
        ],
      ),
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> order) {
    final garmentType = order['garment_type']?.toString() ?? 'Garment';

    final styleName = order['style_name']?.toString() ?? '';

    final status = order['status']?.toString() ?? '';

    final orderDate = order['order_date'];
    final dueDate = order['due_date'];

    final statusColor = _orderStatusColor(status);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => _openOrder(order),
        borderRadius: BorderRadius.circular(17),
        child: Container(
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(17),
            border: Border.all(color: TailorGoColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 45,
                    height: 45,
                    decoration: BoxDecoration(
                      color: TailorGoColors.blueLight,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.checkroom_rounded,
                      color: TailorGoColors.blue,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          garmentType,
                          style: const TextStyle(
                            color: TailorGoColors.text,
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        if (styleName.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            styleName,
                            style: const TextStyle(
                              color: TailorGoColors.blue,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          _orderStatusIcon(status),
                          color: statusColor,
                          size: 14,
                        ),
                        const SizedBox(width: 5),
                        Text(
                          _orderStatusLabel(status),
                          style: TextStyle(
                            color: statusColor,
                            fontSize: 10.5,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 15),
              const Divider(color: TailorGoColors.border, height: 1),
              const SizedBox(height: 13),
              Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    color: TailorGoColors.muted,
                    size: 15,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Order date',
                    style: TextStyle(
                      color: TailorGoColors.muted,
                      fontSize: 11.5,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    _formatDate(orderDate),
                    style: const TextStyle(
                      color: TailorGoColors.text,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Icon(
                    Icons.event_available_outlined,
                    color: TailorGoColors.muted,
                    size: 15,
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Due date',
                    style: TextStyle(
                      color: TailorGoColors.muted,
                      fontSize: 11.5,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    dueDate == null ? 'Not set' : _formatDate(dueDate),
                    style: const TextStyle(
                      color: TailorGoColors.text,
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSavedMeasurementsSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Expanded(
              child: Text(
                'Saved Measurements',
                style: TextStyle(
                  color: TailorGoColors.text,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            if (!_isLoadingMeasurements && _measurementSets.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: TailorGoColors.blueLight,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${_measurementSets.length}',
                  style: const TextStyle(
                    color: TailorGoColors.blue,
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 5),
        const Text(
          'Measurements saved for this customer.',
          style: TextStyle(color: TailorGoColors.muted, fontSize: 12.5),
        ),
        const SizedBox(height: 15),
        if (_isLoadingMeasurements)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 25),
            child: Center(
              child: CircularProgressIndicator(color: TailorGoColors.blue),
            ),
          )
        else if (_measurementError != null)
          _buildMeasurementError()
        else if (_measurementSets.isEmpty)
          _buildEmptyMeasurements()
        else
          ..._measurementSets.map(_buildMeasurementCard),
      ],
    );
  }

  Widget _buildEmptyMeasurements() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 25),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: TailorGoColors.border),
      ),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: TailorGoColors.blueLight,
              borderRadius: BorderRadius.circular(16),
            ),
            child: const Icon(
              Icons.straighten_rounded,
              color: TailorGoColors.blue,
              size: 25,
            ),
          ),
          const SizedBox(height: 13),
          const Text(
            'No measurements yet',
            style: TextStyle(
              color: TailorGoColors.text,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'Measurements you save for this customer will appear here.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: TailorGoColors.muted,
              fontSize: 12,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMeasurementError() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: TailorGoColors.border),
      ),
      child: Column(
        children: [
          Text(
            _measurementError!,
            textAlign: TextAlign.center,
            style: const TextStyle(color: TailorGoColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 10),
          TextButton.icon(
            onPressed: _loadMeasurements,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try Again'),
          ),
        ],
      ),
    );
  }

  Widget _buildMeasurementCard(Map<String, dynamic> measurementSet) {
    final garmentType = measurementSet['garment_type']?.toString() ?? 'Garment';

    final styleName = measurementSet['style_name']?.toString() ?? '';

    final unit = measurementSet['unit']?.toString().toLowerCase() ?? 'cm';

    final measurements = _getMeasurements(measurementSet);

    final notes = measurementSet['notes']?.toString().trim() ?? '';

    final createdAt = measurementSet['created_at'];
    final updatedAt = measurementSet['updated_at'];

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: TailorGoColors.border),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(
          dividerColor: Colors.transparent,
          splashColor: TailorGoColors.blueLight,
        ),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 7),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          leading: Container(
            width: 43,
            height: 43,
            decoration: BoxDecoration(
              color: TailorGoColors.blueLight,
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.checkroom_rounded,
              color: TailorGoColors.blue,
              size: 22,
            ),
          ),
          title: Text(
            garmentType,
            style: const TextStyle(
              color: TailorGoColors.text,
              fontSize: 14,
              fontWeight: FontWeight.w800,
            ),
          ),
          subtitle: Padding(
            padding: const EdgeInsets.only(top: 5),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (styleName.isNotEmpty)
                  Text(
                    styleName,
                    style: const TextStyle(
                      color: TailorGoColors.blue,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                const SizedBox(height: 4),
                Text(
                  'Created: ${_formatDateTime(createdAt)}',
                  style: const TextStyle(
                    color: TailorGoColors.muted,
                    fontSize: 11,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Last updated: ${_formatDateTime(updatedAt ?? createdAt)}',
                  style: const TextStyle(
                    color: TailorGoColors.muted,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          children: [
            const Divider(color: TailorGoColors.border, height: 18),
            if (measurements.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No measurement values were found.',
                  style: TextStyle(color: TailorGoColors.muted, fontSize: 12),
                ),
              )
            else
              ...measurements.entries.map(
                (entry) => _buildMeasurementRow(
                  label: _formatLabel(entry.key),
                  value: _formatMeasurementValue(entry.value),
                  unit: unit,
                ),
              ),
            if (notes.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: TailorGoColors.page,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Notes',
                      style: TextStyle(
                        color: TailorGoColors.muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      notes,
                      style: const TextStyle(
                        color: TailorGoColors.text,
                        fontSize: 12.5,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _editMeasurementSet(measurementSet),
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: const Text('Edit'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: TailorGoColors.blue,
                      side: const BorderSide(color: TailorGoColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => _deleteMeasurementSet(measurementSet),
                    icon: const Icon(Icons.delete_outline_rounded, size: 17),
                    label: const Text('Delete'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red,
                      side: BorderSide(
                        color: Colors.red.withValues(alpha: 0.25),
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMeasurementRow({
    required String label,
    required String value,
    required String unit,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                color: TailorGoColors.muted,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Text(
            '$value $unit',
            style: const TextStyle(
              color: TailorGoColors.text,
              fontSize: 13,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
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
              style: const TextStyle(color: TailorGoColors.muted, fontSize: 14),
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
