import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:camera/camera.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_mlkit_pose_detection/google_mlkit_pose_detection.dart';

import 'height_calibration_screen.dart';

class CameraMeasurementScreen extends StatefulWidget {
  final String customerId;
  final String customerName;
  final String gender;
  final String garmentName;

  const CameraMeasurementScreen({
    super.key,
    required this.customerId,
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

  bool _isCountingDown = false;
  bool _isCapturing = false;

  int _countdown = 3;

  XFile? _capturedPhoto;

  String _positionMessage =
      'Position yourself inside the guide';

  Color _statusColor = Colors.orange;

  final List<double> _centerHistory = [];
  final List<double> _bodyHeightHistory = [];
  final List<double> _shoulderWidthHistory = [];

  // Fewer frames means faster response to a good position.
  static const int _historyLength = 5;

  DateTime? _goodPositionSince;

  // The person only needs to remain reasonably stable
  // for a short moment before the capture button becomes active.
  static const Duration _requiredStableDuration =
  Duration(milliseconds: 800);

  bool _wasCentered = false;

  int _imageWidth = 0;
  int _imageHeight = 0;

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

  Future<void> _processCameraImage(
      CameraImage image,
      ) async {
    if (_isProcessingFrame ||
        !_isCameraInitialized ||
        _capturedPhoto != null ||
        _isCountingDown ||
        _isCapturing) {
      return;
    }

    _isProcessingFrame = true;

    _imageWidth = image.width;
    _imageHeight = image.height;

    try {
      final inputImage =
      _inputImageFromCameraImage(image);

      if (inputImage == null) {
        return;
      }

      final poses =
      await _poseDetector.processImage(inputImage);

      if (poses.isEmpty) {
        _handleNoPose();
        return;
      }

      _handlePose(poses.first);
    } catch (_) {
      // Ignore individual camera-frame errors.
    } finally {
      _isProcessingFrame = false;
    }
  }

  void _handlePose(Pose pose) {
    final nose =
    pose.landmarks[PoseLandmarkType.nose];

    final leftShoulder =
    pose.landmarks[
    PoseLandmarkType.leftShoulder];

    final rightShoulder =
    pose.landmarks[
    PoseLandmarkType.rightShoulder];

    final leftAnkle =
    pose.landmarks[
    PoseLandmarkType.leftAnkle];

    final rightAnkle =
    pose.landmarks[
    PoseLandmarkType.rightAnkle];

    if (nose == null ||
        leftShoulder == null ||
        rightShoulder == null ||
        leftAnkle == null ||
        rightAnkle == null) {
      _handleIncompletePose();
      return;
    }

    final shoulderCenterX =
        (leftShoulder.x + rightShoulder.x) /
            2.0;

    final ankleCenterX =
        (leftAnkle.x + rightAnkle.x) /
            2.0;

    final bodyCenterX =
        (shoulderCenterX + ankleCenterX) /
            2.0;

    final imageWidth =
    _imageWidth > 0
        ? _imageWidth.toDouble()
        : 1.0;

    final normalizedCenter =
        bodyCenterX / imageWidth;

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

    final shoulderWidth =
    (leftShoulder.x - rightShoulder.x).abs();

    final shoulderWidthRatio =
        shoulderWidth / imageWidth;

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

    final smoothCenter =
    _average(_centerHistory);

    final smoothBodyHeight =
    _average(_bodyHeightHistory);

    final smoothShoulderWidth =
    _average(_shoulderWidthHistory);

    if (!mounted) return;

    setState(() {
      _isPoseDetected = true;
    });

    _updatePositionGuidance(
      smoothCenter,
      smoothBodyHeight,
      smoothShoulderWidth,
    );
  }

  void _addSample(
      List<double> list,
      double value,
      ) {
    list.add(value);

    if (list.length > _historyLength) {
      list.removeAt(0);
    }
  }

  double _average(
      List<double> values,
      ) {
    if (values.isEmpty) {
      return 0.0;
    }

    double total = 0.0;

    for (final value in values) {
      total += value;
    }

    return total / values.length;
  }

  void _updatePositionGuidance(
      double center,
      double bodyHeightRatio,
      double shoulderWidthRatio,
      ) {
    // -------------------------------------------------------------------------
    // CENTERING
    //
    // Wider than before so normal human movement does not block capture.
    // -------------------------------------------------------------------------

    const double centerGoodLeft = 0.32;
    const double centerGoodRight = 0.68;

    // Once the person is accepted, allow even more movement
    // before declaring the position invalid.
    const double centerExitLeft = 0.28;
    const double centerExitRight = 0.72;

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

    // -------------------------------------------------------------------------
    // DISTANCE
    //
    // Wider range than before.
    // -------------------------------------------------------------------------

    const double tooFarThreshold = 0.40;
    const double tooCloseThreshold = 0.94;

    final bool tooFar =
        bodyHeightRatio < tooFarThreshold;

    final bool tooClose =
        bodyHeightRatio > tooCloseThreshold;

    // -------------------------------------------------------------------------
    // SHOULDERS
    //
    // The old 0.08 threshold was too sensitive.
    // -------------------------------------------------------------------------

    final bool shouldersTooSmall =
        shoulderWidthRatio < 0.055;

    _wasCentered = centered;

    // -------------------------------------------------------------------------
    // DISTANCE TAKES PRIORITY
    // -------------------------------------------------------------------------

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

    // -------------------------------------------------------------------------
    // HORIZONTAL POSITION
    // -------------------------------------------------------------------------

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

    // -------------------------------------------------------------------------
    // GOOD POSITION
    // -------------------------------------------------------------------------

    _handleGoodPosition();
  }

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

      if (_isReady) {
        setState(() {
          _isReady = false;
        });
      }

      return;
    }

    if (!_isReady) {
      setState(() {
        _isReady = true;
      });
    }

    _setGuidance(
      'Perfect! Ready',
      Colors.green,
    );
  }

  void _markNotReady() {
    _goodPositionSince = null;

    if (_isReady && mounted) {
      setState(() {
        _isReady = false;
      });
    }
  }

  void _setGuidance(
      String message,
      Color color,
      ) {
    if (!mounted) return;

    if (_positionMessage == message &&
        _statusColor == color) {
      return;
    }

    setState(() {
      _positionMessage = message;
      _statusColor = color;
    });
  }

  void _handleNoPose() {
    _goodPositionSince = null;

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

  void _handleIncompletePose() {
    _goodPositionSince = null;

    // Do not completely destroy the smoothing history here.
    // A temporary missed ankle/landmark should not immediately
    // make the user start positioning again.
    if (!mounted) return;

    setState(() {
      _isReady = false;
      _positionMessage =
      'Make sure your whole body is visible';
      _statusColor = Colors.orange;
    });
  }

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

    final metadata = InputImageMetadata(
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

    for (final plane in planes) {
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
    final deviceDegrees =
    _deviceOrientationDegrees();

    if (camera.lensDirection ==
        CameraLensDirection.front) {
      return InputImageRotationValue
          .fromRawValue(
        (sensorOrientation +
            deviceDegrees) %
            360,
      );
    }

    return InputImageRotationValue
        .fromRawValue(
      (sensorOrientation -
          deviceDegrees +
          360) %
          360,
    );
  }

  int _deviceOrientationDegrees() {
    final orientation =
        _cameraController
            ?.value
            .deviceOrientation;

    switch (orientation) {
      case DeviceOrientation.portraitUp:
        return 0;

      case DeviceOrientation.landscapeLeft:
        return 90;

      case DeviceOrientation.portraitDown:
        return 180;

      case DeviceOrientation.landscapeRight:
        return 270;

      default:
        return 0;
    }
  }

  // ===========================================================================
  // PHOTO CAPTURE
  // ===========================================================================

  Future<void> _onReadyPressed() async {
    if (!_isReady ||
        _isCountingDown ||
        _isCapturing) {
      return;
    }

    setState(() {
      _isCountingDown = true;
      _countdown = 3;
    });

    for (int value = 3; value >= 1; value--) {
      if (!mounted) return;

      setState(() {
        _countdown = value;
      });

      await Future<void>.delayed(
        const Duration(seconds: 1),
      );
    }

    if (!mounted) return;

    setState(() {
      _isCountingDown = false;
      _isCapturing = true;
    });

    await _captureFrontPhoto();
  }

  Future<void> _captureFrontPhoto() async {
    final controller =
        _cameraController;

    if (controller == null ||
        !controller.value.isInitialized) {
      if (mounted) {
        setState(() {
          _isCapturing = false;
        });
      }

      return;
    }

    try {
      if (controller.value.isStreamingImages) {
        await controller.stopImageStream();

        await Future<void>.delayed(
          const Duration(milliseconds: 150),
        );
      }

      final photo =
      await controller.takePicture();

      if (!mounted) return;

      setState(() {
        _capturedPhoto = photo;
        _isCapturing = false;
      });
    } catch (_) {
      if (!mounted) return;

      setState(() {
        _isCapturing = false;
      });

      ScaffoldMessenger.of(context)
          .showSnackBar(
        const SnackBar(
          content: Text(
            'We could not capture the photo. Please try again.',
          ),
        ),
      );

      await _restartImageStream();
    }
  }

  Future<void> _retakePhoto() async {
    if (!mounted) return;

    setState(() {
      _capturedPhoto = null;
      _isReady = false;
      _goodPositionSince = null;

      _centerHistory.clear();
      _bodyHeightHistory.clear();
      _shoulderWidthHistory.clear();

      _wasCentered = false;

      _positionMessage =
      'Position yourself inside the guide';

      _statusColor = Colors.orange;
    });

    await _restartImageStream();
  }

  Future<void> _restartImageStream() async {
    final controller =
        _cameraController;

    if (controller == null ||
        !controller.value.isInitialized) {
      return;
    }

    if (!controller.value.isStreamingImages) {
      await controller.startImageStream(
        _processCameraImage,
      );
    }
  }

  void _useCapturedPhoto() {
    final photo = _capturedPhoto;

    if (photo == null) {
      return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            HeightCalibrationScreen(
              customerId: widget.customerId,
              customerName:
              widget.customerName,
              gender: widget.gender,
              garmentName:
              widget.garmentName,
              capturedPhoto:
              File(photo.path),
            ),
      ),
    );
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
        centerTitle: true,
        title: const Text(
          'Camera Measurement',
          style: TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: !_isCameraInitialized
          ? _buildLoading()
          : _buildCameraView(),
    );
  }

  Widget _buildLoading() {
    return const Center(
      child: Column(
        mainAxisSize:
        MainAxisSize.min,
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
            painter:
            _CameraGuidePainter(
              statusColor:
              _statusColor,
              isReady: _isReady,
            ),
          ),
        ),

        SafeArea(
          child: Column(
            children: [
              const SizedBox(height: 14),
              _buildCustomerInfo(),
              const Spacer(),
              _buildPositionStatus(),
              const SizedBox(height: 20),
              _buildBottomPanel(),
            ],
          ),
        ),

        if (_isCountingDown)
          _buildCountdownOverlay(),

        if (_capturedPhoto != null)
          _buildCapturedPhotoOverlay(),
      ],
    );
  }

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
        decoration:
        BoxDecoration(
          color: Colors.black
              .withOpacity(0.65),
          borderRadius:
          BorderRadius.circular(16),
          border: Border.all(
            color: Colors.white
                .withOpacity(0.12),
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration:
              BoxDecoration(
                color: Colors.white
                    .withOpacity(0.12),
                shape:
                BoxShape.circle,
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
                CrossAxisAlignment
                    .start,
                children: [
                  Text(
                    widget.customerName,
                    maxLines: 1,
                    overflow:
                    TextOverflow
                        .ellipsis,
                    style:
                    const TextStyle(
                      color:
                      Colors.white,
                      fontSize: 16,
                      fontWeight:
                      FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    widget.garmentName,
                    style: TextStyle(
                      color: Colors
                          .white
                          .withOpacity(
                        0.75,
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
      decoration:
      BoxDecoration(
        color: Colors.black
            .withOpacity(0.72),
        borderRadius:
        BorderRadius.circular(30),
        border: Border.all(
          color: _statusColor
              .withOpacity(0.8),
          width: 1.5,
        ),
      ),
      child: Row(
        mainAxisSize:
        MainAxisSize.min,
        children: [
          Container(
            width: 12,
            height: 12,
            decoration:
            BoxDecoration(
              color: _statusColor,
              shape:
              BoxShape.circle,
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
      decoration:
      BoxDecoration(
        color: Colors.black
            .withOpacity(0.78),
        borderRadius:
        const BorderRadius
            .vertical(
          top:
          Radius.circular(28),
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
                color:
                _statusColor,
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
                ? 'Hold still. Your photo is ready to capture.'
                : 'Keep your entire body inside the guide.',
            textAlign:
            TextAlign.center,
            style: TextStyle(
              color: Colors.white
                  .withOpacity(0.72),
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
              _isReady
                  ? _onReadyPressed
                  : null,
              style:
              ElevatedButton.styleFrom(
                backgroundColor:
                Colors.blueAccent,
                disabledBackgroundColor:
                Colors.white
                    .withOpacity(
                  0.12,
                ),
                foregroundColor:
                Colors.white,
                disabledForegroundColor:
                Colors.white
                    .withOpacity(
                  0.35,
                ),
                shape:
                RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius
                      .circular(16),
                ),
              ),
              child: Text(
                _isReady
                    ? 'Capture Measurement Photo'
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

  Widget _buildCountdownOverlay() {
    return Positioned.fill(
      child: Container(
        color:
        Colors.black.withOpacity(
          0.30,
        ),
        child: Center(
          child: Container(
            width: 118,
            height: 118,
            decoration:
            BoxDecoration(
              color: Colors.black
                  .withOpacity(0.72),
              shape:
              BoxShape.circle,
              border: Border.all(
                color: Colors.white
                    .withOpacity(
                  0.85,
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
                  fontSize: 54,
                  fontWeight:
                  FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCapturedPhotoOverlay() {
    final photo =
        _capturedPhoto;

    if (photo == null) {
      return const SizedBox
          .shrink();
    }

    return Positioned.fill(
      child: Container(
        color: Colors.black,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding:
                const EdgeInsets
                    .fromLTRB(
                  20,
                  16,
                  20,
                  10,
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Front photo captured',
                        style:
                        TextStyle(
                          color:
                          Colors.white,
                          fontSize: 20,
                          fontWeight:
                          FontWeight
                              .w800,
                        ),
                      ),
                    ),
                    Container(
                      padding:
                      const EdgeInsets
                          .symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration:
                      BoxDecoration(
                        color: Colors
                            .green
                            .withOpacity(
                          0.16,
                        ),
                        borderRadius:
                        BorderRadius
                            .circular(
                          20,
                        ),
                        border:
                        Border.all(
                          color: Colors
                              .green
                              .withOpacity(
                            0.55,
                          ),
                        ),
                      ),
                      child:
                      const Text(
                        'Good',
                        style:
                        TextStyle(
                          color: Colors
                              .greenAccent,
                          fontSize: 12,
                          fontWeight:
                          FontWeight
                              .w700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Padding(
                  padding:
                  const EdgeInsets
                      .symmetric(
                    horizontal: 20,
                  ),
                  child: ClipRRect(
                    borderRadius:
                    BorderRadius
                        .circular(
                      24,
                    ),
                    child: Image.file(
                      File(photo.path),
                      width:
                      double.infinity,
                      fit:
                      BoxFit.contain,
                    ),
                  ),
                ),
              ),
              Padding(
                padding:
                const EdgeInsets
                    .fromLTRB(
                  20,
                  14,
                  20,
                  20,
                ),
                child: Column(
                  children: [
                    const Text(
                      'Review the photo. Make sure the whole body is visible before continuing.',
                      textAlign:
                      TextAlign.center,
                      style:
                      TextStyle(
                        color:
                        Colors.white70,
                        fontSize: 13,
                        height: 1.35,
                      ),
                    ),
                    const SizedBox(
                      height: 14,
                    ),
                    Row(
                      children: [
                        Expanded(
                          child:
                          OutlinedButton(
                            onPressed:
                            _retakePhoto,
                            style:
                            OutlinedButton
                                .styleFrom(
                              foregroundColor:
                              Colors.white,
                              side:
                              BorderSide(
                                color: Colors
                                    .white
                                    .withOpacity(
                                  0.30,
                                ),
                              ),
                              minimumSize:
                              const Size
                                  .fromHeight(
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
                            child:
                            const Text(
                              'Retake',
                              style:
                              TextStyle(
                                fontWeight:
                                FontWeight
                                    .w700,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(
                          width: 12,
                        ),
                        Expanded(
                          child:
                          ElevatedButton(
                            onPressed:
                            _useCapturedPhoto,
                            style:
                            ElevatedButton
                                .styleFrom(
                              backgroundColor:
                              Colors
                                  .blueAccent,
                              foregroundColor:
                              Colors.white,
                              minimumSize:
                              const Size
                                  .fromHeight(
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
                            child:
                            const Text(
                              'Use Photo',
                              style:
                              TextStyle(
                                fontWeight:
                                FontWeight
                                    .w800,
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
      ),
    );
  }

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
        centerX -
            guideWidth / 2.0;

    final double top =
        size.height * 0.17;

    final Rect rect =
    Rect.fromLTWH(
      left,
      top,
      guideWidth,
      guideHeight,
    );

    final Paint overlayPaint =
    Paint()
      ..color =
      Colors.black.withOpacity(
        0.20,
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
          const Radius.circular(
            28,
          ),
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

    final Paint borderPaint =
    Paint()
      ..color =
      statusColor.withOpacity(
        isReady ? 0.95 : 0.80,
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

    final Paint cornerPaint =
    Paint()
      ..color = statusColor
      ..style =
          PaintingStyle.stroke
      ..strokeWidth = 5.0
      ..strokeCap =
          StrokeCap.round;

    const double cornerLength =
    24.0;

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
      covariant _CameraGuidePainter
      oldDelegate,
      ) {
    return oldDelegate.statusColor !=
        statusColor ||
        oldDelegate.isReady != isReady;
  }
}