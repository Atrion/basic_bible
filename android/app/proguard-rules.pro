# R8 rules for release builds (see android/app/build.gradle.kts).
#
# Flutter's own classes and the Android components named in the manifest are
# kept automatically. These cover what is reached only by reflection.

# Flutter's optional Play Store deferred-components support; this app does not
# use it, so R8 may not find these classes.
-dontwarn com.google.android.play.core.**

# flutter_local_notifications stores scheduled reminders as JSON (Gson) and
# reads the fields back by name, so the plugin's classes must keep their names.
-keep class com.dexterous.flutterlocalnotifications.** { *; }
-keepattributes Signature
-keepattributes *Annotation*
-dontwarn com.google.gson.**

# The Verse of the Day home-screen widget is started by the system from the
# manifest, but keep it by name so a renamed class can never break it.
-keep class ca.joshuamc.basic_bible.VerseOfDayWidgetProvider { *; }
