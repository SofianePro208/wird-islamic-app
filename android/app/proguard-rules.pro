# Wird (وِرد) Android R8 / ProGuard keep rules

# Keep generic signatures & annotations required by Gson, Drift, and reflection-based plugins
-keepattributes Signature, *Annotation*, EnclosingMethod, InnerClasses
-keepattributes SourceFile, LineNumberTable

# Flutter embedding & plugins
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.embedding.** { *; }
-keep class com.wird.wird.** { *; }
-keep public class * extends android.appwidget.AppWidgetProvider { *; }
-keep public class * extends android.content.BroadcastReceiver { *; }
-keep public class * extends android.app.Service { *; }
-keep class com.wird.wird.FloatingAdhkarService { *; }
-keep class com.wird.wird.FloatingAdhkarReceiver { *; }
-keep class com.wird.wird.MosqueDndManager { *; }
-keep class com.wird.wird.MosqueDndReceiver { *; }
-keep class com.wird.wird.RecitationRecorderManager { *; }
-keep class com.wird.wird.ArabicTtsManager { *; }
-keep class com.wird.wird.WirdAyahWidgetProvider { *; }
-keep class com.wird.wird.WirdAdhkarWidgetProvider { *; }
-keep class com.wird.wird.WirdHijriWidgetProvider { *; }
-keep class com.wird.wird.WirdKhatmahWidgetProvider { *; }
-keep class android.widget.Chronometer { *; }

# audio_service & just_audio (background playback, media notifications, MediaButtonReceiver)
-keep class com.ryanheise.audioservice.** { *; }
-keep class com.ryanheise.just_audio.** { *; }
-keep class androidx.media.** { *; }
-keep class androidx.media3.** { *; }
-keep class com.google.android.exoplayer2.** { *; }
-dontwarn androidx.media3.**
-dontwarn com.google.android.exoplayer2.**

# flutter_local_notifications & Gson serialization (scheduled Adhan alarms & boot receiver)
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keep class com.google.gson.** { *; }
-keep class * extends com.google.gson.reflect.TypeToken
-keepclassmembers class * extends com.google.gson.reflect.TypeToken { *; }
-keep,allowobfuscation,allowshrinking interface retrofit2.Call

# SQLite / Drift / native FFI bindings
-keep class org.sqlite.** { *; }
-keep class org.sqlite.database.** { *; }
-keep class eu.simonbinder.drift.** { *; }
-keep class net.zetetic.** { *; }
-keep class com.sun.jna.** { *; }
-keepclasseswithmembernames,includedescriptorclasses class * {
    native <methods>;
}
-dontwarn org.sqlite.**
-dontwarn net.zetetic.**

# Location, compass, sensors, connectivity, biometrics, and sharing plugins
-keep class com.baseflow.geolocator.** { *; }
-keep class dev.rishav.true_compass.** { *; }
-keep class dev.fluttercommunity.plus.** { *; }
-keep class androidx.biometric.** { *; }
-keep class io.flutter.plugins.localauth.** { *; }
-dontwarn com.google.android.gms.**
-dontwarn javax.annotation.**
-dontwarn org.checkerframework.**

# Optional Play Core classes referenced by Flutter's unused deferred components embedding
-dontwarn com.google.android.play.core.splitcompat.SplitCompatApplication
-dontwarn com.google.android.play.core.splitinstall.SplitInstallException
-dontwarn com.google.android.play.core.splitinstall.SplitInstallManager
-dontwarn com.google.android.play.core.splitinstall.SplitInstallManagerFactory
-dontwarn com.google.android.play.core.splitinstall.SplitInstallRequest$Builder
-dontwarn com.google.android.play.core.splitinstall.SplitInstallRequest
-dontwarn com.google.android.play.core.splitinstall.SplitInstallSessionState
-dontwarn com.google.android.play.core.splitinstall.SplitInstallStateUpdatedListener
-dontwarn com.google.android.play.core.tasks.OnFailureListener
-dontwarn com.google.android.play.core.tasks.OnSuccessListener
-dontwarn com.google.android.play.core.tasks.Task
