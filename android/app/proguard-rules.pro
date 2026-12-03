# Release builds are shrunk by R8. Without these rules R8 removes classes that
# are only created by reflection, and the app crashes at launch.

# Room databases (WorkManager's WorkDatabase, used by plugins) are created
# from their generated *_Impl class by reflection.
-keep class * extends androidx.room.RoomDatabase { <init>(); }
-keep class androidx.work.impl.** { *; }

# Plugins called through JNI by method name (shared_preferences 2.5+).
-keep class io.flutter.plugins.** { *; }
-keep class com.github.dart_lang.jni.** { *; }

# TensorFlow Lite (on-device letter-shape model).
-keep class org.tensorflow.lite.** { *; }
-dontwarn org.tensorflow.lite.**
