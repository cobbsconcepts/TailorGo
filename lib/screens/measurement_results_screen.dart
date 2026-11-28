
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

class MeasurementResultsScreen extends StatefulWidget {
  final String customerId;
  final String customerName;
  final String gender;
  final String garmentName;
  final String imagePath;
  final double customerHeightCm;

  const MeasurementResultsScreen({
    super.key,
    required this.customerId,
    required this.customerName,
    required this.gender,
    required this.garmentName,
    required this.imagePath,
    required this.customerHeightCm,
  });

  @override
  State<MeasurementResultsScreen> createState() =>
      _MeasurementResultsScreenState();
}

class _MeasurementResultsScreenState
    extends State<MeasurementResultsScreen> {
  late final PoseDetector _poseDetector;

  bool _isAnalyzing = true;
  bool _measurementsConfirmed = false;

  String? _error;

  final List<_MeasurementValue> _measurements = [];

  bool get _isMenShirt =>
      widget.garmentName.startsWith("Men's Shirt");

  bool get _isLongSleeve =>
      widget.garmentName.contains('Long Sleeve');

  bool get _isShortSleeve =>
      widget.garmentName.contains('Short Sleeve');

  String get _displayGarmentName => widget.garmentName;

  @override
  void initState() {
    super.initState();

    _poseDetector = PoseDetector(
      options: PoseDetectorOptions(
        model: PoseDetectionModel.base,
        mode: PoseDetectionMode.single,
      ),
    );

    _analyze();
  }

  Future<void> _analyze() async {
    try {
      final inputImage = InputImage.fromFilePath(widget.imagePath);
      final poses = await _poseDetector.processImage(inputImage);

      if (poses.isEmpty) {
        throw Exception('No body pose was detected.');
      }

      final pose = poses.first;

      final nose = pose.landmarks[PoseLandmarkType.nose];
      final leftShoulder =
      pose.landmarks[PoseLandmarkType.leftShoulder];
      final rightShoulder =
      pose.landmarks[PoseLandmarkType.rightShoulder];
      final leftElbow = pose.landmarks[PoseLandmarkType.leftElbow];
      final rightElbow = pose.landmarks[PoseLandmarkType.rightElbow];
      final leftWrist = pose.landmarks[PoseLandmarkType.leftWrist];
      final rightWrist = pose.landmarks[PoseLandmarkType.rightWrist];
      final leftHip = pose.landmarks[PoseLandmarkType.leftHip];
      final rightHip = pose.landmarks[PoseLandmarkType.rightHip];
      final leftKnee = pose.landmarks[PoseLandmarkType.leftKnee];
      final rightKnee = pose.landmarks[PoseLandmarkType.rightKnee];
      final leftAnkle = pose.landmarks[PoseLandmarkType.leftAnkle];
      final rightAnkle = pose.landmarks[PoseLandmarkType.rightAnkle];

      if (nose == null ||
          leftShoulder == null ||
          rightShoulder == null ||
          leftHip == null ||
          rightHip == null ||
          leftAnkle == null ||
          rightAnkle == null) {
        throw Exception('Not enough body landmarks were detected.');
      }

      final bodyPixelHeight = (nose.y -
          ((leftAnkle.y + rightAnkle.y) / 2))
          .abs();

      if (bodyPixelHeight < 1) {
        throw Exception('The captured body could not be scaled.');
      }

      double cm(double pixels) {
        return (pixels / bodyPixelHeight) * widget.customerHeightCm;
      }

      final shoulderWidth =
      (leftShoulder.x - rightShoulder.x).abs();

      final torsoLength =
      (((leftShoulder.y + rightShoulder.y) / 2) -
          ((leftHip.y + rightHip.y) / 2))
          .abs();

      final measurements = <_MeasurementValue>[
        _MeasurementValue(
          name: _isMenShirt
              ? 'Shoulder width reference'
              : 'Shoulder width',
          value: cm(shoulderWidth),
          icon: Icons.accessibility_new_rounded,
          note: _isMenShirt
              ? 'Camera estimate across the shoulder area. Check the actual shirt shoulder measurement.'
              : null,
        ),
        _MeasurementValue(
          name: _isMenShirt
              ? 'Upper-body length reference'
              : 'Torso length',
          value: cm(torsoLength),
          icon: Icons.straighten_rounded,
          note: _isMenShirt
              ? 'Shoulder-to-hip body reference. This is not the finished shirt length.'
              : null,
        ),
      ];

      if (_isMenShirt) {
        // MEN'S SHIRT: LONG SLEEVE
        // These are arm-path estimates, not guaranteed finished shirt
        // sleeve measurements. The tailor must verify the final length.
        if (_isLongSleeve) {
          if (leftElbow != null && leftWrist != null) {
            final leftArmPath =
                _distance(leftShoulder, leftElbow) +
                    _distance(leftElbow, leftWrist);

            measurements.add(
              _MeasurementValue(
                name: 'Left arm-length reference',
                value: cm(leftArmPath),
                icon: Icons.straighten_rounded,
                note:
                'Camera estimate from shoulder through elbow to wrist. Verify the finished shirt sleeve length.',
              ),
            );
          }

          if (rightElbow != null && rightWrist != null) {
            final rightArmPath =
                _distance(rightShoulder, rightElbow) +
                    _distance(rightElbow, rightWrist);

            measurements.add(
              _MeasurementValue(
                name: 'Right arm-length reference',
                value: cm(rightArmPath),
                icon: Icons.straighten_rounded,
                note:
                'Camera estimate from shoulder through elbow to wrist. Verify the finished shirt sleeve length.',
              ),
            );
          }
        }

        // MEN'S SHIRT: SHORT SLEEVE
        // The elbow is only an upper-arm reference. It does not identify
        // the actual point where a short shirt sleeve should end.
        else if (_isShortSleeve) {
          if (leftElbow != null) {
            final leftUpperArm =
            _distance(leftShoulder, leftElbow);

            measurements.add(
              _MeasurementValue(
                name: 'Left upper-arm reference',
                value: cm(leftUpperArm),
                icon: Icons.straighten_rounded,
                note:
                'Reference only. The camera does not detect the exact short-sleeve ending point.',
              ),
            );
          }

          if (rightElbow != null) {
            final rightUpperArm =
            _distance(rightShoulder, rightElbow);

            measurements.add(
              _MeasurementValue(
                name: 'Right upper-arm reference',
                value: cm(rightUpperArm),
                icon: Icons.straighten_rounded,
                note:
                'Reference only. The camera does not detect the exact short-sleeve ending point.',
              ),
            );
          }
        }
      } else {
        // EXISTING NON-SHIRT BEHAVIOUR
        // These garments will receive their own dedicated workflows later.
        if (leftElbow != null && leftWrist != null) {
          final leftArm =
              _distance(leftShoulder, leftElbow) +
                  _distance(leftElbow, leftWrist);

          measurements.add(
            _MeasurementValue(
              name: 'Left arm length',
              value: cm(leftArm),
              icon: Icons.front_hand_rounded,
            ),
          );
        }

        if (rightElbow != null && rightWrist != null) {
          final rightArm =
              _distance(rightShoulder, rightElbow) +
                  _distance(rightElbow, rightWrist);

          measurements.add(
            _MeasurementValue(
              name: 'Right arm length',
              value: cm(rightArm),
              icon: Icons.front_hand_rounded,
            ),
          );
        }

        // Lower-leg measurements are retained for the existing
        // non-shirt prototype only.
        if (leftKnee != null && leftAnkle != null) {
          measurements.add(
            _MeasurementValue(
              name: 'Left lower leg',
              value: cm(_distance(leftKnee, leftAnkle)),
              icon: Icons.directions_walk_rounded,
            ),
          );
        }

        if (rightKnee != null && rightAnkle != null) {
          measurements.add(
            _MeasurementValue(
              name: 'Right lower leg',
              value: cm(_distance(rightKnee, rightAnkle)),
              icon: Icons.directions_walk_rounded,
            ),
          );
        }
      }

      if (!mounted) return;

      setState(() {
        _measurements
          ..clear()
          ..addAll(measurements);

        _isAnalyzing = false;
        _error = null;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _isAnalyzing = false;
        _error =
        'We could not calculate a reliable estimate from this photo.';
      });
    }
  }

  double _distance(PoseLandmark a, PoseLandmark b) {
    final dx = a.x - b.x;
    final dy = a.y - b.y;

    return math.sqrt(dx * dx + dy * dy);
  }

  Future<void> _editMeasurement(
      _MeasurementValue measurement,
      ) async {
    final controller = TextEditingController(
      text: measurement.value.toStringAsFixed(1),
    );

    String? errorMessage;

    final result = await showDialog<double>(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(
                'Edit ${measurement.name}',
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF10265A),
                ),
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Enter the corrected measurement in centimetres.',
                    style: TextStyle(
                      color: Color(0xFF60769D),
                      height: 1.4,
                    ),
                  ),
                  const SizedBox(height: 18),
                  TextField(
                    controller: controller,
                    autofocus: true,
                    keyboardType:
                    const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Measurement',
                      suffixText: 'cm',
                      errorText: errorMessage,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  onPressed: () {
                    final value = double.tryParse(
                      controller.text
                          .trim()
                          .replaceAll(',', '.'),
                    );

                    if (value == null ||
                        value <= 0 ||
                        value > 300) {
                      setDialogState(() {
                        errorMessage = 'Enter a valid measurement.';
                      });
                      return;
                    }

                    Navigator.of(context).pop(value);
                  },
                  child: const Text('Save'),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();

    if (result == null || !mounted) return;

    setState(() {
      measurement.value = result;
      _measurementsConfirmed = false;
    });
  }

  void _confirmMeasurements() {
    if (_measurements.isEmpty) return;

    setState(() {
      _measurementsConfirmed = true;
    });

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          behavior: SnackBarBehavior.floating,
          content: Text(
            _isMenShirt
                ? 'Camera references reviewed. Complete the tailor checks before making the shirt.'
                : 'Measurements reviewed. They have not been saved yet.',
          ),
        ),
      );
  }

  @override
  void dispose() {
    _poseDetector.close();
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
          'Review Measurements',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        centerTitle: true,
      ),
      body: _isAnalyzing ? _buildAnalyzingState() : _buildBody(),
    );
  }

  Widget _buildAnalyzingState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 78,
              height: 78,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF2FF),
                borderRadius: BorderRadius.circular(24),
              ),
              child: const Center(
                child: CircularProgressIndicator(
                  color: Color(0xFF2167E8),
                  strokeWidth: 3,
                ),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Analyzing your photo',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF10265A),
                fontSize: 21,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'TailorGo is detecting body landmarks and calculating starting estimates.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Color(0xFF60769D),
                fontSize: 14,
                height: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody() {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCustomerHeader(),
          const SizedBox(height: 18),
          _buildEstimateNotice(),
          const SizedBox(height: 24),
          if (_error != null)
            _buildErrorCard()
          else ...[
            _buildSectionHeader(),
            const SizedBox(height: 12),
            ..._measurements.map(_buildMeasurementCard),
            if (_isMenShirt) ...[
              const SizedBox(height: 14),
              _buildTailorChecklist(),
            ],
            const SizedBox(height: 12),
            _buildHeightCard(),
            const SizedBox(height: 24),
            _buildReviewGuidance(),
            const SizedBox(height: 24),
            _buildConfirmButton(),
          ],
        ],
      ),
    );
  }

  Widget _buildCustomerHeader() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFFDDE7F7)),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.file(
              File(widget.imagePath),
              width: 76,
              height: 94,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) {
                return Container(
                  width: 76,
                  height: 94,
                  color: const Color(0xFFEAF2FF),
                  child: const Icon(
                    Icons.person_rounded,
                    color: Color(0xFF2167E8),
                    size: 36,
                  ),
                );
              },
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.customerName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF10265A),
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  _displayGarmentName,
                  style: const TextStyle(
                    color: Color(0xFF60769D),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _buildSmallTag(widget.gender),
                    const SizedBox(width: 7),
                    _buildSmallTag(
                      '${widget.customerHeightCm.toStringAsFixed(1)} cm',
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSmallTag(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: const Color(0xFFEAF2FF),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF2167E8),
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildEstimateNotice() {
    if (_isMenShirt && _isLongSleeve) {
      return _buildNotice(
        title: 'Men’s shirt: long sleeve',
        message:
        'The camera provides body and arm references. It cannot yet guarantee the finished shirt measurements. Check the values with your normal tailoring method.',
        icon: Icons.straighten_rounded,
        backgroundColor: const Color(0xFFEAF2FF),
        borderColor: const Color(0xFFBFDBFE),
        iconBackground: const Color(0xFFDCEBFF),
        titleColor: const Color(0xFF1E40AF),
        textColor: const Color(0xFF31558F),
      );
    }

    if (_isMenShirt && _isShortSleeve) {
      return _buildNotice(
        title: 'Men’s shirt: short sleeve',
        message:
        'The camera can estimate the upper-arm area, but it cannot yet detect where the short sleeve should end. Use the reference values only as a guide.',
        icon: Icons.info_outline_rounded,
        backgroundColor: const Color(0xFFFFF4E6),
        borderColor: const Color(0xFFFFE0B2),
        iconBackground: const Color(0xFFFFE6BF),
        titleColor: const Color(0xFF7D5100),
        textColor: const Color(0xFF8A5A00),
      );
    }

    if (_isMenShirt) {
      return _buildNotice(
        title: 'Men’s shirt camera references',
        message:
        'These are starting references from the customer’s photo. The tailor must check the actual shirt measurements before making the garment.',
        icon: Icons.info_outline_rounded,
        backgroundColor: const Color(0xFFFFF4E6),
        borderColor: const Color(0xFFFFE0B2),
        iconBackground: const Color(0xFFFFE6BF),
        titleColor: const Color(0xFF7D5100),
        textColor: const Color(0xFF8A5A00),
      );
    }

    return _buildNotice(
      title: 'Camera estimates',
      message:
      'Review every measurement and correct it when necessary. TailorGo measures - the tailor decides.',
      icon: Icons.info_outline_rounded,
      backgroundColor: const Color(0xFFFFF4E6),
      borderColor: const Color(0xFFFFE0B2),
      iconBackground: const Color(0xFFFFE6BF),
      titleColor: const Color(0xFF7D5100),
      textColor: const Color(0xFF8A5A00),
    );
  }

  Widget _buildNotice({
    required String title,
    required String message,
    required IconData icon,
    required Color backgroundColor,
    required Color borderColor,
    required Color iconBackground,
    required Color titleColor,
    required Color textColor,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: borderColor),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconBackground,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: titleColor, size: 21),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: titleColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  message,
                  style: TextStyle(
                    color: textColor,
                    fontSize: 13,
                    height: 1.45,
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

  Widget _buildSectionHeader() {
    return Row(
      children: [
        const Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Camera references',
                style: TextStyle(
                  color: Color(0xFF10265A),
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Tap a value to correct it.',
                style: TextStyle(
                  color: Color(0xFF60769D),
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
        if (_measurementsConfirmed)
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 10,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: const Color(0xFFE7F8EF),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.check_circle_rounded,
                  color: Color(0xFF16834A),
                  size: 16,
                ),
                SizedBox(width: 5),
                Text(
                  'Reviewed',
                  style: TextStyle(
                    color: Color(0xFF16834A),
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildMeasurementCard(_MeasurementValue item) {
    final isReference = item.note?.isNotEmpty ?? false;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(
          color: _measurementsConfirmed
              ? const Color(0xFFBFE8D0)
              : const Color(0xFFDDE7F7),
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(19),
          onTap: () => _editMeasurement(item),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: 15,
              vertical: 14,
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: isReference
                        ? const Color(0xFFFFF4E6)
                        : const Color(0xFFEAF2FF),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    item.icon,
                    color: isReference
                        ? const Color(0xFF9A6500)
                        : const Color(0xFF2167E8),
                    size: 23,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.name,
                        style: const TextStyle(
                          color: Color(0xFF10265A),
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        item.note ?? 'Camera estimate',
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: isReference
                              ? const Color(0xFF9A6500)
                              : const Color(0xFF8495B2),
                          fontSize: 11,
                          height: 1.35,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${item.value.toStringAsFixed(1)} cm',
                      style: const TextStyle(
                        color: Color(0xFF142A63),
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 3),
                    const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Edit',
                          style: TextStyle(
                            color: Color(0xFF2167E8),
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(width: 3),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: Color(0xFF2167E8),
                          size: 16,
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTailorChecklist() {
    final checks = <_TailorCheck>[
      _TailorCheck(
        title: 'Neck',
        description:
        'Measure around the neck using your usual collar measurement method.',
        icon: Icons.circle_outlined,
      ),
      _TailorCheck(
        title: 'Chest',
        description:
        'Measure around the fullest part of the chest.',
        icon: Icons.accessibility_new_rounded,
      ),
      _TailorCheck(
        title: 'Waist',
        description:
        'Measure around the waist where the shirt should fit.',
        icon: Icons.straighten_rounded,
      ),
      _TailorCheck(
        title: 'Shirt length',
        description:
        'Measure from the shoulder area to the desired bottom edge of the shirt.',
        icon: Icons.height_rounded,
      ),
      _TailorCheck(
        title: 'Sleeve length',
        description: _isShortSleeve
            ? 'Measure from the shoulder to the chosen short-sleeve ending point.'
            : 'Check the sleeve length from the shoulder to the intended cuff position.',
        icon: Icons.straighten_rounded,
      ),
      _TailorCheck(
        title: 'Cuff',
        description:
        'Check the wrist and desired cuff opening for the shirt.',
        icon: Icons.watch_rounded,
      ),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFDDE7F7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Tailor checks',
            style: TextStyle(
              color: Color(0xFF10265A),
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 5),
          const Text(
            'These shirt measurements still need to be checked with a measuring tape.',
            style: TextStyle(
              color: Color(0xFF60769D),
              fontSize: 13,
              height: 1.45,
            ),
          ),
          const SizedBox(height: 14),
          ...checks.map(
                (check) => Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 34,
                    height: 34,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF4E6),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      check.icon,
                      color: const Color(0xFF9A6500),
                      size: 18,
                    ),
                  ),
                  const SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          check.title,
                          style: const TextStyle(
                            color: Color(0xFF10265A),
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          check.description,
                          style: const TextStyle(
                            color: Color(0xFF60769D),
                            fontSize: 12,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 6),
                  const Text(
                    'Check',
                    style: TextStyle(
                      color: Color(0xFF9A6500),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Divider(height: 8, color: Color(0xFFE8EEF8)),
          const SizedBox(height: 8),
          const Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline_rounded,
                color: Color(0xFF2167E8),
                size: 18,
              ),
              SizedBox(width: 8),
              Expanded(
                child: Text(
                  'This is a review checklist, not a saved measurement record. We will add manual measurement entry and customer saving as a separate step.',
                  style: TextStyle(
                    color: Color(0xFF60769D),
                    fontSize: 12,
                    height: 1.45,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildHeightCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF0F5FF),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.height_rounded,
              color: Color(0xFF2167E8),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Reference height',
                  style: TextStyle(
                    color: Color(0xFF60769D),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 3),
                Text(
                  'Customer height used for calibration',
                  style: TextStyle(
                    color: Color(0xFF10265A),
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          Text(
            '${widget.customerHeightCm.toStringAsFixed(1)} cm',
            style: const TextStyle(
              color: Color(0xFF142A63),
              fontSize: 16,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReviewGuidance() {
    final List<String> guidance;

    if (_isMenShirt && _isShortSleeve) {
      guidance = [
        'Use the upper-arm values as references, not as final sleeve measurements.',
        'Check the short-sleeve ending point with your normal tailoring method.',
        'Check the neck, chest, waist, shirt length and cuff.',
        'Correct any camera estimate that does not look right.',
      ];
    } else if (_isMenShirt && _isLongSleeve) {
      guidance = [
        'Use the arm-length values as references, not guaranteed finished sleeve measurements.',
        'Check the sleeve and cuff using your normal tailoring method.',
        'Check the neck, chest, waist and shirt length.',
        'Correct any camera estimate that does not look right.',
      ];
    } else if (_isMenShirt) {
      guidance = [
        'Check the actual shirt measurements using your normal tailoring method.',
        'Correct any camera reference that does not look right.',
        'Confirm only when you are satisfied with the estimates.',
      ];
    } else {
      guidance = [
        'Check each measurement against your usual tailoring method.',
        'Correct any value that does not look right.',
        'Confirm only when you are satisfied with the results.',
      ];
    }

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(19),
        border: Border.all(color: const Color(0xFFDDE7F7)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.checklist_rounded,
                color: Color(0xFF2167E8),
                size: 21,
              ),
              SizedBox(width: 9),
              Text(
                'Before you confirm',
                style: TextStyle(
                  color: Color(0xFF10265A),
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...guidance.map(
                (item) => Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '•',
                    style: TextStyle(
                      color: Color(0xFF2167E8),
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      item,
                      style: const TextStyle(
                        color: Color(0xFF60769D),
                        fontSize: 13,
                        height: 1.5,
                      ),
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

  Widget _buildConfirmButton() {
    return SizedBox(
      width: double.infinity,
      height: 56,
      child: FilledButton.icon(
        onPressed: _confirmMeasurements,
        icon: Icon(
          _measurementsConfirmed
              ? Icons.check_circle_rounded
              : Icons.check_rounded,
        ),
        label: Text(
          _measurementsConfirmed
              ? 'Camera References Reviewed'
              : 'Confirm Camera References',
        ),
        style: FilledButton.styleFrom(
          backgroundColor: _measurementsConfirmed
              ? const Color(0xFF16834A)
              : const Color(0xFF2167E8),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _buildErrorCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFDDE7F7)),
      ),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: const Color(0xFFFFEEEE),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Icon(
              Icons.warning_amber_rounded,
              color: Color(0xFFD64545),
              size: 30,
            ),
          ),
          const SizedBox(height: 16),
          const Text(
            'Measurement analysis failed',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Color(0xFF10265A),
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _error ?? 'We could not analyze this photo.',
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Color(0xFF60769D),
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}

class _MeasurementValue {
  final String name;
  double value;
  final IconData icon;
  final String? note;

  _MeasurementValue({
    required this.name,
    required this.value,
    required this.icon,
    this.note,
  });
}

class _TailorCheck {
  final String title;
  final String description;
  final IconData icon;

const _TailorCheck({
    required this.title,
    required this.description,
    required this.icon,
  });
}
