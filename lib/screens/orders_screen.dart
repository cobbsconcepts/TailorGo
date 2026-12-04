import 'package:flutter/material.dart';

import '../data/local/tailorgo_database.dart';
import '../services/sync_refresh_notifier.dart';
import 'order_details_screen.dart';

class OrdersScreen extends StatefulWidget {
  const OrdersScreen({super.key});

  @override
  State<OrdersScreen> createState() => _OrdersScreenState();
}

class _OrdersScreenState extends State<OrdersScreen> {
  static const Map<String, String> _statusLabels = {
    'all': 'All',
    'new': 'New',
    'in_progress': 'In Progress',
    'ready': 'Ready',
    'delivered': 'Delivered',
  };

  String _selectedStatus = 'all';
  bool _isLoading = true;
  String? _errorMessage;
  List<Map<String, dynamic>> _orders = [];

  @override
  void initState() {
    super.initState();
    SyncRefreshNotifier.revision.addListener(_onSyncDataChanged);
    _loadOrders();
  }

  void _onSyncDataChanged() {
    if (!mounted) return;
    _loadOrders();
  }

  @override
  void dispose() {
    SyncRefreshNotifier.revision.removeListener(_onSyncDataChanged);
    super.dispose();
  }

  Future<void> _loadOrders() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final results = await TailorGoDatabase.instance.getOrders(
        status: _selectedStatus == 'all' ? null : _selectedStatus,
      );

      if (!mounted) return;

      setState(() {
        _orders = results;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _errorMessage = 'Could not load orders.';
      });
    }
  }

  Future<void> _openOrder(Map<String, dynamic> order) async {
    final orderId = order['id']?.toString();

    if (orderId == null || orderId.isEmpty) return;

    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => OrderDetailsScreen(orderId: orderId)),
    );

    if (!mounted) return;

    await _loadOrders();
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null || value is! String) return null;
    return DateTime.tryParse(value);
  }

  String _formatDate(dynamic value) {
    final date = _parseDate(value);

    if (date == null) return 'Not set';

    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'in_progress':
        return const Color(0xFF2167E8);
      case 'ready':
        return const Color(0xFF23945B);
      case 'delivered':
        return const Color(0xFF8067D8);
      case 'new':
      default:
        return const Color(0xFFF28C28);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFE),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Text(
          'Orders',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh orders',
            onPressed: _loadOrders,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildStatusFilters(),
          Expanded(child: _buildOrderList()),
        ],
      ),
    );
  }

  Widget _buildStatusFilters() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 14),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: _statusLabels.entries.map((entry) {
            final selected = _selectedStatus == entry.key;

            return Padding(
              padding: const EdgeInsets.only(right: 8),
              child: ChoiceChip(
                label: Text(entry.value),
                selected: selected,
                onSelected: (_) {
                  if (_selectedStatus == entry.key) return;

                  setState(() {
                    _selectedStatus = entry.key;
                  });

                  _loadOrders();
                },
                selectedColor: const Color(0xFFEAF2FF),
                backgroundColor: const Color(0xFFF5F7FB),
                side: BorderSide(
                  color: selected
                      ? const Color(0xFF2167E8)
                      : const Color(0xFFDDE7F7),
                ),
                labelStyle: TextStyle(
                  color: selected
                      ? const Color(0xFF2167E8)
                      : const Color(0xFF60769D),
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
                showCheckmark: false,
              ),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildOrderList() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.cloud_off_outlined,
                size: 48,
                color: Colors.grey,
              ),
              const SizedBox(height: 12),
              Text(_errorMessage!),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadOrders,
                child: const Text('Try Again'),
              ),
            ],
          ),
        ),
      );
    }

    if (_orders.isEmpty) {
      return _buildEmptyState();
    }

    return RefreshIndicator(
      onRefresh: _loadOrders,
      child: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _orders.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          return _buildOrderCard(_orders[index]);
        },
      ),
    );
  }

  Widget _buildEmptyState() {
    final message = _selectedStatus == 'all'
        ? 'Your orders will appear here.'
        : 'There are no ${_statusLabels[_selectedStatus]!.toLowerCase()} orders.';

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 82,
              height: 82,
              decoration: const BoxDecoration(
                color: Color(0xFFEAF2FF),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.receipt_long_outlined,
                size: 40,
                color: Color(0xFF2167E8),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'No orders yet',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.w800,
                color: Color(0xFF10265A),
              ),
            ),
            const SizedBox(height: 7),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Color(0xFF60769D), fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> order) {
    final status = order['status'] as String? ?? 'new';
    final statusColor = _statusColor(status);
    final customerName = order['customer_name'] as String? ?? 'Customer';
    final garmentType = order['garment_type'] as String? ?? 'Garment';
    final styleName = order['style_name'] as String? ?? '';
    final dueDate = order['due_date'];

    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: () => _openOrder(order),
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFFDDE7F7)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      customerName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF10265A),
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _statusLabels[status] ?? 'New',
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  const Icon(
                    Icons.checkroom_outlined,
                    color: Color(0xFF2167E8),
                    size: 20,
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      styleName.isEmpty
                          ? garmentType
                          : '$garmentType â€¢ $styleName',
                      style: const TextStyle(
                        color: Color(0xFF10265A),
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: Color(0xFF60769D),
                  ),
                ],
              ),
              const SizedBox(height: 13),
              const Divider(height: 1),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _buildDateInfo(
                      icon: Icons.calendar_today_outlined,
                      label: 'Order date',
                      value: _formatDate(order['order_date']),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildDateInfo(
                      icon: Icons.event_outlined,
                      label: 'Due date',
                      value: _formatDate(dueDate),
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

  Widget _buildDateInfo({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: const Color(0xFF60769D)),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF60769D),
                  fontSize: 10.5,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: const TextStyle(
                  color: Color(0xFF10265A),
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
