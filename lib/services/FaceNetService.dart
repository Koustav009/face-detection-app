// import 'package:tflite_flutter/tflite_flutter.dart';
// import 'package:image/image.dart' as img;

// class FaceNetService {
//   late Interpreter _interpreter;

//   Future<void> loadModel() async {
//     _interpreter = await Interpreter.fromAsset('facenet.tflite');
//   }

//   List<double> getEmbedding(img.Image faceImage) {
//     // Resize image to 160x160
//     final resized = img.copyResize(faceImage, width: 160, height: 160);
//     final input = List.generate(
//         1,
//         (_) => List.generate(
//             160,
//             (i) => List.generate(
//                 160,
//                 (j) => List.generate(
//                         3, (k) => resized.getPixel(j, i) >> (16 - 8 * k) & 0xFF)
//                     .map((v) => (v - 128) / 128.0)
//                     .toList())));

//     var output = List.generate(1, (_) => List.filled(128, 0.0));
//     _interpreter.run(input, output);
//     return output[0];
//   }

//   double compare(List<double> emb1, List<double> emb2) {
//     double sum = 0.0;
//     for (int i = 0; i < emb1.length; i++) {
//       sum += (emb1[i] - emb2[i]) * (emb1[i] - emb2[i]);
//     }
//     return sum.sqrt();
//   }
// }
