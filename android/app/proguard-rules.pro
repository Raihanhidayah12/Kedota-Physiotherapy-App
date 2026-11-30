# Flutter & application entrypoint
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class io.flutter.** { *; }
-keep class com.example.kedotaapp.MainActivity { *; }

# Keep annotation-driven serialization & Kotlin reflection metadata used by plugins
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod
-keep class kotlin.Metadata { *; }

# flutter_local_notifications / Gson scheduled notification serialization
-keep class com.dexterous.** { *; }
-keepclassmembers class com.dexterous.** { *; }

# Google Sign-In / Play Services / Biometrics
-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**
-dontwarn org.codehaus.mojo.animal_sniffer.**

# Flutter deferred-components optional Play Core classes (unused)
-dontwarn com.google.android.play.core.splitcompat.**
-dontwarn com.google.android.play.core.splitinstall.**
-dontwarn com.google.android.play.core.tasks.**

# Strip verbose/debug Android log calls in release builds
-assumenosideeffects class android.util.Log {
    public static int d(...);
    public static int v(...);
    public static int i(...);
}
