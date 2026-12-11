import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../state/auth_provider.dart';
import '../widgets/google_logo.dart';
import '../widgets/lunarellys_logo.dart';
import 'ytm_login_screen.dart';

/// Reusable "Masuk untuk lanjut" modal gate sheet matching reference screenshot.
Future<bool> showAuvalysAuthGateSheet(
  BuildContext context,
  WidgetRef ref,
) =>
    showArchysAuthGateSheet(context, ref);

Future<bool> showArchysAuthGateSheet(
  BuildContext context,
  WidgetRef ref,
) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    builder: (ctx) {
      final isDark = AppColors.isDark(ctx);
      final cardBg = isDark ? AppColors.darkSurface : Colors.white;
      final ink = AppColors.inkOf(ctx);
      final sub = AppColors.subOf(ctx);
      final border = AppColors.borderOf(ctx);
      final mutedBg = AppColors.pillOf(ctx);

      return Container(
        decoration: BoxDecoration(
          color: cardBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(30)),
        ),
        padding: EdgeInsets.fromLTRB(
          22,
          12,
          22,
          MediaQuery.of(ctx).padding.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: sub.withAlpha(80),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
            const SizedBox(height: 22),
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: const Color(0xFF111315),
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Center(
                child: ArchysHorizonLogo(
                  size: 32,
                  color: Colors.white,
                  accentColor: Colors.white,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Masuk untuk lanjut',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 21,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.45,
                color: ink,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Fitur ini perlu Akun ${AppConfig.appName}.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                color: sub,
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  backgroundColor: isDark ? AppColors.darkSurfaceMuted : Colors.white,
                  foregroundColor: ink,
                  side: BorderSide(color: border.withAlpha(85), width: 1.0),
                  shape: const StadiumBorder(),
                ),
                onPressed: () async {
                  final ok = await Navigator.of(ctx).push<bool>(
                    MaterialPageRoute<bool>(
                      builder: (_) => const YouTubeMusicLoginScreen(),
                    ),
                  );
                  if (ctx.mounted && ok == true) {
                    Navigator.of(ctx).pop(true);
                  }
                },
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const GoogleLogoIcon(size: 19),
                    const SizedBox(width: 10),
                    Text(
                      'Masuk dengan Google',
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: ink,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: mutedBg,
                  foregroundColor: ink,
                  shape: const StadiumBorder(),
                ),
                onPressed: () => Navigator.of(ctx).pop(false),
                child: Text(
                  'Batal',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: ink,
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
  );
  return result == true;
}

class AuthScreen extends ConsumerWidget {
  final bool allowBack;

  const AuthScreen({super.key, this.allowBack = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final isDark = AppColors.isDark(context);
    final ink = AppColors.inkOf(context);
    final sub = AppColors.subOf(context);
    final border = AppColors.borderOf(context);

    return Scaffold(
      backgroundColor: AppColors.bgOf(context),
      appBar: allowBack
          ? AppBar(
              backgroundColor: Colors.transparent,
              elevation: 0,
              leading: IconButton(
                icon: Icon(CupertinoIcons.chevron_back, color: ink),
                onPressed: () => Navigator.of(context).pop(),
              ),
            )
          : null,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(26, 20, 26, 24),
          child: Column(
            children: [
              const Spacer(flex: 3),
              ArchysHorizonLogo(
                size: 84,
                color: ink,
                accentColor: ink,
              ),
              const SizedBox(height: 22),
              Text(
                'Dengar sepuasnya.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.8,
                  color: ink,
                ),
              ),
              if (auth.error != null) ...[
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: AppColors.error.withAlpha(22),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.error.withAlpha(80)),
                  ),
                  child: Text(
                    auth.error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.error, fontSize: 13),
                  ),
                ),
              ],
              const Spacer(flex: 4),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    backgroundColor: isDark ? AppColors.darkSurface : Colors.white,
                    foregroundColor: ink,
                    side: BorderSide(color: border.withAlpha(90), width: 1.0),
                    shape: const StadiumBorder(),
                  ),
                  onPressed: auth.isAuthenticating
                      ? null
                      : () async {
                          final loggedIn = await Navigator.of(context).push<bool>(
                            MaterialPageRoute<bool>(
                              builder: (_) => const YouTubeMusicLoginScreen(),
                            ),
                          );
                          if (!context.mounted) return;
                          if (loggedIn == true && allowBack) {
                            Navigator.of(context).pop();
                          }
                        },
                  child: auth.isAuthenticating
                      ? CupertinoActivityIndicator(radius: 10, color: ink)
                      : Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const GoogleLogoIcon(size: 19),
                            const SizedBox(width: 10),
                            Text(
                              'Masuk dengan Google',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w600,
                                color: ink,
                              ),
                            ),
                          ],
                        ),
                ),
              ),
              const SizedBox(height: 12),
              TextButton(
                onPressed: auth.isAuthenticating
                    ? null
                    : () async {
                        await ref.read(authProvider.notifier).continueAsGuest();
                        if (context.mounted && allowBack) {
                          Navigator.of(context).pop();
                        }
                      },
                child: Text(
                  'Lewati',
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w600,
                    color: sub,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
