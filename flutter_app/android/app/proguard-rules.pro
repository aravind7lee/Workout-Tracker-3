# GRIND-X R8 / ProGuard release keep rules
# Flutter engine & plugins
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }
-dontwarn io.flutter.embedding.**
-keepclassmembers class * {
    @io.flutter.embedding.engine.plugins.lifecycle.HiddenLifecycleReference <fields>;
}

# Firebase Core & Messaging + Flutter Local Notifications
-keep class com.google.firebase.** { *; }
-keep class com.google.android.gms.** { *; }
-dontwarn com.google.firebase.**
-dontwarn com.google.android.gms.**
-keepattributes Signature
-keepattributes *Annotation*
-keepclassmembers class * {
    @com.google.gson.annotations.SerializedName <fields>;
}
-keepclassmembers class * extends java.lang.Enum {
    <fields>;
    public static **[] values();
    public static ** valueOf(java.lang.String);
}

# Flutter Local Notifications scheduled broadcast receivers
-keep class com.dexterous.** { *; }
-dontwarn com.dexterous.**

# Geolocator & Pedometer native channels
-keep class com.baseflow.geolocator.** { *; }
-keep class com.example.pedometer.** { *; }
-dontwarn com.google.android.play.core.**
