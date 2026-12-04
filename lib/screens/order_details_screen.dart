import 'package:flutter/material.dart';

import '../data/local/tailorgo_database.dart';
import '../services/sync_refresh_notifier.dart';

class OrderDetailsScreen extends StatefulWidget {
  final String orderId;

  const OrderDetailsScreen({super.key, required this.orderId});

  @override
  State<OrderDetailsScreen> createState() => _OrderDetailsScreenState();
}

class _OrderDetailsScreenState extends State<OrderDetailsScreen> {
  final _notesController = TextEditingController();

  Map<String, dynamic>? _order;
  DateTime? _dueDate;

  bool _isLoading = true;
  bool _isSaving = false;
  bool _isUpdatingStatus = false;

  static const Map<String, String> _statusLabels = {
    'new': 'New',
    'in_progress': 'In Progress',
    'ready': 'Ready',
    'delivered': 'Delivered',
  };

  static const Map<String, String> _measurementLabels = {
    'neck': 'Neck',
    'chest': 'Chest',
    'bust': 'Bust',
    'waist': 'Waist',
    'hip': 'Hip',
    'shoulder_width': 'Shoulder Width',
    'shirt_length': 'Shirt Length',
    'sleeve_length': 'Sleeve Length',
    'cuff': 'Cuff',
    'dress_length': 'Dress Length',
    'thigh': 'Thigh',
    'knee': 'Knee',
    'leg_opening': 'Leg Opening',
    'inseam': 'Inseam',
    'outseam': 'Outseam',
    'skirt_length': 'Skirt Length',
    'garment_length': 'Garment Length',
  };

  @override
  void initState() {
    super.initState();
    SyncRefreshNotifier.revision.addListener(_onSyncDataChanged);
    _loadOrder();
  }

  void _onSyncDataChanged() {
    if (!mounted ||
        _isLoading ||
        _isSaving ||
        _isUpdatingStatus ||
        _hasUnsavedEdits()) {
      return;
    }

    _loadOrder(preserveUnsavedChanges: true);
  }

  @override
  void dispose() {
    SyncRefreshNotifier.revision.removeListener(_onSyncDataChanged);
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _loadOrder({bool preserveUnsavedChanges = false}) async {
    try {
      final order = await TailorGoDatabase.instance.getOrderById(
        widget.orderId,
      );

      if (!mounted) return;

      if (order == null) {
        final keepLocalEdits =
            preserveUnsavedChanges && _order != null && _hasUnsavedEdits();

        setState(() {
          if (!keepLocalEdits) {
            _order = null;
          }
          _isLoading = false;
        });
        return;
      }

      final keepLocalEdits =
          preserveUnsavedChanges && _order != null && _hasUnsavedEdits();

      final dueDateValue = order['due_date'] as String?;

      setState(() {
        _order = order;

        if (!keepLocalEdits) {
          _notesController.text = order['notes'] as String? ?? '';
          _dueDate = dueDateValue == null
              ? null
              : DateTime.tryParse(dueDateValue);
        }

        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
      });

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not load order: $error')));
    }
  }

  bool _hasUnsavedEdits() {
    final savedNotes = _order?['notes'] as String? ?? '';
    final savedDueDate = _parseDate(_order?['due_date']);

    return _notesController.text != savedNotes ||
        !_sameCalendarDate(_dueDate, savedDueDate);
  }

  bool _sameCalendarDate(DateTime? first, DateTime? second) {
    if (first == null || second == null) {
      return first == second;
    }

    return first.year == second.year &&
        first.month == second.month &&
        first.day == second.day;
  }

  DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    if (value is! String) return null;

    return DateTime.tryParse(value);
  }

  String _formatDate(dynamic value) {
    final date = _parseDate(value);

    if (date == null) return 'Not set';

    final localDate = date.toLocal();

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

    return '${localDate.day} ${months[localDate.month - 1]} '
        '${localDate.year}';
  }

  String _formatMeasurementValue(dynamic value) {
    if (value == null) return 'â€”';

    if (value is num) {
      return value.toString();
    }

    return value.toString();
  }

  String _measurementLabel(String key) {
    return _measurementLabels[key] ??
        key
            .split('_')
            .map(
              (word) => word.isEmpty
                  ? word
                  : '${word[0].toUpperCase()}${word.substring(1)}',
            )
            .join(' ');
  }

  Future<void> _selectDueDate() async {
    final now = DateTime.now();

    final selectedDate = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? now,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Select order due date',
    );

    if (selectedDate == null || !mounted) return;

    setState(() {
      _dueDate = selectedDate;
    });
  }

  Future<void> _saveOrderDetails() async {
    if (_isSaving) return;

    setState(() {
      _isSaving = true;
    });

    try {
      await TailorGoDatabase.instance.updateOrderDetails(
        orderId: widget.orderId,
        dueDate: _dueDate?.toIso8601String(),
        notes: _notesController.text,
      );

      if (!mounted) return;

      await _loadOrder();

      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Order details saved.')));
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save order details: $error')),
      );
    }
  }

  Future<void> _changeStatus(String? newStatus) async {
    if (newStatus == null ||
        newStatus == _order?['status'] ||
        _isUpdatingStatus) {
      return;
    }

    setState(() {
      _isUpdatingStatus = true;
    });

    try {
      await TailorGoDatabase.instance.updateOrderStatus(
        orderId: widget.orderId,
        status: newStatus,
      );

      if (!mounted) return;

      setState(() {
        _order = {...?_order, 'status': newStatus};
        _isUpdatingStatus = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Order status changed to ${_statusLabels[newStatus]}.'),
        ),
      );
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isUpdatingStatus = false;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not update order status: $error')),
      );
    }
  }

  Future<void> _deleteOrder() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text('Delete this order?'),
          content: const Text(
            'This order will be removed from your active orders. '
            'Its record will remain stored safely on this device.',
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(false);
              },
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.of(dialogContext).pop(true);
              },
              style: FilledButton.styleFrom(backgroundColor: Colors.red),
              child: const Text('Delete Order'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    try {
      await TailorGoDatabase.instance.softDeleteOrder(widget.orderId);

      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Order deleted.')));

      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not delete order: $error')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Order Details')),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_order == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.receipt_long_outlined,
                size: 56,
                color: Colors.grey,
              ),
              const SizedBox(height: 16),
              const Text(
                'Order not found',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 8),
              const Text(
                'This order may have been deleted.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              FilledButton(
                onPressed: () {
                  Navigator.of(context).pop(true);
                },
                child: const Text('Go Back'),
              ),
            ],
          ),
        ),
      );
    }

    final order = _order!;
    final snapshot = order['measurement_snapshot'] as Map<String, dynamic>?;

    final measurements = snapshot?['measurements'] as Map<String, dynamic>?;

    final status = order['status'] as String? ?? 'new';
    final customerName = order['customer_name'] as String? ?? 'Customer';
    final garmentType = order['garment_type'] as String? ?? 'Garment';
    final styleName = order['style_name'] as String? ?? '';
    final unit = snapshot?['unit'] as String? ?? 'cm';

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildOrderHeader(
          customerName: customerName,
          garmentType: garmentType,
          styleName: styleName,
        ),
        const SizedBox(height: 20),
        _buildSectionTitle('Order Status'),
        const SizedBox(height: 10),
        _buildStatusSelector(status),
        const SizedBox(height: 24),
        _buildSectionTitle('Order Information'),
        const SizedBox(height: 10),
        _buildInformationCard(
          orderDate: order['order_date'],
          dueDate: order['due_date'],
        ),
        const SizedBox(height: 24),
        _buildSectionTitle('Order Measurements'),
        const SizedBox(height: 10),
        if (measurements == null || measurements.isEmpty)
          _buildEmptyMeasurements()
        else
          _buildMeasurementsCard(measurements: measurements, unit: unit),
        const SizedBox(height: 24),
        _buildSectionTitle('Order Notes'),
        const SizedBox(height: 10),
        TextField(
          controller: _notesController,
          maxLines: 4,
          minLines: 3,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            hintText: 'Add notes about this order...',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            alignLabelWithHint: true,
          ),
        ),
        const SizedBox(height: 24),
        _buildDueDateEditor(),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: _isSaving ? null : _saveOrderDetails,
          icon: _isSaving
              ? const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.save_outlined),
          label: Text(_isSaving ? 'Saving...' : 'Save Order Details'),
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
        ),
        const SizedBox(height: 28),
        OutlinedButton.icon(
          onPressed: _deleteOrder,
          icon: const Icon(Icons.delete_outline),
          label: const Text('Delete Order'),
          style: OutlinedButton.styleFrom(
            foregroundColor: Colors.red,
            side: const BorderSide(color: Colors.red),
            minimumSize: const Size.fromHeight(48),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildOrderHeader({
    required String customerName,
    required String garmentType,
    required String styleName,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primaryContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.checkroom_outlined, size: 36),
          const SizedBox(height: 14),
          Text(
            garmentType,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
          ),
          if (styleName.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(styleName, style: const TextStyle(fontSize: 15)),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              const Icon(Icons.person_outline, size: 18),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  customerName,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(
      title,
      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
    );
  }

  Widget _buildStatusSelector(String currentStatus) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: _statusLabels.containsKey(currentStatus)
              ? currentStatus
              : 'new',
          isExpanded: true,
          icon: const Icon(Icons.keyboard_arrow_down),
          onChanged: _isUpdatingStatus ? null : _changeStatus,
          items: _statusLabels.entries.map((entry) {
            return DropdownMenuItem<String>(
              value: entry.key,
              child: Text(entry.value),
            );
          }).toList(),
        ),
      ),
    );
  }

  Widget _buildInformationCard({
    required dynamic orderDate,
    required dynamic dueDate,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          _buildInformationRow(
            icon: Icons.calendar_today_outlined,
            label: 'Order Date',
            value: _formatDate(orderDate),
          ),
          const Divider(height: 24),
          _buildInformationRow(
            icon: Icons.event_outlined,
            label: 'Due Date',
            value: _formatDate(dueDate),
          ),
        ],
      ),
    );
  }

  Widget _buildInformationRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontWeight: FontWeight.w500),
          ),
        ),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _buildMeasurementsCard({
    required Map<String, dynamic> measurements,
    required String unit,
  }) {
    final entries = measurements.entries.toList();

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Measurement',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Text(
                'Value ($unit)',
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const Divider(height: 24),
          ...entries.map((entry) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 9),
              child: Row(
                children: [
                  Expanded(child: Text(_measurementLabel(entry.key))),
                  Text(
                    _formatMeasurementValue(entry.value),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            );
          }),
          const SizedBox(height: 8),
          const Divider(),
          const SizedBox(height: 6),
          Row(
            children: [
              Icon(
                Icons.lock_outline,
                size: 16,
                color: Theme.of(context).colorScheme.primary,
              ),
              const SizedBox(width: 7),
              Expanded(
                child: Text(
                  'These measurements are saved with this order.',
                  style: TextStyle(
                    fontSize: 12,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyMeasurements() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Text('No measurement snapshot was found for this order.'),
    );
  }

  Widget _buildDueDateEditor() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Change Due Date',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _selectDueDate,
                  icon: const Icon(Icons.calendar_month_outlined),
                  label: Text(
                    _dueDate == null
                        ? 'Choose Date'
                        : _formatDate(_dueDate!.toIso8601String()),
                  ),
                ),
              ),
              if (_dueDate != null) ...[
                const SizedBox(width: 8),
                IconButton(
                  tooltip: 'Clear due date',
                  onPressed: () {
                    setState(() {
                      _dueDate = null;
                    });
                  },
                  icon: const Icon(Icons.close),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}
