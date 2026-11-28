import 'dart:io';

import 'package:flutter/material.dart';

import 'measurement_results_screen.dart';

class HeightCalibrationScreen extends StatefulWidget {
  final String customerId;
  final String customerName;
  final String gender;
  final String garmentName;
  final File capturedPhoto;

  const HeightCalibrationScreen({
    super.key,
    required this.customerId,
    required this.customerName,
    required this.gender,
    required this.garmentName,
    required this.capturedPhoto,
  });

  @override
  State<HeightCalibrationScreen> createState() =>
      _HeightCalibrationScreenState();
}

class _HeightCalibrationScreenState
    extends State<HeightCalibrationScreen> {
  final TextEditingController _heightController =
  TextEditingController();

  final FocusNode _heightFocusNode =
  FocusNode();

  String? _errorMessage;
  bool _isAnalyzing = false;

  @override
  void dispose() {
    _heightController.dispose();
    _heightFocusNode.dispose();
    super.dispose();
  }

  double? _readHeight() {
    final value = double.tryParse(
      _heightController.text.trim().replaceAll(',', '.'),
    );

    if (value == null || value < 100 || value > 250) {
      return null;
    }

    return value;
  }

  Future<void> _analyzePhoto() async {
    final height = _readHeight();

    if (height == null) {
      setState(() {
        _errorMessage =
        'Enter a height between 100 and 250 cm.';
      });
      return;
    }

    _heightFocusNode.unfocus();

    setState(() {
      _errorMessage = null;
      _isAnalyzing = true;
    });

    await Future<void>.delayed(
      const Duration(milliseconds: 250),
    );

    if (!mounted) return;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MeasurementResultsScreen(
          customerId: widget.customerId,
          customerName: widget.customerName,
          gender: widget.gender,
          garmentName: widget.garmentName,
          imagePath: widget.capturedPhoto.path,
          customerHeightCm: height,
        ),
      ),
    );

    if (mounted) {
      setState(() {
        _isAnalyzing = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFE),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        foregroundColor: const Color(0xFF142A63),
        title: const Text(
          'Calibrate Measurement',
          style: TextStyle(
            fontWeight: FontWeight.w800,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            20,
            18,
            20,
            28,
          ),
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF2FF),
                  borderRadius:
                  BorderRadius.circular(22),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 50,
                      height: 50,
                      decoration: BoxDecoration(
                        color:
                        const Color(0xFF2167E8),
                        borderRadius:
                        BorderRadius.circular(16),
                      ),
                      child: const Icon(
                        Icons.straighten_rounded,
                        color: Colors.white,
                        size: 27,
                      ),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Text(
                        'One quick detail helps TailorGo turn the photo into real-world estimates.',
                        style: TextStyle(
                          color: Color(0xFF142A63),
                          fontSize: 14,
                          height: 1.35,
                          fontWeight:
                          FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 26),
              const Text(
                'Customer height',
                style: TextStyle(
                  color: Color(0xFF10265A),
                  fontSize: 24,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Enter the customer’s actual height for better measurement scaling.',
                style: TextStyle(
                  color: Color(0xFF60769D),
                  fontSize: 14,
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 22),
              TextField(
                controller: _heightController,
                focusNode: _heightFocusNode,
                keyboardType:
                const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction:
                TextInputAction.done,
                onSubmitted: (_) =>
                    _analyzePhoto(),
                style: const TextStyle(
                  color: Color(0xFF10265A),
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
                decoration: InputDecoration(
                  hintText: '170',
                  suffixText: 'cm',
                  suffixStyle: const TextStyle(
                    color: Color(0xFF60769D),
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding:
                  const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 18,
                  ),
                  border: OutlineInputBorder(
                    borderRadius:
                    BorderRadius.circular(18),
                    borderSide: const BorderSide(
                      color: Color(0xFFDDE7F7),
                    ),
                  ),
                  enabledBorder:
                  OutlineInputBorder(
                    borderRadius:
                    BorderRadius.circular(18),
                    borderSide: const BorderSide(
                      color: Color(0xFFDDE7F7),
                    ),
                  ),
                  focusedBorder:
                  OutlineInputBorder(
                    borderRadius:
                    BorderRadius.circular(18),
                    borderSide: const BorderSide(
                      color: Color(0xFF2167E8),
                      width: 2,
                    ),
                  ),
                  errorText: _errorMessage,
                ),
              ),
              const SizedBox(height: 22),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius:
                  BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0xFFDDE7F7),
                  ),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.photo_camera_back_rounded,
                      color: Color(0xFF2167E8),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Photo ready for analysis • ${widget.garmentName}',
                        style: const TextStyle(
                          color: Color(0xFF10265A),
                          fontSize: 13,
                          fontWeight:
                          FontWeight.w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Text(
                'TailorGo will show estimates for review. They are not final tape measurements yet.',
                style:
                theme.textTheme.bodySmall?.copyWith(
                  color: const Color(0xFF60769D),
                  height: 1.4,
                ),
              ),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton.icon(
                  onPressed:
                  _isAnalyzing
                      ? null
                      : _analyzePhoto,
                  icon: _isAnalyzing
                      ? const SizedBox(
                    width: 20,
                    height: 20,
                    child:
                    CircularProgressIndicator(
                      strokeWidth: 2.4,
                      color: Colors.white,
                    ),
                  )
                      : const Icon(
                    Icons.auto_awesome_rounded,
                  ),
                  label: Text(
                    _isAnalyzing
                        ? 'Analyzing...'
                        : 'Analyze Photo',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight:
                      FontWeight.w800,
                    ),
                  ),
                  style:
                  ElevatedButton.styleFrom(
                    backgroundColor:
                    const Color(0xFF2167E8),
                    foregroundColor:
                    Colors.white,
                    disabledBackgroundColor:
                    const Color(0xFF8DB1F0),
                    shape:
                    RoundedRectangleBorder(
                      borderRadius:
                      BorderRadius.circular(18),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              Center(
                child: ClipRRect(
                  borderRadius:
                  BorderRadius.circular(16),
                  child: Image.file(
                    widget.capturedPhoto,
                    height: 130,
                    width: 100,
                    fit: BoxFit.cover,
                    errorBuilder:
                        (_, error, stackTrace) =>
                        Container(
                          height: 130,
                          width: 100,
                          color:
                          const Color(0xFFEAF2FF),
                          child: const Icon(
                            Icons.person_rounded,
                            color:
                            Color(0xFF2167E8),
                            size: 42,
                          ),
                        ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}