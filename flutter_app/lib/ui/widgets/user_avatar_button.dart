import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../../state/auth_provider.dart';
import 'archys_profile_widgets.dart';

class UserAvatarButton extends ConsumerWidget {
  final double size;
  final VoidCallback onTap;

  const UserAvatarButton({
    super.key,
    this.size = 34,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authProvider);
    final user = auth.user;
    final ink = AppColors.inkOf(context);

    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ArchysUserAvatar(
            name: user?.name ?? 'Archys',
            picture: user?.picture ?? '',
            size: size,
          ),
          if (auth.isSyncing)
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                width: 12,
                height: 12,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  color: AppColors.cardOf(context),
                  shape: BoxShape.circle,
                ),
                child: CircularProgressIndicator(
                  strokeWidth: 1.8,
                  color: ink,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
