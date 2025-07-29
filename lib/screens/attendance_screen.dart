import 'package:flutter/material.dart';
import 'package:camera/camera.dart';
import 'dart:io';
import 'dart:async';
import '../models/user_model.dart';
import '../models/attendance_model.dart';
import '../services/database_service.dart';
import '../services/face_recognition_service.dart';
// import '../utils/file_utils.dart';
import '../main.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  CameraController? _controller;
  bool _isInitialized = false;
  bool _isProcessing = false;
  bool _isScanning = false;

  Timer? _scanTimer;
  User? _lastRecognizedUser;
  DateTime? _lastAttendanceTime;

  // Attendance cooldown period (in minutes)
  static const int _attendanceCooldownMinutes = 5;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    try {
      if (cameras.isEmpty) {
        throw Exception('No cameras available');
      }

      // Use front camera if available, otherwise use first camera
      CameraDescription camera = cameras.first;
      for (final cam in cameras) {
        if (cam.lensDirection == CameraLensDirection.front) {
          camera = cam;
          break;
        }
      }

      _controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
      );

      await _controller!.initialize();

      if (mounted) {
        setState(() {
          _isInitialized = true;
        });
      }
    } catch (e) {
      print('Error initializing camera: $e');
      if (mounted) {
        _showSnackBar('Error initializing camera: $e', isError: true);
      }
    }
  }

  void _startScanning() {
    if (_isScanning) return;

    setState(() {
      _isScanning = true;
    });

    // Scan every 2 seconds
    _scanTimer = Timer.periodic(const Duration(seconds: 2), (timer) {
      if (!_isProcessing &&
          _controller != null &&
          _controller!.value.isInitialized) {
        _captureAndRecognize();
      }
    });
  }

  void _stopScanning() {
    _scanTimer?.cancel();
    setState(() {
      _isScanning = false;
    });
  }

  Future<void> _captureAndRecognize() async {
    if (_isProcessing ||
        _controller == null ||
        !_controller!.value.isInitialized) {
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    try {
      // Capture image
      final XFile image = await _controller!.takePicture();
      final File imageFile = File(image.path);

      // Find matching user
      final matchedUser =
          await FaceRecognitionService.instance.findMatchingUser(imageFile);

      if (matchedUser != null) {
        // Check if user already marked attendance recently
        if (_canMarkAttendance(matchedUser)) {
          await _markAttendance(matchedUser);
        } else {
          _showSnackBar(
            '${matchedUser.name} already marked attendance recently',
            isError: false,
          );
        }
      }

      // Clean up temporary image
      await imageFile.delete();
    } catch (e) {
      print('Error during face recognition: $e');
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  bool _canMarkAttendance(User user) {
    if (_lastRecognizedUser?.id != user.id) {
      return true;
    }

    if (_lastAttendanceTime == null) {
      return true;
    }

    final now = DateTime.now();
    final timeDifference = now.difference(_lastAttendanceTime!);
    return timeDifference.inMinutes >= _attendanceCooldownMinutes;
  }

  Future<void> _markAttendance(User user) async {
    try {
      // Calculate confidence score (simplified - in real app, this would come from face recognition)
      const confidenceScore =
          0.85; // This should come from the actual face matching

      final attendance = Attendance(
        userId: user.id!,
        timestamp: DateTime.now(),
        confidenceScore: confidenceScore,
      );

      await DatabaseService.instance.insertAttendance(attendance);

      setState(() {
        _lastRecognizedUser = user;
        _lastAttendanceTime = DateTime.now();
      });

      _showAttendanceSuccess(user);
    } catch (e) {
      print('Error marking attendance: $e');
      _showSnackBar('Error marking attendance: $e', isError: true);
    }
  }

  void _showAttendanceSuccess(User user) {
    _showSnackBar(
      'Attendance marked for ${user.name}',
      isError: false,
    );

    // Show success dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: const Icon(
          Icons.check_circle,
          color: Colors.green,
          size: 48,
        ),
        title: const Text('Attendance Marked'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Welcome, ${user.name}!',
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Time: ${_formatTime(DateTime.now())}',
              style: const TextStyle(fontSize: 16),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
            },
            child: const Text('OK'),
          ),
        ],
      ),
    );

    // Auto-close dialog after 3 seconds
    Timer(const Duration(seconds: 3), () {
      if (mounted) {
        Navigator.of(context).pop();
      }
    });
  }

  String _formatTime(DateTime dateTime) {
    return '${dateTime.hour.toString().padLeft(2, '0')}:'
        '${dateTime.minute.toString().padLeft(2, '0')}:'
        '${dateTime.second.toString().padLeft(2, '0')}';
  }

  void _showSnackBar(String message, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  void dispose() {
    _scanTimer?.cancel();
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mark Attendance'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
        actions: [
          if (_isScanning)
            IconButton(
              onPressed: _stopScanning,
              icon: const Icon(Icons.stop),
              tooltip: 'Stop Scanning',
            ),
        ],
      ),
      body: Column(
        children: [
          // Status Bar
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            color: _isScanning ? Colors.green.shade100 : Colors.grey.shade100,
            child: Row(
              children: [
                Icon(
                  _isScanning ? Icons.visibility : Icons.visibility_off,
                  color: _isScanning ? Colors.green : Colors.grey,
                ),
                const SizedBox(width: 8),
                Text(
                  _isScanning
                      ? 'Scanning for faces...'
                      : 'Face scanning stopped',
                  style: TextStyle(
                    color: _isScanning
                        ? Colors.green.shade700
                        : Colors.grey.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                if (_isProcessing) ...[
                  const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                  const SizedBox(width: 8),
                  const Text('Processing...'),
                ],
              ],
            ),
          ),

          // Camera Preview
          Expanded(
            child: _isInitialized && _controller != null
                ? SizedBox(
                    width: double.infinity,
                    child: CameraPreview(_controller!),
                  )
                : const Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(),
                        SizedBox(height: 16),
                        Text('Initializing camera...'),
                      ],
                    ),
                  ),
          ),

          // Instructions and Controls
          Container(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                // Instructions
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.blue.shade200),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Icon(Icons.info, color: Colors.blue.shade700),
                          const SizedBox(width: 8),
                          Text(
                            'Instructions',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: Colors.blue.shade700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '• Position your face in front of the camera\n'
                        '• Ensure good lighting\n'
                        '• Look directly at the camera\n'
                        '• Wait for automatic recognition',
                        style: TextStyle(fontSize: 14),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),

                // Control Buttons
                Row(
                  children: [
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _isInitialized && !_isScanning
                            ? _startScanning
                            : null,
                        icon: const Icon(Icons.play_arrow),
                        label: const Text('Start Scanning'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              Theme.of(context).colorScheme.primary,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _isScanning ? _stopScanning : null,
                        icon: const Icon(Icons.stop),
                        label: const Text('Stop Scanning'),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                        ),
                      ),
                    ),
                  ],
                ),

                // Last Recognition Info
                if (_lastRecognizedUser != null) ...[
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.check_circle, color: Colors.green.shade700),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Last attendance: ${_lastRecognizedUser!.name}',
                                style: TextStyle(
                                  fontWeight: FontWeight.w500,
                                  color: Colors.green.shade700,
                                ),
                              ),
                              if (_lastAttendanceTime != null)
                                Text(
                                  'Time: ${_formatTime(_lastAttendanceTime!)}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: Colors.green.shade600,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
