
import 'package:flutter/material.dart';

import '../data/local/tailorgo_database.dart';

class OrderMeasurementEntryScreen extends StatefulWidget {
  final String customerId;
  final String customerName;
  final String gender;
  final String garmentName;
  final String orderDate;
  final String? dueDate;
  final String? orderNotes;

  const OrderMeasurementEntryScreen({
    super.key,
    required this.customerId,
    required this.customerName,
    required this.gender,
    required this.garmentName,
    required this.orderDate,
    this.dueDate,
    this.orderNotes,
  });

  @override
  State<OrderMeasurementEntryScreen> createState() =>
      _OrderMeasurementEntryScreenState();
}

class _OrderMeasurementEntryScreenState
    extends State<OrderMeasurementEntryScreen> {
  final _formKey = GlobalKey<FormState>();
  final Map<String, TextEditingController> _controllers = {};

  String _unit = 'cm';
  bool _isSaving = false;

  late String _garmentType;
  late String _styleName;
  late List<_OrderField> _fields;

  bool get _hasMeasurementValues {
    return _controllers.values.any(
      (controller) => controller.text.trim().isNotEmpty,
    );
  }

  @override
  void initState() {
    super.initState();
    _setGarmentDetails();
    _initializeFields();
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

  void _initializeFields() {
    _fields = _buildFields();

    for (final field in _fields) {
      _controllers[field.key] = TextEditingController();
    }
  }

  List<_OrderField> _buildFields() {
    if (_garmentType == "Men's Shirt") {
      return [
        const _OrderField(
          key: 'neck',
          label: 'Neck',
          description: 'Around the neck',
          icon: Icons.circle_outlined,
        ),
        const _OrderField(
          key: 'chest',
          label: 'Chest',
          description: 'Around the fullest part of the chest',
          icon: Icons.accessibility_new_rounded,
        ),
        const _OrderField(
          key: 'waist',
          label: 'Waist',
          description: 'Around the waist',
          icon: Icons.straighten_rounded,
        ),
        const _OrderField(
          key: 'shoulder_width',
          label: 'Shoulder width',
          description: 'From one shoulder point to the other',
          icon: Icons.accessibility_rounded,
        ),
        const _OrderField(
          key: 'shirt_length',
          label: 'Shirt length',
          description: 'From the shoulder area to the bottom edge',
          icon: Icons.height_rounded,
        ),
        _OrderField(
          key: 'sleeve_length',
          label: _styleName == 'Short Sleeve'
              ? 'Short sleeve length'
              : 'Long sleeve length',
          description: _styleName == 'Short Sleeve'
              ? 'From the shoulder to the chosen sleeve ending point'
              : 'From the shoulder to the wrist',
          icon: Icons.straighten_rounded,
        ),
        const _OrderField(
          key: 'cuff',
          label: 'Cuff',
          description: 'Around the wrist or desired cuff opening',
          icon: Icons.watch_rounded,
        ),
      ];
    }

    if (_garmentType == "Women's Dress") {
      return const [
        _OrderField(
          key: 'bust',
          label: 'Bust',
          description: 'Around the fullest part of the bust',
          icon: Icons.accessibility_new_rounded,
        ),
        _OrderField(
          key: 'waist',
          label: 'Waist',
          description: 'Around the waist',
          icon: Icons.straighten_rounded,
        ),
        _OrderField(
          key: 'hip',
          label: 'Hip',
          description: 'Around the fullest part of the hips',
          icon: Icons.accessibility_rounded,
        ),
        _OrderField(
          key: 'shoulder_width',
          label: 'Shoulder width',
          description: 'From one shoulder point to the other',
          icon: Icons.accessibility_rounded,
        ),
        _OrderField(
          key: 'dress_length',
          label: 'Dress length',
          description: 'From the shoulder to the desired dress hem',
          icon: Icons.height_rounded,
        ),
      ];
    }

    if (_garmentType == 'Trousers') {
      return const [
        _OrderField(
          key: 'waist',
          label: 'Waist',
          description: 'Around the waist',
          icon: Icons.straighten_rounded,
        ),
        _OrderField(
          key: 'hip',
          label: 'Hip',
          description: 'Around the fullest part of the hips',
          icon: Icons.accessibility_rounded,
        ),
        _OrderField(
          key: 'thigh',
          label: 'Thigh',
          description: 'Around the upper thigh',
          icon: Icons.straighten_rounded,
        ),
        _OrderField(
          key: 'knee',
          label: 'Knee',
          description: 'Around the knee',
          icon: Icons.straighten_rounded,
        ),
        _OrderField(
          key: 'leg_opening',
          label: 'Leg opening',
          description: 'Around the bottom of the trouser leg',
          icon: Icons.straighten_rounded,
        ),
        _OrderField(
          key: 'inseam',
          label: 'Inside leg',
          description: 'From the crotch to the bottom of the leg',
          icon: Icons.height_rounded,
        ),
        _OrderField(
          key: 'outseam',
          label: 'Outside leg',
          description: 'From the waist to the bottom of the leg',
          icon: Icons.height_rounded,
        ),
      ];
    }

    if (_garmentType == 'Skirt') {
      return const [
        _OrderField(
          key: 'waist',
          label: 'Waist',
          description: 'Around the waist',
          icon: Icons.straighten_rounded,
        ),
        _OrderField(
          key: 'hip',
          label: 'Hip',
          description: 'Around the fullest part of the hips',
          icon: Icons.accessibility_rounded,
        ),
        _OrderField(
          key: 'skirt_length',
          label: 'Skirt length',
          description: 'From the waist to the desired bottom edge',
          icon: Icons.height_rounded,
        ),
      ];
    }

    return const [
      _OrderField(
        key: 'chest',
        label: 'Chest',
        description: 'Around the fullest part of the chest',
        icon: Icons.accessibility_new_rounded,
      ),
      _OrderField(
        key: 'waist',
        label: 'Waist',
        description: 'Around the waist',
        icon: Icons.straighten_rounded,
      ),
      _OrderField(
        key: 'hip',
        label: 'Hip',
        description: 'Around the fullest part of the hips',
        icon: Icons.accessibility_rounded,
      ),
      _OrderField(
        key: 'garment_length',
        label: 'Garment length',
        description: 'Enter the required garment length',
        icon: Icons.height_rounded,
      ),
    ];
  }

  void _changeUnit(String? value) {
    if (value == null || value == _unit) return;

    if (_hasMeasurementValues) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Clear the measurement fields before changing the unit.',
          ),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() {
      _unit = value;
    });
  }

  Future<void> _saveMeasurements() async {
    if (_isSaving) return;

    FocusScope.of(context).unfocus();

    if (!_formKey.currentState!.validate()) {
      return;
    }

    final measurements = <String, dynamic>{};

    for (final field in _fields) {
      final value = double.tryParse(
        _controllers[field.key]!.text.trim().replaceAll(',', '.'),
      );

      if (value == null) return;

      measurements[field.key] = value;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      await TailorGoDatabase.instance.createOrder(
        customerId: widget.customerId,
        garmentType: _garmentType,
        styleName: _styleName,
        measurements: measurements,
        unit: _unit,
        notes: widget.orderNotes,
        orderDate: widget.orderDate,
        dueDate: widget.dueDate,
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

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not create this order: $error'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  void dispose() {
    for (final controller in _controllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFE),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF142A63),
        elevation: 0,
        title: const Text(
          'Order Measurements',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        centerTitle: true,
      ),
      body: _buildForm(),
    );
  }

  Widget _buildForm() {
    return SafeArea(
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildCustomerCard(),
                    const SizedBox(height: 22),
                    const Text(
                      'Enter the measurements',
                      style: TextStyle(
                        color: Color(0xFF10265A),
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 7),
                    const Text(
                      'Use your measuring tape and enter each value below. These measurements will belong to this order only.',
                      style: TextStyle(
                        color: Color(0xFF60769D),
                        fontSize: 14,
                        height: 1.45,
                      ),
                    ),
                    const SizedBox(height: 18),
                    _buildUnitSelector(),
                    const SizedBox(height: 20),
                    ..._fields.map(_buildMeasurementField),
                    const SizedBox(height: 8),
                    _buildOrderNotes(),
                    const SizedBox(height: 16),
                    _buildInformationCard(),
                  ],
                ),
              ),
            ),
            _buildSaveButton(),
          ],
        ),
      ),
    );
  }

  Widget _buildCustomerCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFDDE7F7)),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF2FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.person_rounded,
              color: Color(0xFF2167E8),
              size: 26,
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.customerName,
                  style: const TextStyle(
                    color: Color(0xFF10265A),
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '$_garmentType • $_styleName',
                  style: const TextStyle(
                    color: Color(0xFF60769D),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUnitSelector() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: const Color(0xFFDDE7F7)),
      ),
      child: Row(
        children: [
          const Expanded(
            child: Text(
              'Measurement unit',
              style: TextStyle(
                color: Color(0xFF10265A),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: _unit,
              items: const [
                DropdownMenuItem(
                  value: 'cm',
                  child: Text('Centimetres'),
                ),
                DropdownMenuItem(
                  value: 'in',
                  child: Text('Inches'),
                ),
              ],
              onChanged: _isSaving || _hasMeasurementValues
                  ? null
                  : _changeUnit,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMeasurementField(_OrderField field) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(17),
          border: Border.all(color: const Color(0xFFDDE7F7)),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF2FF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                field.icon,
                color: const Color(0xFF2167E8),
                size: 21,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    field.label,
                    style: const TextStyle(
                      color: Color(0xFF10265A),
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    field.description,
                    style: const TextStyle(
                      color: Color(0xFF60769D),
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextFormField(
                    controller: _controllers[field.key],
                    enabled: !_isSaving,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Enter ${field.label.toLowerCase()}',
                      suffixText: _unit,
                      filled: true,
                      fillColor: const Color(0xFFF8FAFE),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 13,
                        vertical: 13,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: Color(0xFFDDE7F7),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(
                          color: Color(0xFFDDE7F7),
                        ),
                      ),
                    ),
                    validator: (text) {
                      final value = double.tryParse(
                        (text ?? '').trim().replaceAll(',', '.'),
                      );

                      if (value == null || value <= 0 || value > 300) {
                        return 'Enter a valid measurement';
                      }

                      return null;
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOrderNotes() {
    final notes = widget.orderNotes?.trim();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Order notes',
          style: TextStyle(
            color: Color(0xFF10265A),
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(color: const Color(0xFFDDE7F7)),
          ),
          child: Text(
            notes == null || notes.isEmpty
                ? 'No additional notes.'
                : notes,
            style: const TextStyle(
              color: Color(0xFF60769D),
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildInformationCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF2FF),
        borderRadius: BorderRadius.circular(15),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: Color(0xFF2167E8),
          ),
          SizedBox(width: 10),
          Expanded(
            child: Text(
              'These measurements are saved with this order only. They will not be added to the customer’s Saved Measurements.',
              style: TextStyle(
                color: Color(0xFF31558F),
                fontSize: 13,
                height: 1.45,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSaveButton() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 18),
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Color(0x12000000),
            blurRadius: 12,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SizedBox(
        width: double.infinity,
        height: 54,
        child: ElevatedButton.icon(
          onPressed: _isSaving ? null : _saveMeasurements,
          icon: _isSaving
              ? const SizedBox(
                  width: 19,
                  height: 19,
                  child: CircularProgressIndicator(
                    strokeWidth: 2.2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.check_circle_outline_rounded),
          label: Text(
            _isSaving ? 'Creating Order...' : 'Create Order',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF2167E8),
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xFF8DB1F0),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      ),
    );
  }
}

class _OrderField {
  final String key;
  final String label;
  final String description;
  final IconData icon;

  const _OrderField({
    required this.key,
    required this.label,
    required this.description,
    required this.icon,
  });
}
