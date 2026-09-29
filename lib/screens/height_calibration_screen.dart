import 'dart:io';

import 'package:flutter/material.dart';

import 'measurement_results_screen.dart';

class HeightCalibrationScreen extends StatefulWidget {
  final String customerName;
  final String gender;
  final String garmentName;
  final File capturedPhoto;

  const HeightCalibrationScreen({
    super.key,
    required this.customerName,
    required this.gender,
    required this.garmentName,
    required this.capturedPhoto,
  });

  @override
  State<HeightCalibrationScreen> createState() =>
      _HeightCalibrationScreenState();
}

class _HeightCalibrationScreenState extends State<HeightCalibrationScreen> {
  final TextEditingController _heightController = TextEditingController();

  bool _isAnalyzing = false;
  String? _errorMessage;

  final List<int> _commonHeights = [
    150,
    155,
    160,
    165,
    170,
    175,
    180,
    185,
    190,
  ];

  @override
  void dispose() {
    _heightController.dispose();
    super.dispose();
  }

  void _selectHeight(int height) {
    setState(() {
      _heightController.text = height.toString();
      _errorMessage = null;
    });
  }

  Future<void> _analyzePhoto() async {
    final text = _heightController.text.trim();
    final height = double.tryParse(text);

    if (height == null) {
      setState(() {
        _errorMessage = 'Please enter the customer height.';
      });
      return;
    }

    if (height < 100 || height > 250) {
      setState(() {
        _errorMessage = 'Please enter a height between 100 and 250 cm.';
      });
      return;
    }

    FocusScope.of(context).unfocus();

    setState(() {
      _isAnalyzing = true;
      _errorMessage = null;
    });

    await Future<void>.delayed(const Duration(milliseconds: 700));

    if (!mounted) return;

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => MeasurementResultsScreen(
          customerName: widget.customerName,
          gender: widget.gender,
          garmentName: widget.garmentName,
          capturedPhoto: widget.capturedPhoto,
          heightCm: height,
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
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF111827),
        title: const Text(
          'Height Calibration',
          style: TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildProgress(),

              const SizedBox(height: 24),

              const Text(
                'One quick measurement',
                style: TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF111827),
                ),
              ),

              const SizedBox(height: 8),

              Text(
                'Tell TailorGo the customer’s real height. '
                    'This helps convert the camera pose into approximate measurements.',
                style: TextStyle(
                  fontSize: 15,
                  height: 1.5,
                  color: Colors.grey.shade600,
                ),
              ),

              const SizedBox(height: 22),

              _buildPhotoCard(),

              const SizedBox(height: 24),

              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: const Color(0xFFBFDBFE),
                  ),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: const Color(0xFF2563EB),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(
                        Icons.straighten_rounded,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        'Use the customer’s actual height, preferably '
                            'measured with a tape measure or height scale.',
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.45,
                          color: Colors.blueGrey.shade800,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              const Text(
                'Height',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF111827),
                ),
              ),

              const SizedBox(height: 10),

              TextField(
                controller: _heightController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                textInputAction: TextInputAction.done,
                onChanged: (_) {
                  if (_errorMessage != null) {
                    setState(() {
                      _errorMessage = null;
                    });
                  }
                },
                decoration: InputDecoration(
                  hintText: 'Enter height',
                  suffixText: 'cm',
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 18,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(
                      color: Color(0xFFE2E8F0),
                    ),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(
                      color: Color(0xFFE2E8F0),
                    ),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(16),
                    borderSide: const BorderSide(
                      color: Color(0xFF2563EB),
                      width: 2,
                    ),
                  ),
                ),
              ),

              if (_errorMessage != null) ...[
                const SizedBox(height: 8),
                Text(
                  _errorMessage!,
                  style: const TextStyle(
                    color: Colors.red,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],

              const SizedBox(height: 18),

              const Text(
                'Common heights',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF64748B),
                ),
              ),

              const SizedBox(height: 10),

              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _commonHeights.map((height) {
                  final selected =
                      _heightController.text == height.toString();

                  return GestureDetector(
                    onTap: () => _selectHeight(height),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 150),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 15,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: selected
                            ? const Color(0xFF2563EB)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: selected
                              ? const Color(0xFF2563EB)
                              : const Color(0xFFE2E8F0),
                        ),
                      ),
                      child: Text(
                        '$height cm',
                        style: TextStyle(
                          color: selected
                              ? Colors.white
                              : const Color(0xFF334155),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  );
                }).toList(),
              ),

              const SizedBox(height: 32),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _isAnalyzing ? null : _analyzePhoto,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF2563EB),
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: const Color(0xFF93C5FD),
                    disabledForegroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size.fromHeight(58),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(17),
                    ),
                  ),
                  child: _isAnalyzing
                      ? const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor:
                          AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      ),
                      SizedBox(width: 12),
                      Text(
                        'Analyzing photo...',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  )
                      : const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.auto_awesome_rounded),
                      SizedBox(width: 10),
                      Text(
                        'Analyze Photo',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const SizedBox(height: 14),

              Center(
                child: Text(
                  'TailorGo measures. The tailor decides.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF94A3B8),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildProgress() {
    return Column(
      children: [
        Row(
          children: [
            _stepIndicator(
              number: '1',
              label: 'Customer',
              completed: true,
            ),
            _progressLine(completed: true),
            _stepIndicator(
              number: '2',
              label: 'Garment',
              completed: true,
            ),
            _progressLine(completed: true),
            _stepIndicator(
              number: '3',
              label: 'Camera',
              completed: true,
            ),
            _progressLine(completed: false),
            _stepIndicator(
              number: '4',
              label: 'Measure',
              completed: false,
              active: true,
            ),
          ],
        ),
      ],
    );
  }

  Widget _stepIndicator({
    required String number,
    required String label,
    required bool completed,
    bool active = false,
  }) {
    final Color circleColor;

    if (completed) {
      circleColor = const Color(0xFF16A34A);
    } else if (active) {
      circleColor = const Color(0xFF2563EB);
    } else {
      circleColor = const Color(0xFFCBD5E1);
    }

    return Column(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: circleColor,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: completed
                ? const Icon(
              Icons.check_rounded,
              size: 18,
              color: Colors.white,
            )
                : Text(
              number,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 13,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ),
        const SizedBox(height: 5),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: active ? FontWeight.w800 : FontWeight.w600,
            color: active
                ? const Color(0xFF2563EB)
                : const Color(0xFF64748B),
          ),
        ),
      ],
    );
  }

  Widget _progressLine({required bool completed}) {
    return Expanded(
      child: Container(
        height: 2,
        margin: const EdgeInsets.only(
          left: 5,
          right: 5,
          bottom: 20,
        ),
        color: completed
            ? const Color(0xFF16A34A)
            : const Color(0xFFCBD5E1),
      ),
    );
  }

  Widget _buildPhotoCard() {
    return Container(
      width: double.infinity,
      height: 250,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Image.file(
            widget.capturedPhoto,
            fit: BoxFit.cover,
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 11,
              ),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.68),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.check_circle_rounded,
                    color: Color(0xFF4ADE80),
                    size: 20,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '${widget.customerName} • ${widget.garmentName}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}