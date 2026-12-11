import 'dart:async';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:just_audio_background/just_audio_background.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'services/device_permissions_service.dart';
import 'state/auth_provider.dart';
import 'state/player_provider.dart';
import 'state/settings_provider.dart';
import 'ui/screens/auth_screen.dart';
import 'ui/screens/main_shell.dart';
import 'ui/screens/splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await JustAudioBackground.init(
    androidNotificationChannelId: 'com.lunarellys.music.channel.audio',
    androidNotificationChannelName: 'Archys Audio Playback',
    androidNotificationIcon: 'drawable/ic_stat_archys',
    androidNotificationOngoing: false,
    androidShowNotificationBadge: true,
    androidStopForegroundOnPause: false,
    androidNotificationClickStartsActivity: true,
    androidResumeOnClick: true,
    notificationColor: const Color(0xFF0A84FF),
  );

  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);

  final prefs = await SharedPreferences.getInstance();

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
      ],
      child: const ArchysApp(),
    ),
  );
}

class ArchysApp extends ConsumerStatefulWidget {
  const ArchysApp({super.key});

  @override
  ConsumerState<ArchysApp> createState() => _ArchysAppState();
}

class _ArchysAppState extends ConsumerState<ArchysApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final s = ref.read(settingsProvider);
      PaintingBinding.instance.imageCache.maximumSizeBytes =
          s.imageCacheLimitMb.clamp(64, 2048) * 1024 * 1024;
      final perms = ref.read(devicePermissionsProvider.notifier);
      unawaited(perms.setHighRefreshRate(s.highRefreshRate));
      unawaited(perms.setKeepScreenOn(s.keepScreenOn));
      unawaited(perms.setStopOnAppClose(s.stopOnAppClose));
    });
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(settingsProvider.select((s) => s.highRefreshRate), (_, next) {
      unawaited(
        ref.read(devicePermissionsProvider.notifier).setHighRefreshRate(next),
      );
    });
    ref.listen(settingsProvider.select((s) => s.keepScreenOn), (_, next) {
      unawaited(
        ref.read(devicePermissionsProvider.notifier).setKeepScreenOn(next),
      );
    });
    ref.listen(settingsProvider.select((s) => s.stopOnAppClose), (_, next) {
      unawaited(
        ref.read(devicePermissionsProvider.notifier).setStopOnAppClose(next),
      );
    });
    ref.listen(settingsProvider.select((s) => s.skipSilence), (_, next) {
      unawaited(ref.read(playerProvider.notifier).setSkipSilence(next));
    });
    ref.listen(settingsProvider.select((s) => s.imageCacheLimitMb), (_, nextMb) {
      PaintingBinding.instance.imageCache.maximumSizeBytes =
          nextMb.clamp(64, 2048) * 1024 * 1024;
    });

    final initialPromptSeen = ref.watch(
      authProvider.select((s) => s.initialPromptSeen),
    );
    final themePref = ref.watch(
      settingsProvider.select((s) => s.themePreference),
    );
    final dynamicAlbumColors = ref.watch(
      settingsProvider.select((s) => s.dynamicAlbumColors),
    );
    final iosAnimations = ref.watch(
      settingsProvider.select((s) => s.iosAnimationsEnabled),
    );
    final landscapeScale = ref.watch(
      settingsProvider.select((s) => s.landscapeScale),
    );
    final dynamicColor = ref.watch(playerProvider.select((s) => s.dynamicColor));
    final accent = dynamicAlbumColors ? dynamicColor : null;

    final themeMode = switch (themePref) {
      AppThemePreference.light => ThemeMode.light,
      AppThemePreference.dark => ThemeMode.dark,
      AppThemePreference.system => ThemeMode.system,
    };

    final isDarkActive = themeMode == ThemeMode.dark ||
        (themeMode == ThemeMode.system &&
            WidgetsBinding.instance.platformDispatcher.platformBrightness ==
                Brightness.dark);

    SystemChrome.setSystemUIOverlayStyle(
      SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness:
            isDarkActive ? Brightness.light : Brightness.dark,
        systemNavigationBarColor: Colors.transparent,
        systemNavigationBarIconBrightness:
            isDarkActive ? Brightness.light : Brightness.dark,
      ),
    );

    final pageTransitions = iosAnimations
        ? const PageTransitionsTheme(
            builders: {
              TargetPlatform.android: CupertinoPageTransitionsBuilder(),
              TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
              TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
            },
          )
        : const PageTransitionsTheme(
            builders: {
              TargetPlatform.android: FadeUpwardsPageTransitionsBuilder(),
              TargetPlatform.iOS: CupertinoPageTransitionsBuilder(),
              TargetPlatform.macOS: CupertinoPageTransitionsBuilder(),
            },
          );

    final lightTheme = AppTheme.lightTheme(dynamicSeed: accent).copyWith(
      pageTransitionsTheme: pageTransitions,
    );
    final darkTheme = AppTheme.darkTheme(dynamicSeed: accent).copyWith(
      pageTransitionsTheme: pageTransitions,
    );

    return MaterialApp(
      title: AppConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: lightTheme,
      darkTheme: darkTheme,
      themeMode: themeMode,
      scrollBehavior: iosAnimations
          ? const CupertinoScrollBehavior()
          : const MaterialScrollBehavior().copyWith(overscroll: false),
      builder: (context, child) {
        final mq = MediaQuery.of(context);
        final isLandscape = mq.size.width > mq.size.height;
        final minScale = landscapeScale && isLandscape ? 0.84 : 0.88;
        final maxScale = landscapeScale && isLandscape ? 0.96 : 1.14;
        return MediaQuery(
          data: mq.copyWith(
            textScaler: mq.textScaler.clamp(
              minScaleFactor: minScale,
              maxScaleFactor: maxScale,
            ),
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
      home: LaunchSplashGate(
        child: initialPromptSeen ? const MainShell() : const AuthScreen(),
      ),
    );
  }
}
