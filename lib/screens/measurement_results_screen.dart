import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

class MeasurementResultsScreen extends StatefulWidget {
  final String customerName;
  final String gender;
  final String garmentName;
  final File capturedPhoto;
  final double heightCm;

  const MeasurementResultsScreen({
    super.key,
    required this.customerName,
    required this.gender,
    required this.garmentName,
    required this.capturedPhoto,
    required this.heightCm,
  });

  @override
  State<MeasurementResultsScreen> createState() =>
      _MeasurementResultsScreenState();
}

class _MeasurementResultsScreenState
    extends State<MeasurementResultsScreen> {
  PoseDetector? _poseDetector;

  bool _isAnalyzing = true;
  String? _errorMessage;

  final Map<String, double> _measurements = {};

  @override
  void initState() {
    super.initState();
    _analyzePhoto();
  }

  @override
  void dispose() {
    _poseDetector?.close();
    super.dispose();
  }

  Future<void> _analyzePhoto() async {
    try {
      final detector = PoseDetector(
        options: PoseDetectorOptions(
          mode: PoseDetectionMode.single,
          model: PoseDetectionModel.base,
        ),
      );

      _poseDetector = detector;

      final inputImage = InputImage.fromFile(widget.capturedPhoto);

      final poses = await detector.processImage(inputImage);

      if (poses.isEmpty) {
        throw Exception(
          'TailorGo could not detect a full body in the photo.',
        );
      }

      final pose = poses.first;

      final scale = _calculateScale(pose);

      if (scale == null) {
        throw Exception(
          'Not enough body points were detected. '
              'Please retake the photo with the full body visible.',
        );
      }

      final measurements = _calculateMeasurements(
        pose,
        scale,
      );

      if (!mounted) return;

      setState(() {
        _measurements
          ..clear()
          ..addAll(measurements);

        _isAnalyzing = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isAnalyzing = false;
        _errorMessage =
        'We could not calculate the measurements from this photo.';
      });
    }
  }

  double? _calculateScale(Pose pose) {
    final nose = pose.landmarks[PoseLandmarkType.nose];

    final leftAnkle = pose.landmarks[PoseLandmarkType.leftAnkle];
    final rightAnkle = pose.landmarks[PoseLandmarkType.rightAnkle];

    if (nose == null || leftAnkle == null || rightAnkle == null) {
      return null;
    }

    final ankleY =
        (leftAnkle.y + rightAnkle.y) / 2;

    final pixelHeight =
    (ankleY - nose.y).abs();

    if (pixelHeight < 100) {
      return null;
    }

    return widget.heightCm / pixelHeight;
  }

  Map<String, double> _calculateMeasurements(
      Pose pose,
      double scale,
      ) {
    final result = <String, double>{};

    final leftShoulder =
    pose.landmarks[PoseLandmarkType.leftShoulder];
    final rightShoulder =
    pose.landmarks[PoseLandmarkType.rightShoulder];

    final leftElbow =
    pose.landmarks[PoseLandmarkType.leftElbow];
    final rightElbow =
    pose.landmarks[PoseLandmarkType.rightElbow];

    final leftWrist =
    pose.landmarks[PoseLandmarkType.leftWrist];
    final rightWrist =
    pose.landmarks[PoseLandmarkType.rightWrist];

    final leftHip =
    pose.landmarks[PoseLandmarkType.leftHip];
    final rightHip =
    pose.landmarks[PoseLandmarkType.rightHip];

    final leftKnee =
    pose.landmarks[PoseLandmarkType.leftKnee];
    final rightKnee =
    pose.landmarks[PoseLandmarkType.rightKnee];

    final leftAnkle =
    pose.landmarks[PoseLandmarkType.leftAnkle];
    final rightAnkle =
    pose.landmarks[PoseLandmarkType.rightAnkle];

    if (leftShoulder != null &&
        rightShoulder != null) {
      final shoulderWidth = _distance(
        leftShoulder,
        rightShoulder,
      );

      result['Shoulder Width'] =
          shoulderWidth * scale;
    }

    final leftArm = _bodySegmentSum([
      leftShoulder,
      leftElbow,
      leftWrist,
    ]);

    final rightArm = _bodySegmentSum([
      rightShoulder,
      rightElbow,
      rightWrist,
    ]);

    final armValues = [
      if (leftArm != null) leftArm,
      if (rightArm != null) rightArm,
    ];

    if (armValues.isNotEmpty) {
      result['Arm Length'] =
          (_average(armValues)) * scale;
    }

    if (leftShoulder != null &&
        rightShoulder != null &&
        leftHip != null &&
        rightHip != null) {
      final shoulderCenter = _midpoint(
        leftShoulder,
        rightShoulder,
      );

      final hipCenter = _midpoint(
        leftHip,
        rightHip,
      );

      result['Torso Length'] =
          _distance(
            shoulderCenter,
            hipCenter,
          ) *
              scale;
    }

    final leftLeg = _bodySegmentSum([
      leftHip,
      leftKnee,
      leftAnkle,
    ]);

    final rightLeg = _bodySegmentSum([
      rightHip,
      rightKnee,
      rightAnkle,
    ]);

    final legValues = [
      if (leftLeg != null) leftLeg,
      if (rightLeg != null) rightLeg,
    ];

    if (legValues.isNotEmpty) {
      result['Leg Length'] =
          (_average(legValues)) * scale;
    }

    return result;
  }

  double? _bodySegmentSum(
      List<PoseLandmark?> points,
      ) {
    final valid = points.whereType<PoseLandmark>().toList();

    if (valid.length < 2) {
      return null;
    }

    double total = 0;

    for (var i = 0; i < valid.length - 1; i++) {
      total += _distance(
        valid[i],
        valid[i + 1],
      );
    }

    return total;
  }

  double _distance(
      PoseLandmark first,
      PoseLandmark second,
      ) {
    final dx = first.x - second.x;
    final dy = first.y - second.y;

    return math.sqrt(
      (dx * dx) + (dy * dy),
    );
  }

  PoseLandmark _midpoint(
      PoseLandmark first,
      PoseLandmark second,
      ) {
    return PoseLandmark(
      type: first.type,
      x: (first.x + second.x) / 2,
      y: (first.y + second.y) / 2,
      z: (first.z + second.z) / 2,
      likelihood:
      (first.likelihood + second.likelihood) / 2,
    );
  }

  double _average(List<double> values) {
    if (values.isEmpty) {
      return 0;
    }

    return values.reduce((a, b) => a + b) /
        values.length;
  }

  void _editMeasurement(String name) {
    final current = _measurements[name] ?? 0;

    final controller = TextEditingController(
      text: current.toStringAsFixed(1),
    );

    showDialog<void>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: Text(name),
          content: TextField(
            controller: controller,
            autofocus: true,
            keyboardType:
            const TextInputType.numberWithOptions(
              decimal: true,
            ),
            decoration: const InputDecoration(
              labelText: 'Measurement',
              suffixText: 'cm',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () {
                final value =
                double.tryParse(controller.text);

                if (value != null &&
                    value > 0 &&
                    value < 300) {
                  setState(() {
                    _measurements[name] = value;
                  });
                }

                Navigator.pop(context);
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    ).then((_) {
      controller.dispose();
    });
  }

  void _confirmMeasurements() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text(
          'Measurements confirmed. Customer saving will be added next.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        backgroundColor: Colors.white,
        foregroundColor: const Color(0xFF111827),
        elevation: 0,
        title: const Text(
          'Measurement Results',
          style: TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isAnalyzing) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 42,
              height: 42,
              child: CircularProgressIndicator(
                strokeWidth: 3,
              ),
            ),
            SizedBox(height: 18),
            Text(
              'Analyzing body position...',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
              ),
            ),
            SizedBox(height: 6),
            Text(
              'This may take a few seconds.',
              style: TextStyle(
                color: Color(0xFF64748B),
              ),
            ),
          ],
        ),
      );
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: const Color(0xFFFEE2E2),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: const Icon(
                  Icons.warning_amber_rounded,
                  size: 38,
                  color: Color(0xFFDC2626),
                ),
              ),
              const SizedBox(height: 18),
              const Text(
                'Measurement failed',
                style: TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Color(0xFF64748B),
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                },
                child: const Text('Retake Photo'),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        20,
        20,
        20,
        32,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildCustomerSummary(),

          const SizedBox(height: 20),

          _buildPhotoPreview(),

          const SizedBox(height: 24),

          const Text(
            'Camera estimates',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Color(0xFF111827),
            ),
          ),

          const SizedBox(height: 7),

          const Text(
            'Review every value before using it for tailoring.',
            style: TextStyle(
              fontSize: 14,
              color: Color(0xFF64748B),
            ),
          ),

          const SizedBox(height: 18),

          _buildImportantNotice(),

          const SizedBox(height: 18),

          if (_measurements.isEmpty)
            _buildNoMeasurements()
          else
            ..._measurements.entries.map(
                  (entry) => _buildMeasurementCard(
                entry.key,
                entry.value,
              ),
            ),

          const SizedBox(height: 20),

          _buildHeightCard(),

          const SizedBox(height: 28),

          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _confirmMeasurements,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2563EB),
                foregroundColor: Colors.white,
                elevation: 0,
                minimumSize: const Size.fromHeight(58),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(17),
                ),
              ),
              child: const Text(
                'Confirm Measurements',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),

          const SizedBox(height: 12),

          const Center(
            child: Text(
              'TailorGo measures. The tailor decides.',
              style: TextStyle(
                color: Color(0xFF94A3B8),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustomerSummary() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFDBEAFE),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.person_rounded,
              color: Color(0xFF2563EB),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  widget.customerName,
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${widget.garmentName} • ${widget.gender}',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF64748B),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoPreview() {
    return Container(
      width: double.infinity,
      height: 230,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Colors.black,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Image.file(
        widget.capturedPhoto,
        fit: BoxFit.cover,
      ),
    );
  }

  Widget _buildImportantNotice() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF7ED),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: const Color(0xFFFED7AA),
        ),
      ),
      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          const Icon(
            Icons.info_outline_rounded,
            color: Color(0xFFEA580C),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'These are camera-based estimates. '
                  'They are not a replacement for a tailor’s tape measurement. '
                  'Check and correct them before use.',
              style: TextStyle(
                color: Colors.orange.shade900,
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

  Widget _buildMeasurementCard(
      String name,
      double value,
      ) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 46,
            height: 46,
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(13),
            ),
            child: const Icon(
              Icons.straighten_rounded,
              color: Color(0xFF2563EB),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF334155),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${value.toStringAsFixed(1)} cm',
                  style: const TextStyle(
                    fontSize: 21,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF111827),
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            onPressed: () => _editMeasurement(name),
            icon: const Icon(
              Icons.edit_rounded,
              color: Color(0xFF2563EB),
            ),
            tooltip: 'Edit',
          ),
        ],
      ),
    );
  }

  Widget _buildHeightCard() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: const Color(0xFFEFF6FF),
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: const Color(0xFFBFDBFE),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.height_rounded,
            color: Color(0xFF2563EB),
            size: 30,
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                const Text(
                  'Reference Height',
                  style: TextStyle(
                    color: Color(0xFF1E40AF),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  '${widget.heightCm.toStringAsFixed(1)} cm',
                  style: const TextStyle(
                    color: Color(0xFF111827),
                    fontSize: 21,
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

  Widget _buildNoMeasurements() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(
          color: const Color(0xFFE2E8F0),
        ),
      ),
      child: const Text(
        'No reliable body measurements were detected. '
            'Please retake the photo with the customer fully visible.',
        style: TextStyle(
          color: Color(0xFF64748B),
          height: 1.45,
        ),
      ),
    );
  }
}