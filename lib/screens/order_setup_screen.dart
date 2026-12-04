
import 'package:flutter/material.dart';

import '../data/local/tailorgo_database.dart';
import 'order_measurement_entry_screen.dart';

class OrderSetupScreen extends StatefulWidget {
  final String customerId;
  final String customerName;
  final String gender;
  final String garmentName;

  const OrderSetupScreen({
    super.key,
    required this.customerId,
    required this.customerName,
    required this.gender,
    required this.garmentName,
  });

  @override
  State<OrderSetupScreen> createState() => _OrderSetupScreenState();
}

class _OrderSetupScreenState extends State<OrderSetupScreen> {
  static const Color _navy = Color(0xFF142A63);
  static const Color _blue = Color(0xFF2167E8);
  static const Color _muted = Color(0xFF60769D);
  static const Color _border = Color(0xFFDDE7F7);
  static const Color _page = Color(0xFFF8FAFE);

  DateTime _orderDate = DateTime.now();
  DateTime? _dueDate;

  final TextEditingController _notesController = TextEditingController();

  List<Map<String, dynamic>> _matchingMeasurementSets = [];

  String? _selectedMeasurementSetId;

  bool _useNewMeasurements = false;
  bool _isLoading = true;
  bool _isSaving = false;

  String? _loadError;

  late String _garmentType;
  late String _styleName;

  @override
  void initState() {
    super.initState();
    _setGarmentDetails();
    _loadSavedMeasurements();
  }

  void _setGarmentDetails() {
    final name = widget.garmentName.trim();

    if (name.startsWith("Men's Shirt")) {
      _garmentType = "Men's Shirt";

      if (name.contains('Long Sleeve')) {
        _styleName = 'Long Sleeve';
      } else if (name.contains('Short Sleeve')) {
        _styleName = 'Short Sleeve';
      } else {
        _styleName = 'Standard';
      }
    } else {
      _garmentType = name;
      _styleName = 'Standard';
    }
  }

  Future<void> _loadSavedMeasurements() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final results = await TailorGoDatabase.instance
          .getMeasurementSetsForCustomer(widget.customerId);

      final matching = results
          .map((item) => Map<String, dynamic>.from(item))
          .where((item) {
        final garment = item['garment_type']?.toString().toLowerCase();
        final style = item['style_name']?.toString().toLowerCase();

        return garment == _garmentType.toLowerCase() &&
            style == _styleName.toLowerCase();
      }).toList();

      if (!mounted) return;

      setState(() {
        _matchingMeasurementSets = matching;
        _useNewMeasurements = matching.isEmpty;

        if (matching.isNotEmpty) {
          _selectedMeasurementSetId =
              matching.first['id']?.toString();
        }

        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isLoading = false;
        _loadError = 'Unable to load saved measurements.';
      });
    }
  }

  String _dateLabel(DateTime date) {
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

    return '${date.day} ${months[date.month - 1]} ${date.year}';
  }

  String _dateForDatabase(DateTime date) {
    return DateTime(date.year, date.month, date.day).toIso8601String();
  }

  Future<void> _chooseOrderDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _orderDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
      helpText: 'Choose order date',
    );

    if (selected == null || !mounted) return;

    setState(() {
      _orderDate = selected;

      if (_dueDate != null && _dueDate!.isBefore(_orderDate)) {
        _dueDate = null;
      }
    });
  }

  Future<void> _chooseDueDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _dueDate ?? _orderDate,
      firstDate: DateTime(
        _orderDate.year,
        _orderDate.month,
        _orderDate.day,
      ),
      lastDate: DateTime(2100),
      helpText: 'Choose expected delivery date',
    );

    if (selected == null || !mounted) return;

    setState(() {
      _dueDate = selected;
    });
  }

  Future<void> _continue() async {
    if (_isSaving) return;

    if (!_useNewMeasurements &&
        _selectedMeasurementSetId == null) {
      _showMessage('Please select saved measurements or choose to enter new ones.');
      return;
    }

    FocusScope.of(context).unfocus();

    final notes = _notesController.text.trim().isEmpty
        ? null
        : _notesController.text.trim();

    if (_useNewMeasurements) {
      final result = await Navigator.push<bool>(
        context,
        MaterialPageRoute(
          builder: (_) => OrderMeasurementEntryScreen(
            customerId: widget.customerId,
            customerName: widget.customerName,
            gender: widget.gender,
            garmentName: widget.garmentName,
            orderDate: _dateForDatabase(_orderDate),
            dueDate: _dueDate == null
                ? null
                : _dateForDatabase(_dueDate!),
            orderNotes: notes,
          ),
        ),
      );

      if (result == true && mounted) {
        Navigator.of(context).pop(true);
      }

      return;
    }

    await _createOrderUsingSavedMeasurements(notes);
  }

  Future<void> _createOrderUsingSavedMeasurements(String? notes) async {
    setState(() {
      _isSaving = true;
    });

    try {
      await TailorGoDatabase.instance.createOrder(
        customerId: widget.customerId,
        garmentType: _garmentType,
        styleName: _styleName,
        measurementSetId: _selectedMeasurementSetId!,
        notes: notes,
        orderDate: _dateForDatabase(_orderDate),
        dueDate: _dueDate == null
            ? null
            : _dateForDatabase(_dueDate!),
      );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Order created successfully.'),
          behavior: SnackBarBehavior.floating,
        ),
      );

      Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;

      setState(() {
        _isSaving = false;
      });

      _showMessage('Could not create this order. Please try again.');
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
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
          'Order Details',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: _blue),
            )
          : _loadError != null
              ? _buildError()
              : _buildContent(),
    );
  }

  Widget _buildContent() {
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 25),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildCustomerCard(),
                  const SizedBox(height: 22),
                  const Text(
                    'Order information',
                    style: TextStyle(
                      color: _navy,
                      fontSize: 21,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 15),
                  _buildGarmentCard(),
                  const SizedBox(height: 18),
                  _buildDateSelector(
                    title: 'Order date',
                    value: _dateLabel(_orderDate),
                    icon: Icons.calendar_today_rounded,
                    onTap: _chooseOrderDate,
                  ),
                  const SizedBox(height: 12),
                  _buildDateSelector(
                    title: 'Expected delivery date',
                    value: _dueDate == null
                        ? 'Not set'
                        : _dateLabel(_dueDate!),
                    icon: Icons.event_available_rounded,
                    onTap: _chooseDueDate,
                    trailing: _dueDate == null
                        ? null
                        : IconButton(
                            onPressed: () {
                              setState(() {
                                _dueDate = null;
                              });
                            },
                            icon: const Icon(
                              Icons.close_rounded,
                              color: _muted,
                              size: 19,
                            ),
                          ),
                  ),
                  const SizedBox(height: 23),
                  _buildMeasurementChoices(),
                  const SizedBox(height: 22),
                  const Text(
                    'Order notes (optional)',
                    style: TextStyle(
                      color: _navy,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _notesController,
                    enabled: !_isSaving,
                    maxLines: 3,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: 'Add style, fabric or fitting instructions...',
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                        borderSide: const BorderSide(color: _border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(15),
                        borderSide: const BorderSide(color: _border),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          _buildContinueButton(),
        ],
      ),
    );
  }

  Widget _buildCustomerCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          const CircleAvatar(
            backgroundColor: Color(0xFFEAF2FF),
            child: Icon(Icons.person_rounded, color: _blue),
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
    );
  }

  Widget _buildGarmentCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF2FF),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.checkroom_rounded,
            color: _blue,
            size: 27,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Garment',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  widget.garmentName,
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
    );
  }

  Widget _buildDateSelector({
    required String title,
    required String value,
    required IconData icon,
    required VoidCallback onTap,
    Widget? trailing,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 15,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: _border),
          ),
          child: Row(
            children: [
              Icon(icon, color: _blue, size: 21),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      value,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing != null)
                trailing
              else
                const Icon(
                  Icons.chevron_right_rounded,
                  color: _muted,
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMeasurementChoices() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Measurements for this order',
          style: TextStyle(
            color: _navy,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        const Text(
          'Choose how you want to provide the measurements.',
          style: TextStyle(
            color: _muted,
            fontSize: 12.5,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 13),
        if (_matchingMeasurementSets.isNotEmpty) ...[
          ..._matchingMeasurementSets.map(_buildSavedMeasurementOption),
          const SizedBox(height: 10),
        ],
        _buildNewMeasurementOption(),
      ],
    );
  }

  Widget _buildSavedMeasurementOption(
    Map<String, dynamic> measurementSet,
  ) {
    final id = measurementSet['id']?.toString();
    final selected = !_useNewMeasurements &&
        id != null &&
        id == _selectedMeasurementSetId;

    final createdAt = measurementSet['created_at'];
    final date = DateTime.tryParse(createdAt?.toString() ?? '');
    final dateText = date == null
        ? 'Saved measurements'
        : 'Saved ${_dateLabel(date.toLocal())}';

    return _choiceCard(
      selected: selected,
      onTap: _isSaving
          ? null
          : () {
              setState(() {
                _useNewMeasurements = false;
                _selectedMeasurementSetId = id;
              });
            },
      icon: Icons.bookmark_added_rounded,
      title: 'Use saved measurements',
      subtitle: dateText,
    );
  }

  Widget _buildNewMeasurementOption() {
    return _choiceCard(
      selected: _useNewMeasurements,
      onTap: _isSaving
          ? null
          : () {
              setState(() {
                _useNewMeasurements = true;
                _selectedMeasurementSetId = null;
              });
            },
      icon: Icons.straighten_rounded,
      title: 'Enter new measurements',
      subtitle: 'Record measurements just for this order',
    );
  }

  Widget _choiceCard({
    required bool selected,
    required VoidCallback? onTap,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(15),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(15),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
              color: selected ? _blue : _border,
              width: selected ? 2 : 1,
            ),
            color: selected
                ? const Color(0xFFEAF2FF)
                : Colors.white,
          ),
          child: Row(
            children: [
              Icon(icon, color: _blue, size: 23),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        color: _navy,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        color: _muted,
                        fontSize: 11.5,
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
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildContinueButton() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
      color: Colors.white,
      child: SizedBox(
        width: double.infinity,
        height: 54,
        child: ElevatedButton(
          onPressed: _isSaving ? null : _continue,
          style: ElevatedButton.styleFrom(
            backgroundColor: _blue,
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xFF8DB1F0),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(15),
            ),
          ),
          child: _isSaving
              ? const SizedBox(
                  width: 21,
                  height: 21,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : const Text(
                  'Continue',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline_rounded,
              color: _muted,
              size: 45,
            ),
            const SizedBox(height: 12),
            Text(
              _loadError ?? 'Something went wrong.',
              textAlign: TextAlign.center,
              style: const TextStyle(color: _muted),
            ),
            const SizedBox(height: 15),
            ElevatedButton.icon(
              onPressed: _loadSavedMeasurements,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try Again'),
            ),
          ],
        ),
      ),
    );
  }
}
