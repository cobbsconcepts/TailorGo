import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

class CameraMeasurementScreen extends StatefulWidget {
  final String customerName;
  final String gender;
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

  bool _isCameraInitialized = false;
  bool _isProcessingFrame = false;
  bool _isPoseDetected = false;
  bool _isReady = false;

  // Capture state.
  bool _isCountingDown = false;
  bool _isCapturing = false;
  XFile? _capturedPhoto;

  int _countdown = 3;

  String _positionMessage = 'Position yourself inside the guide';

  Color _statusColor = Colors.orange;

  // ===========================================================================
  // POSITION SMOOTHING
  // ===========================================================================

  final List<double> _centerHistory = [];
  final List<double> _bodyHeightHistory = [];
  final List<double> _shoulderWidthHistory = [];

  static const int _historyLength = 16;

  // ===========================================================================
  // GUIDANCE TIMING
  // ===========================================================================

  DateTime? _goodPositionSince;

  static const Duration _requiredStableDuration =
  Duration(seconds: 2);

  DateTime? _lastGuidanceChange;

  static const Duration _minimumGuidanceDuration =
  Duration(milliseconds: 550);

  // ===========================================================================
  // CENTER HYSTERESIS
  // ===========================================================================

  bool _wasCentered = false;

  // ===========================================================================
  // CAMERA IMAGE SIZE
  // ===========================================================================

  int _imageWidth = 0;
  int _imageHeight = 0;

  // ===========================================================================
  // INITIALIZATION
  // ===========================================================================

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

  // ===========================================================================
  // CAMERA INITIALIZATION
  // ===========================================================================

  Future<void> _initializeCamera() async {
    try {
      final cameras = await availableCameras();

      if (cameras.isEmpty) {
        if (!mounted) return;

        setState(() {
          _positionMessage = 'No camera found';
          _statusColor = Colors.red;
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

      _cameraController = CameraController(
        selectedCamera,
        ResolutionPreset.medium,
        enableAudio: false,
        imageFormatGroup: ImageFormatGroup.nv21,
      );

      await _cameraController!.initialize();

      if (!mounted) return;

      setState(() {
        _isCameraInitialized = true;
      });

      await _cameraController!.startImageStream(
        _processCameraImage,
      );
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _positionMessage = 'Unable to start camera';
        _statusColor = Colors.red;
      });
    }
  }

  // ===========================================================================
  // CAMERA FRAME PROCESSING
  // ===========================================================================

  Future<void> _processCameraImage(CameraImage image) async {
    if (_isProcessingFrame ||
        !_isCameraInitialized ||
        _isCountingDown ||
        _isCapturing) {
      return;
    }

    _isProcessingFrame = true;

    _imageWidth = image.width;
    _imageHeight = image.height;

    try {
      final inputImage = _inputImageFromCameraImage(image);

      if (inputImage == null) {
        return;
      }

      final poses =
      await _poseDetector.processImage(inputImage);

      if (poses.isEmpty) {
        _handleNoPose();
        return;
      }

      final pose = poses.first;

      _handlePose(pose);
    } catch (_) {
      // Ignore individual frame errors so the camera keeps running.
    } finally {
      _isProcessingFrame = false;
    }
  }

  // ===========================================================================
  // POSE HANDLING
  // ===========================================================================

  void _handlePose(Pose pose) {
    final nose =
    pose.landmarks[PoseLandmarkType.nose];

    final leftShoulder =
    pose.landmarks[PoseLandmarkType.leftShoulder];

    final rightShoulder =
    pose.landmarks[PoseLandmarkType.rightShoulder];

    final leftAnkle =
    pose.landmarks[PoseLandmarkType.leftAnkle];

    final rightAnkle =
    pose.landmarks[PoseLandmarkType.rightAnkle];

    if (nose == null ||
        leftShoulder == null ||
        rightShoulder == null ||
        leftAnkle == null ||
        rightAnkle == null) {
      _handleIncompletePose();
      return;
    }

    // =========================================================================
    // BODY CENTER
    // =========================================================================

    final shoulderCenterX =
        (leftShoulder.x + rightShoulder.x) / 2.0;

    final ankleCenterX =
        (leftAnkle.x + rightAnkle.x) / 2.0;

    final bodyCenterX =
        (shoulderCenterX + ankleCenterX) / 2.0;

    final imageWidth =
    _imageWidth > 0
        ? _imageWidth.toDouble()
        : 1.0;

    final normalizedCenter =
        bodyCenterX / imageWidth;

    // =========================================================================
    // BODY HEIGHT
    // =========================================================================

    final leftBodyHeight =
    (nose.y - leftAnkle.y).abs();

    final rightBodyHeight =
    (nose.y - rightAnkle.y).abs();

    final bodyHeight =
    math.max(
      leftBodyHeight,
      rightBodyHeight,
    ).toDouble();

    final imageHeight =
    _imageHeight > 0
        ? _imageHeight.toDouble()
        : 1.0;

    final bodyHeightRatio =
        bodyHeight / imageHeight;

    // =========================================================================
    // SHOULDER WIDTH
    // =========================================================================

    final shoulderWidth =
    (leftShoulder.x - rightShoulder.x).abs();

    final shoulderWidthRatio =
        shoulderWidth / imageWidth;

    // =========================================================================
    // SMOOTH VALUES
    // =========================================================================

    _addSample(
      _centerHistory,
      normalizedCenter,
    );

    _addSample(
      _bodyHeightHistory,
      bodyHeightRatio,
    );

    _addSample(
      _shoulderWidthHistory,
      shoulderWidthRatio,
    );

    if (_centerHistory.length < 5) {
      if (!mounted) return;

      setState(() {
        _isPoseDetected = true;
        _isReady = false;
        _positionMessage =
        'Hold still while we find your position';
        _statusColor = Colors.orange;
      });

      return;
    }

    final smoothCenter =
    _average(_centerHistory);

    final smoothBodyHeight =
    _average(_bodyHeightHistory);

    final smoothShoulderWidth =
    _average(_shoulderWidthHistory);

    if (!mounted) return;

    if (!_isPoseDetected) {
      setState(() {
        _isPoseDetected = true;
      });
    }

    _updatePositionGuidance(
      smoothCenter,
      smoothBodyHeight,
      smoothShoulderWidth,
    );
  }

  // ===========================================================================
  // SMOOTHING HELPERS
  // ===========================================================================

  void _addSample(
      List<double> list,
      double value,
      ) {
    list.add(value);

    if (list.length > _historyLength) {
      list.removeAt(0);
    }
  }

  double _average(List<double> values) {
    if (values.isEmpty) {
      return 0.0;
    }

    double total = 0.0;

    for (final value in values) {
      total += value;
    }

    return total / values.length;
  }

  // ===========================================================================
  // POSITION GUIDANCE
  // ===========================================================================

  void _updatePositionGuidance(
      double center,
      double bodyHeightRatio,
      double shoulderWidthRatio,
      ) {
    const double centerGoodLeft = 0.34;
    const double centerGoodRight = 0.66;

    const double centerExitLeft = 0.30;
    const double centerExitRight = 0.70;

    final bool centered;

    if (_wasCentered) {
      centered =
          center >= centerExitLeft &&
              center <= centerExitRight;
    } else {
      centered =
          center >= centerGoodLeft &&
              center <= centerGoodRight;
    }

    const double tooFarThreshold = 0.46;
    const double tooCloseThreshold = 0.88;

    final bool tooFar =
        bodyHeightRatio < tooFarThreshold;

    final bool tooClose =
        bodyHeightRatio > tooCloseThreshold;

    const double shouldersTooSmallThreshold = 0.075;

    final bool shouldersTooSmall =
        shoulderWidthRatio <
            shouldersTooSmallThreshold;

    _wasCentered = centered;

    // =========================================================================
    // DISTANCE TAKES PRIORITY
    // =========================================================================

    if (tooFar || shouldersTooSmall) {
      _markNotReady();

      _setGuidance(
        'Move a little closer',
        Colors.orange,
      );

      return;
    }

    if (tooClose) {
      _markNotReady();

      _setGuidance(
        'Move a little farther back',
        Colors.orange,
      );

      return;
    }

    // =========================================================================
    // HORIZONTAL POSITION
    // =========================================================================

    if (!centered) {
      _markNotReady();

      if (center < centerGoodLeft) {
        _setGuidance(
          'Move slightly to the right',
          Colors.orange,
        );
      } else if (center > centerGoodRight) {
        _setGuidance(
          'Move slightly to the left',
          Colors.orange,
        );
      }

      return;
    }

    // =========================================================================
    // GOOD POSITION
    // =========================================================================

    _handleGoodPosition();
  }

  // ===========================================================================
  // STABLE GOOD POSITION
  // ===========================================================================

  void _handleGoodPosition() {
    final now = DateTime.now();

    _goodPositionSince ??= now;

    final elapsed =
    now.difference(_goodPositionSince!);

    if (elapsed < _requiredStableDuration) {
      _setGuidance(
        'Good position — stay still',
        Colors.green,
      );

      if (_isReady && mounted) {
        setState(() {
          _isReady = false;
        });
      }

      return;
    }

    if (!_isReady && mounted) {
      setState(() {
        _isReady = true;
      });
    }

    _setGuidance(
      'Perfect! Ready',
      Colors.green,
    );
  }

  // ===========================================================================
  // READY RESET
  // ===========================================================================

  void _markNotReady() {
    _goodPositionSince = null;

    if (_isReady && mounted) {
      setState(() {
        _isReady = false;
      });
    }
  }

  // ===========================================================================
  // STATUS
  // ===========================================================================

  void _setGuidance(
      String message,
      Color color,
      ) {
    if (!mounted) return;

    if (_positionMessage == message &&
        _statusColor == color) {
      return;
    }

    final now = DateTime.now();

    if (_lastGuidanceChange != null) {
      final elapsed =
      now.difference(_lastGuidanceChange!);

      if (elapsed < _minimumGuidanceDuration) {
        return;
      }
    }

    _lastGuidanceChange = now;

    setState(() {
      _positionMessage = message;
      _statusColor = color;
    });
  }

  // ===========================================================================
  // NO POSE
  // ===========================================================================

  void _handleNoPose() {
    _goodPositionSince = null;
    _lastGuidanceChange = null;

    _centerHistory.clear();
    _bodyHeightHistory.clear();
    _shoulderWidthHistory.clear();

    _wasCentered = false;

    if (!mounted) return;

    setState(() {
      _isPoseDetected = false;
      _isReady = false;
      _positionMessage =
      'Step into the camera view';
      _statusColor = Colors.orange;
    });
  }

  // ===========================================================================
  // INCOMPLETE POSE
  // ===========================================================================

  void _handleIncompletePose() {
    _goodPositionSince = null;

    if (!mounted) return;

    setState(() {
      _isReady = false;
      _positionMessage =
      'Make sure your whole body is visible';
      _statusColor = Colors.orange;
    });
  }

  // ===========================================================================
  // ML KIT IMAGE CONVERSION
  // ===========================================================================

  InputImage? _inputImageFromCameraImage(
      CameraImage image,
      ) {
    final controller = _cameraController;

    if (controller == null) {
      return null;
    }

    final camera =
        controller.description;

    final sensorOrientation =
        camera.sensorOrientation;

    InputImageRotation? rotation;

    if (Platform.isAndroid) {
      rotation = _rotationFromAndroid(
        camera,
        sensorOrientation,
      );
    } else if (Platform.isIOS) {
      rotation =
          InputImageRotationValue.fromRawValue(
            sensorOrientation,
          );
    }

    if (rotation == null) {
      return null;
    }

    final format =
    InputImageFormatValue.fromRawValue(
      image.format.raw,
    );

    if (format == null) {
      return null;
    }

    final bytes =
    _concatenatePlanes(image.planes);

    final metadata =
    InputImageMetadata(
      size: Size(
        image.width.toDouble(),
        image.height.toDouble(),
      ),
      rotation: rotation,
      format: format,
      bytesPerRow:
      image.planes.first.bytesPerRow,
    );

    return InputImage.fromBytes(
      bytes: bytes,
      metadata: metadata,
    );
  }

  Uint8List _concatenatePlanes(
      List<Plane> planes,
      ) {
    final WriteBuffer allBytes =
    WriteBuffer();

    for (final Plane plane in planes) {
      allBytes.putUint8List(
        plane.bytes,
      );
    }

    return allBytes
        .done()
        .buffer
        .asUint8List();
  }

  InputImageRotation? _rotationFromAndroid(
      CameraDescription camera,
      int sensorOrientation,
      ) {
    if (camera.lensDirection ==
        CameraLensDirection.front) {
      return InputImageRotationValue
          .fromRawValue(
        (sensorOrientation +
            _deviceOrientationDegrees()) %
            360,
      );
    }

    return InputImageRotationValue
        .fromRawValue(
      (sensorOrientation -
          _deviceOrientationDegrees() +
          360) %
          360,
    );
  }

  int _deviceOrientationDegrees() {
    final orientation =
        _cameraController
            ?.value
            .deviceOrientation;

    if (orientation ==
        DeviceOrientation.portraitUp) {
      return 0;
    }

    if (orientation ==
        DeviceOrientation.landscapeLeft) {
      return 90;
    }

    if (orientation ==
        DeviceOrientation.portraitDown) {
      return 180;
    }

    if (orientation ==
        DeviceOrientation.landscapeRight) {
      return 270;
    }

    return 0;
  }

  // ===========================================================================
  // UI
  // ===========================================================================

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text(
          'Camera Measurement',
          style: TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
      ),
      body: !_isCameraInitialized
          ? _buildLoading()
          : _capturedPhoto != null
          ? _buildCapturedPhoto()
          : _buildCameraView(),
    );
  }

  // ===========================================================================
  // LOADING
  // ===========================================================================

  Widget _buildLoading() {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          CircularProgressIndicator(
            color: Colors.white,
          ),
          SizedBox(height: 18),
          Text(
            'Starting camera...',
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // CAMERA VIEW
  // ===========================================================================

  Widget _buildCameraView() {
    final controller =
        _cameraController;

    if (controller == null ||
        !controller.value.isInitialized) {
      return _buildLoading();
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        CameraPreview(controller),

        IgnorePointer(
          child: CustomPaint(
            painter: _CameraGuidePainter(
              statusColor: _statusColor,
              isReady: _isReady,
            ),
          ),
        ),

        if (_isCountingDown)
          _buildCountdownOverlay(),

        SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 14),

              _buildCustomerInfo(),

              const Spacer(),

              if (!_isCountingDown)
                _buildPositionStatus(),

              const SizedBox(height: 20),

              if (!_isCountingDown)
                _buildBottomPanel(),
            ],
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // CUSTOMER INFORMATION
  // ===========================================================================

  Widget _buildCustomerInfo() {
    return Padding(
      padding:
      const EdgeInsets.symmetric(
        horizontal: 16,
      ),
      child: Container(
        padding:
        const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        decoration: BoxDecoration(
          color:
          Colors.black.withValues(
            alpha: 0.65,
          ),
          borderRadius:
          BorderRadius.circular(16),
          border: Border.all(
            color:
            Colors.white.withValues(
              alpha: 0.12,
            ),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration:
              BoxDecoration(
                color:
                Colors.white.withValues(
                  alpha: 0.12,
                ),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.person_rounded,
                color: Colors.white,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.customerName,
                    maxLines: 1,
                    overflow:
                    TextOverflow.ellipsis,
                    style:
                    const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight:
                      FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    widget.garmentName,
                    style: TextStyle(
                      color:
                      Colors.white
                          .withValues(
                        alpha: 0.75,
                      ),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // POSITION STATUS
  // ===========================================================================

  Widget _buildPositionStatus() {
    return AnimatedContainer(
      duration:
      const Duration(
        milliseconds: 250,
      ),
      margin:
      const EdgeInsets.symmetric(
        horizontal: 20,
      ),
      padding:
      const EdgeInsets.symmetric(
        horizontal: 18,
        vertical: 13,
      ),
      decoration: BoxDecoration(
        color:
        Colors.black.withValues(
          alpha: 0.72,
        ),
        borderRadius:
        BorderRadius.circular(30),
        border: Border.all(
          color:
          _statusColor.withValues(
            alpha: 0.8,
          ),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color:
            _statusColor.withValues(
              alpha: 0.15,
            ),
            blurRadius: 14,
            spreadRadius: 1,
          ),
        ],
      ),
      child: Row(
        mainAxisSize:
        MainAxisSize.min,
        children: [
          AnimatedContainer(
            duration:
            const Duration(
              milliseconds: 250,
            ),
            width: 12,
            height: 12,
            decoration:
            BoxDecoration(
              color: _statusColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              _positionMessage,
              textAlign:
              TextAlign.center,
              style:
              const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight:
                FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // BOTTOM PANEL
  // ===========================================================================

  Widget _buildBottomPanel() {
    return Container(
      width: double.infinity,
      padding:
      const EdgeInsets.fromLTRB(
        20,
        18,
        20,
        24,
      ),
      decoration: BoxDecoration(
        color:
        Colors.black.withValues(
          alpha: 0.78,
        ),
        borderRadius:
        const BorderRadius.vertical(
          top: Radius.circular(28),
        ),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Icon(
                _isPoseDetected
                    ? Icons
                    .accessibility_new_rounded
                    : Icons
                    .person_search_rounded,
                color: _statusColor,
                size: 22,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  _isPoseDetected
                      ? 'Body detected'
                      : 'Looking for your body...',
                  style:
                  const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    fontWeight:
                    FontWeight.w600,
                  ),
                ),
              ),
              if (_isReady)
                const Icon(
                  Icons
                      .check_circle_rounded,
                  color: Colors.green,
                  size: 24,
                ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            _isReady
                ? 'Hold still. We are ready to capture your front position.'
                : 'Keep your entire body inside the guide.',
            textAlign:
            TextAlign.center,
            style: TextStyle(
              color:
              Colors.white.withValues(
                alpha: 0.72,
              ),
              fontSize: 13,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 52,
            child: ElevatedButton(
              onPressed:
              _isReady &&
                  !_isCapturing
                  ? _startCapture
                  : null,
              style:
              ElevatedButton.styleFrom(
                backgroundColor:
                Colors.blueAccent,
                disabledBackgroundColor:
                Colors.white.withValues(
                  alpha: 0.12,
                ),
                foregroundColor:
                Colors.white,
                disabledForegroundColor:
                Colors.white.withValues(
                  alpha: 0.35,
                ),
                shape:
                RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(
                    16,
                  ),
                ),
              ),
              child: Text(
                _isReady
                    ? 'Capture Front Measurement'
                    : 'Position Yourself First',
                style:
                const TextStyle(
                  fontSize: 15,
                  fontWeight:
                  FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ===========================================================================
  // COUNTDOWN
  // ===========================================================================

  Widget _buildCountdownOverlay() {
    return Container(
      color:
      Colors.black.withValues(
        alpha: 0.22,
      ),
      child: Center(
        child: Column(
          mainAxisSize:
          MainAxisSize.min,
          children: [
            Container(
              width: 120,
              height: 120,
              decoration:
              BoxDecoration(
                color:
                Colors.black.withValues(
                  alpha: 0.72,
                ),
                shape: BoxShape.circle,
                border: Border.all(
                  color: Colors.white
                      .withValues(
                    alpha: 0.85,
                  ),
                  width: 3,
                ),
              ),
              child: Center(
                child: Text(
                  '$_countdown',
                  style:
                  const TextStyle(
                    color: Colors.white,
                    fontSize: 64,
                    fontWeight:
                    FontWeight.w800,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'Stay still',
              style:
              TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight:
                FontWeight.w800,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Capturing your front position',
              style:
              TextStyle(
                color: Colors.white
                    .withValues(
                  alpha: 0.82,
                ),
                fontSize: 15,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ===========================================================================
  // START CAPTURE
  // ===========================================================================

  Future<void> _startCapture() async {
    if (_isCapturing ||
        _isCountingDown ||
        !_isReady) {
      return;
    }

    final controller =
        _cameraController;

    if (controller == null ||
        !controller.value.isInitialized) {
      return;
    }

    setState(() {
      _isCountingDown = true;
      _countdown = 3;
    });

    // Give the customer a clear three-second preparation period.
    for (int number = 3; number >= 1; number--) {
      if (!mounted) return;

      setState(() {
        _countdown = number;
      });

      await Future.delayed(
        const Duration(seconds: 1),
      );
    }

    if (!mounted) return;

    await _captureFrontPhoto();
  }

  // ===========================================================================
  // CAPTURE FRONT PHOTO
  // ===========================================================================

  Future<void> _captureFrontPhoto() async {
    final controller =
        _cameraController;

    if (controller == null ||
        !controller.value.isInitialized ||
        _isCapturing) {
      return;
    }

    setState(() {
      _isCapturing = true;
    });

    try {
      // The camera plugin cannot take a picture while an image stream
      // is running, so stop the ML Kit stream first.
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();
      }

      // Allow the camera a moment to settle after stopping the stream.
      await Future.delayed(
        const Duration(
          milliseconds: 150,
        ),
      );

      final photo =
      await controller.takePicture();

      if (!mounted) return;

      setState(() {
        _capturedPhoto = photo;
        _isCountingDown = false;
        _isCapturing = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _isCountingDown = false;
        _isCapturing = false;
      });

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'We could not capture the photo. Please try again.',
          ),
          behavior:
          SnackBarBehavior.floating,
        ),
      );

      await _restartImageStream();
    }
  }

  // ===========================================================================
  // CAPTURED PHOTO
  // ===========================================================================

  Widget _buildCapturedPhoto() {
    final photo =
        _capturedPhoto;

    if (photo == null) {
      return _buildLoading();
    }

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned.fill(
          child: Image.file(
            File(photo.path),
            fit: BoxFit.cover,
          ),
        ),

        Positioned.fill(
          child: Container(
            decoration:
            BoxDecoration(
              gradient:
              LinearGradient(
                begin:
                Alignment.topCenter,
                end:
                Alignment.bottomCenter,
                colors: [
                  Colors.black.withValues(
                    alpha: 0.18,
                  ),
                  Colors.transparent,
                  Colors.black.withValues(
                    alpha: 0.72,
                  ),
                ],
                stops: const [
                  0.0,
                  0.48,
                  1.0,
                ],
              ),
            ),
          ),
        ),

        SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 14),

              Padding(
                padding:
                const EdgeInsets.symmetric(
                  horizontal: 16,
                ),
                child: Container(
                  padding:
                  const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration:
                  BoxDecoration(
                    color:
                    Colors.black.withValues(
                      alpha: 0.62,
                    ),
                    borderRadius:
                    BorderRadius.circular(
                      16,
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons
                            .check_circle_rounded,
                        color: Colors.green,
                        size: 26,
                      ),
                      const SizedBox(
                        width: 10,
                      ),
                      const Expanded(
                        child: Text(
                          'Front photo captured',
                          style:
                          TextStyle(
                            color:
                            Colors.white,
                            fontSize: 16,
                            fontWeight:
                            FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              const Spacer(),

              Container(
                width: double.infinity,
                padding:
                const EdgeInsets.fromLTRB(
                  20,
                  20,
                  20,
                  24,
                ),
                decoration:
                BoxDecoration(
                  color:
                  Colors.black.withValues(
                    alpha: 0.82,
                  ),
                  borderRadius:
                  const BorderRadius.vertical(
                    top: Radius.circular(28),
                  ),
                ),
                child: Column(
                  children: [
                    const Text(
                      'Check the photo',
                      style:
                      TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight:
                        FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Make sure the whole body is visible and the customer is standing naturally.',
                      textAlign:
                      TextAlign.center,
                      style:
                      TextStyle(
                        color: Colors.white
                            .withValues(
                          alpha: 0.72,
                        ),
                        fontSize: 13,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 20),

                    Row(
                      children: [
                        Expanded(
                          child:
                          OutlinedButton.icon(
                            onPressed:
                            _retakePhoto,
                            icon:
                            const Icon(
                              Icons
                                  .refresh_rounded,
                            ),
                            label:
                            const Text(
                              'Retake',
                            ),
                            style:
                            OutlinedButton
                                .styleFrom(
                              foregroundColor:
                              Colors.white,
                              side:
                              BorderSide(
                                color: Colors
                                    .white
                                    .withValues(
                                  alpha: 0.35,
                                ),
                              ),
                              minimumSize:
                              const Size(
                                0,
                                52,
                              ),
                              shape:
                              RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius
                                    .circular(
                                  16,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child:
                          ElevatedButton.icon(
                            onPressed:
                            _useCapturedPhoto,
                            icon:
                            const Icon(
                              Icons
                                  .check_rounded,
                            ),
                            label:
                            const Text(
                              'Use Photo',
                            ),
                            style:
                            ElevatedButton
                                .styleFrom(
                              backgroundColor:
                              Colors
                                  .blueAccent,
                              foregroundColor:
                              Colors.white,
                              minimumSize:
                              const Size(
                                0,
                                52,
                              ),
                              shape:
                              RoundedRectangleBorder(
                                borderRadius:
                                BorderRadius
                                    .circular(
                                  16,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ===========================================================================
  // RETAKE
  // ===========================================================================

  Future<void> _retakePhoto() async {
    if (!mounted) return;

    setState(() {
      _capturedPhoto = null;
      _isReady = false;
      _isCapturing = false;
      _isCountingDown = false;
      _goodPositionSince = null;
      _lastGuidanceChange = null;
      _wasCentered = false;

      _centerHistory.clear();
      _bodyHeightHistory.clear();
      _shoulderWidthHistory.clear();

      _positionMessage =
      'Position yourself inside the guide';
      _statusColor = Colors.orange;
    });

    await _restartImageStream();
  }

  // ===========================================================================
  // RESTART IMAGE STREAM
  // ===========================================================================

  Future<void> _restartImageStream() async {
    final controller =
        _cameraController;

    if (controller == null ||
        !controller.value.isInitialized) {
      return;
    }

    try {
      if (!controller.value.isStreamingImages) {
        await controller.startImageStream(
          _processCameraImage,
        );
      }
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _positionMessage =
        'Unable to restart camera detection';
        _statusColor = Colors.red;
      });
    }
  }

  // ===========================================================================
  // USE CAPTURED PHOTO
  // ===========================================================================

  void _useCapturedPhoto() {
    ScaffoldMessenger.of(context)
        .showSnackBar(
      const SnackBar(
        content: Text(
          'Front photo accepted. Measurement calculation comes next.',
        ),
        behavior:
        SnackBarBehavior.floating,
      ),
    );
  }

  // ===========================================================================
  // DISPOSE
  // ===========================================================================

  @override
  void dispose() {
    _cameraController?.dispose();
    _poseDetector.close();

    super.dispose();
  }
}

// =============================================================================
// CAMERA GUIDE PAINTER
// =============================================================================

class _CameraGuidePainter
    extends CustomPainter {
  final Color statusColor;
  final bool isReady;

  _CameraGuidePainter({
    required this.statusColor,
    required this.isReady,
  });

  @override
  void paint(
      Canvas canvas,
      Size size,
      ) {
    final double centerX =
        size.width / 2.0;

    final double guideWidth =
    math.min(
      size.width * 0.70,
      310.0,
    ).toDouble();

    final double guideHeight =
    math.min(
      size.height * 0.62,
      540.0,
    ).toDouble();

    final double left =
        centerX - guideWidth / 2.0;

    final double top =
        size.height * 0.17;

    final Rect rect =
    Rect.fromLTWH(
      left,
      top,
      guideWidth,
      guideHeight,
    );

    // =========================================================================
    // DARKEN AREA OUTSIDE GUIDE
    // =========================================================================

    final Paint overlayPaint =
    Paint()
      ..color =
      Colors.black.withValues(
        alpha: 0.20,
      );

    final Path outerPath =
    Path()
      ..addRect(
        Rect.fromLTWH(
          0,
          0,
          size.width,
          size.height,
        ),
      );

    final Path guidePath =
    Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          rect,
          const Radius.circular(28),
        ),
      );

    final Path combinedPath =
    Path.combine(
      PathOperation.difference,
      outerPath,
      guidePath,
    );

    canvas.drawPath(
      combinedPath,
      overlayPaint,
    );

    // =========================================================================
    // GUIDE BORDER
    // =========================================================================

    final Paint borderPaint =
    Paint()
      ..color =
      statusColor.withValues(
        alpha:
        isReady
            ? 0.95
            : 0.80,
      )
      ..style =
          PaintingStyle.stroke
      ..strokeWidth =
      isReady ? 4.0 : 3.0;

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        rect,
        const Radius.circular(28),
      ),
      borderPaint,
    );

    // =========================================================================
    // CORNER ACCENTS
    // =========================================================================

    final Paint cornerPaint =
    Paint()
      ..color = statusColor
      ..style =
          PaintingStyle.stroke
      ..strokeWidth = 5.0
      ..strokeCap =
          StrokeCap.round;

    const double cornerLength = 24.0;

    // Top-left
    canvas.drawLine(
      Offset(
        rect.left,
        rect.top + cornerLength,
      ),
      Offset(
        rect.left,
        rect.top,
      ),
      cornerPaint,
    );

    canvas.drawLine(
      Offset(
        rect.left,
        rect.top,
      ),
      Offset(
        rect.left + cornerLength,
        rect.top,
      ),
      cornerPaint,
    );

    // Top-right
    canvas.drawLine(
      Offset(
        rect.right - cornerLength,
        rect.top,
      ),
      Offset(
        rect.right,
        rect.top,
      ),
      cornerPaint,
    );

    canvas.drawLine(
      Offset(
        rect.right,
        rect.top,
      ),
      Offset(
        rect.right,
        rect.top + cornerLength,
      ),
      cornerPaint,
    );

    // Bottom-left
    canvas.drawLine(
      Offset(
        rect.left,
        rect.bottom - cornerLength,
      ),
      Offset(
        rect.left,
        rect.bottom,
      ),
      cornerPaint,
    );

    canvas.drawLine(
      Offset(
        rect.left,
        rect.bottom,
      ),
      Offset(
        rect.left + cornerLength,
        rect.bottom,
      ),
      cornerPaint,
    );

    // Bottom-right
    canvas.drawLine(
      Offset(
        rect.right - cornerLength,
        rect.bottom,
      ),
      Offset(
        rect.right,
        rect.bottom,
      ),
      cornerPaint,
    );

    canvas.drawLine(
      Offset(
        rect.right,
        rect.bottom - cornerLength,
      ),
      Offset(
        rect.right,
        rect.bottom,
      ),
      cornerPaint,
    );
  }

  @override
  bool shouldRepaint(
      covariant _CameraGuidePainter oldDelegate,
      ) {
    return oldDelegate.statusColor !=
        statusColor ||
        oldDelegate.isReady != isReady;
  }
}