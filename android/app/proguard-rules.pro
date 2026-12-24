# ONNX Runtime constructs tensor metadata through JNI by class and method
# name. Renaming these types aborts the process on the first wake-word frame.
-keep class ai.onnxruntime.** { *; }
