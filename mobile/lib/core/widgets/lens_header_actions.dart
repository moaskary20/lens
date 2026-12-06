import 'package:flutter/material.dart';
import 'package:lens/core/favorites_store.dart';
import 'package:lens/core/l10n/lens_localizations.dart';
import 'package:lens/core/models/home_data.dart';
import 'package:lens/core/notifications_store.dart';
import 'package:lens/core/session_store.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/core/widgets/support_header_button.dart';
import 'package:lens/features/home/inbox.dart';

/// Top-right actions matching Home: notifications, favorites, menu.
class LensHeaderActions extends StatelessWidget {
  const LensHeaderActions({
    super.key,
    required this.home,
    this.onOpenMenu,
    this.before,
  });

  final HomeData home;
  final VoidCallback? onOpenMenu;
  final List<Widget>? before;

  @override
  Widget build(BuildContext context) {
    return Row(
      textDirection: TextDirection.ltr,
      mainAxisSize: MainAxisSize.min,
      children: [
        ...?before,
        const SupportHeaderButton(),
        if (home.on('notifications'))
          ListenableBuilder(
            listenable: Listenable.merge([
              SessionStore.instance,
              NotificationsStore.instance,
            ]),
            builder: (context, _) => LensHeaderIcon(
              icon: Icons.notifications_none_rounded,
              tooltip: LensLocalizations.text('Notifications'),
              onPressed: () => openNotifications(context, home),
              badge: NotificationsStore.instance.unread,
            ),
          ),
        ListenableBuilder(
          listenable: Listenable.merge([
            SessionStore.instance,
            FavoritesStore.instance,
          ]),
          builder: (context, _) {
            // Saved vendors / favorites are a client feature only.
            if (SessionStore.instance.isVendor) {
              return const SizedBox.shrink();
            }
            return LensHeaderIcon(
              icon: FavoritesStore.instance.count > 0
                  ? Icons.favorite_rounded
                  : Icons.favorite_border_rounded,
              tooltip: LensLocalizations.text('Favorites'),
              onPressed: () => openFavorites(context, home),
              badge: FavoritesStore.instance.count,
            );
          },
        ),
        if (onOpenMenu != null)
          LensHeaderIcon(
            icon: Icons.menu_rounded,
            tooltip: LensLocalizations.text('Menu'),
            onPressed: onOpenMenu!,
          ),
      ],
    );
  }
}

class LensHeaderIcon extends StatelessWidget {
  const LensHeaderIcon({
    super.key,
    required this.icon,
    required this.onPressed,
    this.badge = 0,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback? onPressed;
  final int badge;
  final String? tooltip;

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        IconButton(
          tooltip: tooltip,
          onPressed: onPressed,
          visualDensity: VisualDensity.compact,
          icon: Icon(icon, color: LensColors.cream, size: 26),
        ),
        if (badge > 0)
          Positioned(
            right: 6,
            top: 6,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1),
                decoration: BoxDecoration(
                  color: LensColors.primary,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  badge > 99 ? '99+' : '$badge',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
