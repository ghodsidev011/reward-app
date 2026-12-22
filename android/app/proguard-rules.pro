# قواعد نگهداری کلاس‌های پلاگین‌ها برای R8.
-keep class com.it_nomads.fluttersecurestorage.** { *; }
-keep class io.flutter.plugins.imagepicker.** { *; }
-keep class io.flutter.plugins.urllauncher.** { *; }
-keep class io.flutter.plugin.** { *; }
-dontwarn io.flutter.embedding.**
-dontwarn org.jetbrains.annotations.**
