import 'package:flutter/material.dart';
import 'dart:io';
import '../widgets/camera_widget.dart';
import '../models/user_model.dart';
import '../services/database_service.dart';
import '../services/face_recognition_service.dart';
import '../utils/file_utils.dart';

class RegistrationScreen extends StatefulWidget {
  const RegistrationScreen({super.key});

  @override
  State<RegistrationScreen> createState() => _RegistrationScreenState();
}

class _RegistrationScreenState extends State<RegistrationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();

  File? _capturedImage;
  bool _isProcessing = false;
  bool _showCamera = false;

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  void _onImageCaptured(File imageFile) {
    setState(() {
      _capturedImage = imageFile;
      _showCamera = false;
    });
  }

  Future<void> _registerUser() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_capturedImage == null) {
      _showSnackBar('Please capture a face photo', isError: true);
      return;
    }

    setState(() {
      _isProcessing = true;
    });

    try {
      // Check if email already exists
      final existingUser = await DatabaseService.instance
          .getUserByEmail(_emailController.text.trim());
      if (existingUser != null) {
        _showSnackBar('Email already registered', isError: true);
        return;
      }

      // Extract face embedding
      final embedding = await FaceRecognitionService.instance
          .extractFaceEmbedding(_capturedImage!);
      if (embedding == null) {
        _showSnackBar('No face detected in the image. Please try again.',
            isError: true);
        return;
      }

      // Save image to app directory
      final savedImagePath = await FileUtils.saveImageToAppDirectory(
        _capturedImage!,
        'user_${_emailController.text.trim().replaceAll('@', '_').replaceAll('.', '_')}',
      );

      // Create user object
      final user = User(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        faceEmbedding:
            FaceRecognitionService.instance.embeddingToJson(embedding),
        imagePath: savedImagePath,
        createdAt: DateTime.now(),
      );

      // Save to database
      await DatabaseService.instance.insertUser(user);

      _showSnackBar('User registered successfully!', isError: false);

      // Clear form and go back
      _clearForm();
      Navigator.pop(context);
    } catch (e) {
      print('Error registering user: $e');
      _showSnackBar('Error registering user: $e', isError: true);
    } finally {
      setState(() {
        _isProcessing = false;
      });
    }
  }

  void _clearForm() {
    _nameController.clear();
    _emailController.clear();
    setState(() {
      _capturedImage = null;
      _showCamera = false;
    });
  }

  void _showSnackBar(String message, {required bool isError}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? Colors.red : Colors.green,
        duration: const Duration(seconds: 3),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Register New User'),
        backgroundColor: Theme.of(context).colorScheme.inversePrimary,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.info, color: Colors.blue.shade700),
                        const SizedBox(width: 8),
                        Text(
                          'Registration Instructions',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Colors.blue.shade700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      '1. Fill in your personal details\n'
                      '2. Capture a clear face photo\n'
                      '3. Ensure good lighting and face the camera directly\n'
                      '4. Complete registration',
                      style: TextStyle(fontSize: 14),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // Name Field
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Full Name',
                  prefixIcon: Icon(Icons.person),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter your full name';
                  }
                  if (value.trim().length < 2) {
                    return 'Name must be at least 2 characters';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 16),

              // Email Field
              TextFormField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email Address',
                  prefixIcon: Icon(Icons.email),
                  border: OutlineInputBorder(),
                ),
                validator: (value) {
                  if (value == null || value.trim().isEmpty) {
                    return 'Please enter your email address';
                  }
                  if (!RegExp(r'^[\w-\.]+@([\w-]+\.)+[\w-]{2,4}$')
                      .hasMatch(value.trim())) {
                    return 'Please enter a valid email address';
                  }
                  return null;
                },
              ),
              const SizedBox(height: 24),

              // Face Photo Section
              Text(
                'Face Photo',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
              ),
              const SizedBox(height: 8),

              if (_capturedImage != null) ...[
                // Show captured image
                Container(
                  width: double.infinity,
                  height: 300,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey[300]!),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.file(
                      _capturedImage!,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          setState(() {
                            _showCamera = true;
                          });
                        },
                        icon: const Icon(Icons.camera_alt),
                        label: const Text('Retake Photo'),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: _isProcessing ? null : _registerUser,
                        icon: _isProcessing
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.check),
                        label:
                            Text(_isProcessing ? 'Processing...' : 'Register'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor:
                              Theme.of(context).colorScheme.primary,
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ),
                  ],
                ),
              ] else if (_showCamera) ...[
                // Show camera widget
                CameraWidget(
                  onImageCaptured: _onImageCaptured,
                  buttonText: 'Capture Face Photo',
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton(
                    onPressed: () {
                      setState(() {
                        _showCamera = false;
                      });
                    },
                    child: const Text('Cancel'),
                  ),
                ),
              ] else ...[
                // Show capture button
                Container(
                  width: double.infinity,
                  height: 200,
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: Colors.grey[300]!, style: BorderStyle.solid),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.camera_alt,
                        size: 48,
                        color: Colors.grey[400],
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'No photo captured',
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 16,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      setState(() {
                        _showCamera = true;
                      });
                    },
                    icon: const Icon(Icons.camera_alt),
                    label: const Text('Capture Face Photo'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Theme.of(context).colorScheme.secondary,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
