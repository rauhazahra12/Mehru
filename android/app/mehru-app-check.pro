# Preserve App Check component and provider registration across the release shrinker.
-keep class com.google.firebase.appcheck.** { *; }
-keep interface com.google.firebase.appcheck.** { *; }
-keep class io.flutter.plugins.firebase.appcheck.** { *; }
