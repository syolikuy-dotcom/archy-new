-allowaccessmodification
-repackageclasses 'archys.internal'

# Strip debug logging in release APKs
-assumenosideeffects class android.util.Log {
    public static boolean isLoggable(java.lang.String, int);
    public static int v(...);
    public static int i(...);
    public static int w(...);
    public static int d(...);
    public static int e(...);
}

# Preserve Android audio, deep-linking, widgets, and foreground services
-keep class com.ryanheise.audioservice.** { *; }
-keep class com.ryanheise.just_audio.** { *; }
-keep class androidx.media3.** { *; }
-keep class com.google.android.exoplayer2.** { *; }
-keep class com.llfbandit.app_links.** { *; }
-keep class com.lunarellys.music.ArchysWidget* { *; }
-keep class com.lunarellys.music.ArchysTaskMonitorService { *; }
-keep class com.lunarellys.music.LockScreenPlayerActivity { *; }
-keep class com.lunarellys.music.DynamicIslandOverlayController { *; }
-keep class android.media.AudioMixerAttributes { *; }

-dontwarn com.google.errorprone.annotations.**
-dontwarn javax.annotation.**
-dontwarn org.codehaus.mojo.animal_sniffer.**

