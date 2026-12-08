# ── Flutter Core Rules ────────────────────────────────────────────────────────
-keep class io.flutter.app.** { *; }
-keep class io.flutter.plugin.** { *; }
-keep class io.flutter.util.** { *; }
-keep class io.flutter.view.** { *; }
-keep class io.flutter.** { *; }
-keep class io.flutter.plugins.** { *; }

# ── App Code (Keep Core Service & Managers Intact) ────────────────────────────
-keep class com.sikkithu.app.** { *; }
-keepclassmembers class com.sikkithu.app.** { *; }

# ── libadb-android (Keep All ADB Connection & Protocol Classes) ───────────────
-keep class io.github.muntashirakon.adb.** { *; }
-dontwarn io.github.muntashirakon.adb.**

# ── Conscrypt TLS Engine (Fixes R8 Missing Class Warnings for KitKat/Legacy) ───
-keep class org.conscrypt.** { *; }
-dontwarn org.conscrypt.**
-dontwarn com.android.org.conscrypt.**
-dontwarn org.apache.harmony.xnet.provider.jsse.**

# ── BouncyCastle Cryptographic Provider (Keep SPAKE2 & Key Generation) ─────────
-keep class org.bouncycastle.** { *; }
-dontwarn org.bouncycastle.**

# ── Google Play Core (Flutter Deferred Components) ───────────────────────────
-dontwarn com.google.android.play.core.**

# ── Razorpay Checkout SDK ─────────────────────────────────────────────────────
-keepclassmembers class * {
    @android.webkit.JavascriptInterface <methods>;
}
-keepattributes *Annotation*,Signature,InnerClasses,EnclosingMethod
-dontwarn com.razorpay.**
-keep class com.razorpay.** { *; }
-keepclassmembers class com.razorpay.** { *; }
-keep class com.razorpay.razorpay_flutter.** { *; }
-keepclassmembers class com.razorpay.razorpay_flutter.** { *; }
-optimizations !method/inlining/*
-keepclasseswithmembers class * {
    public void onPayment*(...);
}

# ── Google ML Kit Text Recognition (Keep ComponentRegistrars & OCR Pipeline) ─
-keep class * implements com.google.firebase.components.ComponentRegistrar { *; }
-keep class com.google.firebase.components.** { *; }
-keep class com.google.mlkit.** { *; }
-keepclassmembers class com.google.mlkit.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_text_common.** { *; }
-keep class com.google.android.gms.internal.mlkit_vision_text_bundled_common.** { *; }
-dontwarn com.google.mlkit.**
-dontwarn com.google.android.gms.internal.mlkit_vision_text_common.**
-dontwarn com.google.android.gms.internal.mlkit_vision_text_bundled_common.**

