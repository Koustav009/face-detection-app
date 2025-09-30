import 'dart:developer';
import 'dart:io';
import 'dart:convert';
// import 'dart:typed_data';
// import 'package:flutter/services.dart';
import 'package:firebase_ml_model_downloader/firebase_ml_model_downloader.dart';
import 'package:tflite_flutter/tflite_flutter.dart';
import 'package:image/image.dart' as img;
import 'package:google_mlkit_face_detection/google_mlkit_face_detection.dart';
// import 'package:path_provider/path_provider.dart';
import '../models/user_model.dart';
import 'database_service.dart';

class FaceRecognitionService {
  static final FaceRecognitionService instance = FaceRecognitionService._init();

  FaceRecognitionService._init();

  late Interpreter _interpreter;
  bool _isInitialized = false;
  static const double _similarityThreshold = 0.6;

  Future<File> loadModel() async {
    final model = await FirebaseModelDownloader.instance.getModel(
      "blazeface-model", // The name you set in Firebase Console
      FirebaseModelDownloadType.latestModel, // always fetch latest
      FirebaseModelDownloadConditions(
        // androidRequireWifi: true,   // only download on WiFi
        // iosAllowCellularAccess: false,
        // iosAllowBackgroundDownloading: true,
        iosAllowsCellularAccess: true,
        iosAllowsBackgroundDownloading: true,
        androidWifiRequired: false,
        androidDeviceIdleRequired: true,
        androidChargingRequired: false,
      ),
    );

    // model.file is the local path to the .tflite file
    log('Model downloaded to: ${model.file.path}');
    return model.file;
  }

  Future<void> initialize() async {
    try {
      File model = await loadModel();
      _interpreter = Interpreter.fromFile(model);
      // _interpreter =
      //     await Interpreter.fromAsset('assets/models/facenet.tflite');

      _isInitialized = true;
      print('Face recognition initialized.');
    } catch (e) {
      print('Error initializing model: $e');
      _isInitialized = false;
    }
  }

  bool get isInitialized => _isInitialized;

  /// Extract face embedding
  Future<List<double>?> extractFaceEmbedding(File imageFile) async {
    if (!_isInitialized) {
      throw Exception('Face recognition not initialized');
    }

    try {
      final faceImage = await _detectAndCropFace(imageFile);
      print("step 1 done");
      if (faceImage == null) return null;

      final resized = img.copyResize(faceImage, width: 160, height: 160);
      final input = _imageToFloat32(resized);
      print("step 2 done");

      // Get the correct output shape dynamically from the interpreter
      final outputTensor = _interpreter.getOutputTensor(0);
      final outputShape = outputTensor.shape;
      final embeddingSize = outputShape.last;

      // Initialize output list dynamically
      var output =
          List.generate(outputShape[0], (_) => List.filled(embeddingSize, 0.0));

      _interpreter.run(input, output);
      return output[0];
    } catch (e) {
      print('Error extracting embedding: $e');
      return null;
    }
  }

  /// Detect face and crop
  Future<img.Image?> _detectAndCropFace(File imageFile) async {
    final bytes = await imageFile.readAsBytes();
    final originalImage = img.decodeImage(bytes);
    if (originalImage == null) return null;

    final inputImage = InputImage.fromFile(imageFile);
    final detector = FaceDetector(
      options: FaceDetectorOptions(performanceMode: FaceDetectorMode.accurate),
    );
    final faces = await detector.processImage(inputImage);

    if (faces.isEmpty) return null;
    final faceRect = faces.first.boundingBox;

    final cropped = img.copyCrop(
      originalImage,
      x: faceRect.left.toInt().clamp(0, originalImage.width - 1),
      y: faceRect.top.toInt().clamp(0, originalImage.height - 1),
      width: faceRect.width.toInt().clamp(1, originalImage.width),
      height: faceRect.height.toInt().clamp(1, originalImage.height),
    );
    return cropped;
  }

  /// Convert image to Float32 tensor input
  List<List<List<List<double>>>> _imageToFloat32(img.Image image) {
    final normalized = List.generate(
        1,
        (_) => List.generate(
            160,
            (y) => List.generate(160, (x) {
                  final pixel = image.getPixel(x, y);
                  final r = pixel.r / 128.0 - 1.0;
                  final g = pixel.g / 128.0 - 1.0;
                  final b = pixel.b / 128.0 - 1.0;
                  return [r, g, b];
                })));
    return normalized;
  }

  /// Compare embeddings
  double calculateSimilarity(List<double> emb1, List<double> emb2) {
    double sum = 0.0;
    for (int i = 0; i < emb1.length; i++) {
      sum += (emb1[i] - emb2[i]) * (emb1[i] - emb2[i]);
    }
    return 1 / (1 + sum); // similarity in [0,1]
  }

  /// Find best match user
  Future<User?> findMatchingUser(File imageFile) async {
    final inputEmbedding = await extractFaceEmbedding(imageFile);
    if (inputEmbedding == null) return null;

    final users = await DatabaseService.instance.getAllUsers();

    User? bestMatch;
    double bestScore = 0.0;

    for (final user in users) {
      try {
        final userEmbedding = List<double>.from(jsonDecode(user.faceEmbedding));
        final similarity = calculateSimilarity(inputEmbedding, userEmbedding);
        if (similarity > bestScore && similarity >= _similarityThreshold) {
          bestScore = similarity;
          bestMatch = user;
        }
      } catch (e) {
        print('Error comparing with user ${user.name}: $e');
      }
    }

    return bestMatch;
  }

  /// Check if 2 images are same person
  Future<bool> verifySamePerson(File image1, File image2) async {
    final emb1 = await extractFaceEmbedding(image1);
    final emb2 = await extractFaceEmbedding(image2);
    if (emb1 == null || emb2 == null) return false;

    final sim = calculateSimilarity(emb1, emb2);
    return sim >= _similarityThreshold;
  }

  /// Get similarity score between 2 files
  Future<double> getFaceSimilarity(File img1, File img2) async {
    final emb1 = await extractFaceEmbedding(img1);
    final emb2 = await extractFaceEmbedding(img2);
    if (emb1 == null || emb2 == null) return 0.0;

    return calculateSimilarity(emb1, emb2);
  }

  String embeddingToJson(List<double> emb) => jsonEncode(emb);
  List<double> embeddingFromJson(String json) =>
      List<double>.from(jsonDecode(json));
}
