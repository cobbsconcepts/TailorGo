import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_commons/google_mlkit_commons.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

class CameraMeasurementScreen extends StatefulWidget {
  final String customerName;
  final String? gender;
  final String garmentName;

  const CameraMeasurementScreen({
    super.key,
    required this.customerName,
    required this.gender,
    required this.garmentName,
  });

  @override
  State<CameraMeasurementScreen> createState() =>
      _CameraMeasurementScreenState();
}

class _CameraMeasurementScreenState
    extends State<CameraMeasurementScreen> {
  CameraController? _cameraController;
  late final PoseDetector _poseDetector;

  bool _isInitializing = true;
  bool _isProcessingFrame = false;
  bool _isPoseDetected = false;
  bool _hasFullBody = false;

  String _statusMessage = 'Preparing camera...';

  @override
  void initState() {
    super.initState();

    _poseDetector = PoseDetector(
      options: PoseDetectorOptions(
        model: PoseDetectionModel.base,
        mode: PoseDetectionMode.stream,
      ),
    );

    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();

      if (cameras.isEmpty) {
        if (!mounted) return;

        setState(() {
          _isInitializing = false;
          _statusMessage = 'No camera was found on this device.';
        });

        return;
      }

      CameraDescription selectedCamera = cameras.first;

      for (final camera in cameras) {
        if (camera.lensDirection == CameraLensDirection.back) {
          selectedCamera = camera;
          break;
        }
      }

      final controller = CameraController(
        selectedCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );

      await controller.initialize();

      if (!mounted) {
        await controller.dispose();
        return;
      }

      _cameraController = controller;

      setState(() {
        _isInitializing = false;
        _statusMessage = 'Position the customer inside the guide.';
      });

      await controller.startImageStream(_processCameraImage);
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _isInitializing = false;
        _statusMessage = 'Unable to start the camera.';
      });
    }
  }

  Future<void> _processCameraImage(CameraImage image) async {
    if (_isProcessingFrame || _cameraController == null) {
      return;
    }

    _isProcessingFrame = true;

    try {
      final inputImage = _inputImageFromCameraImage(image);

      if (inputImage == null) {
        return;
      }

      final poses = await _poseDetector.processImage(inputImage);

      if (!mounted) return;

      if (poses.isEmpty) {
        setState(() {
          _isPoseDetected = false;
          _hasFullBody = false;
          _statusMessage = 'Move into the camera view.';
        });

        return;
      }

      final pose = poses.first;

      final requiredLandmarks = [
        PoseLandmarkType.nose,
        PoseLandmarkType.leftShoulder,
        PoseLandmarkType.rightShoulder,
        PoseLandmarkType.leftHip,
        PoseLandmarkType.rightHip,
        PoseLandmarkType.leftKnee,
        PoseLandmarkType.rightKnee,
        PoseLandmarkType.leftAnkle,
        PoseLandmarkType.rightAnkle,
      ];

      final allLandmarksVisible = requiredLandmarks.every(
            (type) => pose.landmarks[type] != null,
      );

      setState(() {
        _isPoseDetected = true;
        _hasFullBody = allLandmarksVisible;

        if (allLandmarksVisible) {
          _statusMessage = 'Good! Full body detected.';
        } else {
          _statusMessage =
          'Make sure the customer’s full body is visible.';
        }
      });
    } catch (_) {
      // Keep the camera running even if an individual frame fails.
    } finally {
      _isProcessingFrame = false;
    }
  }

  InputImage? _inputImageFromCameraImage(CameraImage image) {
    final controller = _cameraController;

    if (controller == null) {
      return null;
    }

    final camera = controller.description;

    final sensorOrientation = camera.sensorOrientation;

    final orientations = <DeviceOrientation, int>{
      DeviceOrientation.portraitUp: 0,
      DeviceOrientation.landscapeLeft: 90,
      DeviceOrientation.portraitDown: 180,
      DeviceOrientation.landscapeRight: 270,
    };

    final deviceOrientation =
        controller.value.deviceOrientation;

    final rotationCompensation =
    orientations[deviceOrientation];

    if (rotationCompensation == null) {
      return null;
    }

    final rotationDegrees =
        (sensorOrientation - rotationCompensation + 360) % 360;

    final rotation =
    InputImageRotationValue.fromRawValue(rotationDegrees);

    if (rotation == null) {
      return null;
    }

    final format =
    InputImageFormatValue.fromRawValue(image.format.raw);

    if (format == null) {
      return null;
    }

    if (image.planes.length != 1) {
      return null;
    }

    final plane = image.planes.first;

    return InputImage.fromBytes(
      bytes: plane.bytes,
      metadata: InputImageMetadata(
        size: Size(
          image.width.toDouble(),
          image.height.toDouble(),
        ),
        rotation: rotation,
        format: format,
        bytesPerRow: plane.bytesPerRow,
      ),
    );
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    _poseDetector.close();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _cameraController;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (_isInitializing)
              const Center(
                child: CircularProgressIndicator(
                  color: Colors.white,
                ),
              )
            else if (controller != null &&
                controller.value.isInitialized)
              CameraPreview(controller)
            else
              _cameraUnavailable(),

            _cameraOverlay(),

            _topInformation(),

            _bottomControls(),
          ],
        ),
      ),
    );
  }

  Widget _cameraUnavailable() {
    return Container(
      color: const Color(0xFF111827),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(30),
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.no_photography_rounded,
            color: Colors.white,
            size: 58,
          ),
          SizedBox(height: 18),
          Text(
            'Camera unavailable',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _topInformation() {
    return Positioned(
      top: 16,
      left: 16,
      right: 16,
      child: Row(
        children: [
          Material(
            color: Colors.black.withValues(alpha: 0.45),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () => Navigator.of(context).pop(),
              child: const Padding(
                padding: EdgeInsets.all(11),
                child: Icon(
                  Icons.arrow_back_rounded,
                  color: Colors.white,
                  size: 24,
                ),
              ),
            ),
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 15,
                vertical: 11,
              ),
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.customerName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    widget.garmentName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFFD1D5DB),
                      fontSize: 12,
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

  Widget _cameraOverlay() {
    return IgnorePointer(
      child: Center(
        child: Container(
          width: 260,
          height: 500,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(130),
            border: Border.all(
              color: _hasFullBody
                  ? const Color(0xFF22C55E)
                  : Colors.white.withValues(alpha: 0.85),
              width: 3,
            ),
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned(
                top: 55,
                child: Container(
                  width: 105,
                  height: 105,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.45),
                      width: 2,
                    ),
                  ),
                ),
              ),

              Positioned(
                left: 28,
                right: 28,
                top: 170,
                child: Container(
                  height: 2,
                  color: Colors.white.withValues(alpha: 0.35),
                ),
              ),

              Positioned(
                bottom: 80,
                child: Icon(
                  _hasFullBody
                      ? Icons.check_circle_rounded
                      : Icons.person_outline_rounded,
                  color: _hasFullBody
                      ? const Color(0xFF22C55E)
                      : Colors.white.withValues(alpha: 0.7),
                  size: 42,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bottomControls() {
    return Positioned(
      left: 16,
      right: 16,
      bottom: 20,
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: 18,
              vertical: 13,
            ),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.58),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                Icon(
                  _isPoseDetected
                      ? Icons.accessibility_new_rounded
                      : Icons.info_outline_rounded,
                  color: _hasFullBody
                      ? const Color(0xFF22C55E)
                      : Colors.white,
                  size: 23,
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(
                    _statusMessage,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      height: 1.3,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 12),

          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: Colors.black.withValues(alpha: 0.58),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Live body detection',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      SizedBox(height: 3),
                      Text(
                        'TailorGo is checking your position.',
                        style: TextStyle(
                          color: Color(0xFFD1D5DB),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),

                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: _hasFullBody
                        ? const Color(0xFF22C55E)
                        : const Color(0xFF2563EB),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    _hasFullBody
                        ? Icons.check_rounded
                        : Icons.person_rounded,
                    color: Colors.white,
                    size: 25,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}