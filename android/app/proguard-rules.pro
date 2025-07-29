# Suppress warning (optional, already provided by AGP)
-dontwarn org.tensorflow.lite.gpu.GpuDelegateFactory$Options

# ✅ Required: Prevent R8 from removing the TensorFlow Lite GPU delegate classes
-keep class org.tensorflow.lite.gpu.GpuDelegate$Options { *; }
-keep class org.tensorflow.lite.gpu.GpuDelegateFactory { *; }
-keep class org.tensorflow.lite.gpu.GpuDelegateFactory$Options { *; }
-keep class org.tensorflow.lite.gpu.** { *; }
