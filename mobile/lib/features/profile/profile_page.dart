import 'package:flutter/material.dart';
import 'package:lens/core/api/api_client.dart';
import 'package:lens/core/config.dart';
import 'package:lens/core/l10n/lens_localizations.dart';
import 'package:lens/core/models/home_data.dart';
import 'package:lens/core/session_store.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/core/widgets/brand_logo.dart';
import 'package:lens/core/widgets/lens_header_actions.dart';
import 'package:lens/core/widgets/photo_viewer.dart';
import 'package:lens/features/auth/auth_nav.dart';
import 'package:lens/features/auth/login_view.dart';
import 'package:lens/features/auth/role_choice_page.dart';
import 'package:lens/features/auth/user_register_page.dart';
import 'package:lens/features/auth/vendor_register_page.dart';
import 'package:lens/features/home/inbox.dart';
import 'package:lens/features/profile/addresses_page.dart';
import 'package:lens/features/profile/app_settings_page.dart';
import 'package:lens/features/profile/edit_profile_page.dart';
import 'package:lens/features/profile/messages_page.dart';
import 'package:lens/features/profile/payment_methods_page.dart';
import 'package:lens/features/profile/policies_page.dart';
import 'package:lens/features/profile/report_issue_page.dart';
import 'package:lens/features/profile/wallet_page.dart';
import 'package:lens/features/shell/app_shell.dart';
import 'package:lens/features/shell/placeholder_page.dart';

class ProfilePage extends StatefulWidget {
  const ProfilePage({
    super.key,
    required this.data,
    required this.bootstrap,
    this.onOpenBookings,
    this.onOpenMenu,
  });

  final HomeData data;
  final Map<String, dynamic> bootstrap;
  final VoidCallback? onOpenBookings;
  final VoidCallback? onOpenMenu;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  @override
  void initState() {
    super.initState();
    // Refresh Verification / Active from GET /app/account/profile.
    SessionStore.instance.refreshProfile();
  }

  HomeData get data => widget.data;
  Map<String, dynamic> get bootstrap => widget.bootstrap;
  VoidCallback? get onOpenBookings => widget.onOpenBookings;
  VoidCallback? get onOpenMenu => widget.onOpenMenu;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListenableBuilder(
        listenable: SessionStore.instance,
        builder: (context, _) {
          final signedIn = SessionStore.instance.account != null;
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 96),
            children: [
              _header(context),
              const SizedBox(height: 18),
              _identity(context),
              if (signedIn) ...[
                const SizedBox(height: 22),
                const _StatsRow(),
                const SizedBox(height: 16),
              ] else
                const SizedBox(height: 22),
              const _LanguagePicker(),
              const SizedBox(height: 18),
              _row(
                context,
                Icons.calendar_today_outlined,
                'My Bookings',
                onTap: () => _guard(context, () {
                  if (onOpenBookings != null) {
                    onOpenBookings!();
                    return;
                  }
                  _open(context, 'My Bookings');
                }),
              ),
              if (data.on('wallets'))
                _row(
                  context,
                  Icons.account_balance_wallet_outlined,
                  'Wallet',
                  onTap: () => _guard(context, () => openWallet(context, data)),
                ),
              if (data.on('favorites') && !SessionStore.instance.isVendor)
                _row(
                  context,
                  Icons.favorite_border_rounded,
                  'Saved Vendors',
                  onTap: () => openFavorites(context, data),
                ),
              _row(
                context,
                Icons.credit_card_outlined,
                'Payment Methods',
                onTap: () => _guard(
                  context,
                  () => _openPage(context, PaymentMethodsPage(home: data)),
                ),
              ),
              _row(
                context,
                Icons.location_on_outlined,
                'Addresses',
                onTap: () => _guard(
                  context,
                  () => _openPage(context, const AddressesPage()),
                ),
              ),
              if (data.on('notifications'))
                _row(
                  context,
                  Icons.notifications_none_rounded,
                  'Notifications',
                  onTap: () =>
                      _guard(context, () => openNotifications(context, data)),
                ),
              if (data.on('chat'))
                _row(
                  context,
                  Icons.chat_bubble_outline_rounded,
                  'Messages',
                  onTap: () => _guard(
                    context,
                    () => _openPage(context, MessagesPage(home: data)),
                  ),
                ),
              _row(
                context,
                Icons.settings_outlined,
                'App Settings',
                onTap: () => _openPage(context, AppSettingsPage(home: data)),
              ),
              _row(
                context,
                Icons.description_outlined,
                'Policies',
                onTap: () => _openPage(context, PoliciesPage(home: data)),
              ),
              if (data.on('issue_reports'))
                _row(
                  context,
                  Icons.help_outline_rounded,
                  'Report an Issue',
                  onTap: () => openReportIssue(context),
                ),
              if (signedIn)
                _row(
                  context,
                  Icons.logout_rounded,
                  'Log Out',
                  danger: true,
                  onTap: () => _logOut(context),
                )
              else
                _authButtons(context),
            ],
          );
        },
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Row(
      textDirection: TextDirection.ltr,
      children: [
        const Expanded(child: BrandHeader()),
        LensHeaderActions(home: data, onOpenMenu: onOpenMenu),
      ],
    );
  }

  Widget _identity(BuildContext context) {
    return ListenableBuilder(
      listenable: SessionStore.instance,
      builder: (context, _) {
        final account = SessionStore.instance.account;
        final name = account?.name ?? 'Guest';
        final email = account?.email ?? 'Sign in to manage bookings';
        return Row(
          children: [
            _avatar(context, account),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  _statusChip(account),
                  const SizedBox(height: 4),
                  Text(
                    email,
                    style: const TextStyle(
                      color: Color(0xFF8E8B84),
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            GestureDetector(
              onTap: () {
                if (account == null) {
                  _openLogin(context);
                  return;
                }
                _openPage(context, EditProfilePage(home: data));
              },
              child: Row(
                children: [
                  Text(
                    account == null ? 'Sign in' : 'Edit Profile',
                    style: const TextStyle(
                      color: LensColors.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(width: 2),
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: LensColors.primary,
                    size: 18,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _statusChip(SessionAccount? account) {
    // Vendors: staff Verification. Clients (or guests): Active / Inactive.
    final status = _profileStatus(account);
    return Container(
      key: Key(status.key),
      padding: const EdgeInsets.fromLTRB(8, 4, 10, 4),
      decoration: BoxDecoration(
        color: status.color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(99),
        border: Border.all(color: status.color.withValues(alpha: 0.45)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: status.color,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            LensLocalizations.text(status.label),
            style: TextStyle(
              color: status.color,
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  ({String key, String label, Color color}) _profileStatus(
    SessionAccount? account,
  ) {
    if (account == null) {
      return (
        key: 'profile-status-guest',
        label: 'Not signed in',
        color: const Color(0xFFF79646),
      );
    }
    if (account.isVendor) {
      return switch (account.verificationStatus) {
        'verified' => (
          key: 'profile-status-verified',
          label: 'Verified',
          color: LensColors.success,
        ),
        'vendor_edit' => (
          key: 'profile-status-vendor-edit',
          label: 'Edits under review',
          color: const Color(0xFFF79646),
        ),
        'rejected' => (
          key: 'profile-status-rejected',
          label: 'Rejected',
          color: const Color(0xFFFF4D4F),
        ),
        _ => (
          key: 'profile-status-pending',
          label: 'Pending',
          color: const Color(0xFFF79646),
        ),
      };
    }
    return account.isActive
        ? (
            key: 'profile-status-active',
            label: 'Active',
            color: LensColors.success,
          )
        : (
            key: 'profile-status-inactive',
            label: 'Inactive',
            color: const Color(0xFFFF4D4F),
          );
  }

  Widget _avatar(BuildContext context, SessionAccount? account) {
    final url = account?.avatarUrl;
    final hasPhoto = url != null && url.isNotEmpty && LensConfig.useNetwork;
    final avatar = CircleAvatar(
      radius: 32,
      backgroundColor: LensColors.graphite,
      backgroundImage: hasPhoto ? NetworkImage(url) : null,
      child: hasPhoto
          ? null
          : Text(
              account?.initials ?? 'G',
              style: const TextStyle(
                color: LensColors.cream,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
    );
    if (!hasPhoto) {
      return avatar;
    }
    return GestureDetector(
      onTap: () => openPhotoViewer(
        context,
        image: NetworkImage(url),
        title: account?.name ?? '',
      ),
      child: avatar,
    );
  }

  Widget _authButtons(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        children: [
          Expanded(
            child: _authButton(
              label: 'Log In',
              icon: Icons.login_rounded,
              onTap: () => _openLogin(context),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: _authButton(
              label: 'Register',
              icon: Icons.person_add_alt_1_rounded,
              onTap: () => _openRegister(context),
            ),
          ),
        ],
      ),
    );
  }

  Widget _authButton({
    required String label,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return SizedBox(
      height: 52,
      child: FilledButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: 18),
        label: Text(
          LensLocalizations.text(label),
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
        ),
        style: FilledButton.styleFrom(
          backgroundColor: LensColors.primary,
          foregroundColor: Colors.white,
          elevation: 0,
          shape: const StadiumBorder(),
        ),
      ),
    );
  }

  Widget _row(
    BuildContext context,
    IconData icon,
    String title, {
    bool danger = false,
    VoidCallback? onTap,
  }) {
    final color = danger ? const Color(0xFFFF4D4F) : Colors.white;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: const Color(0xFF161412),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap ?? () => _open(context, title),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
            child: Row(
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    LensLocalizations.text(title),
                    style: TextStyle(
                      color: color,
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: danger ? color : const Color(0xFF8E8B84),
                  size: 22,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _guard(BuildContext context, VoidCallback action) async {
    if (SessionStore.instance.isGuest) {
      await _openLogin(context);
    }
    if (!context.mounted || SessionStore.instance.isGuest) {
      return;
    }
    action();
  }

  Future<void> _openLogin(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => _AuthScreen(
          child: LoginView(
            bootstrap: bootstrap,
            onSuccess: () => Navigator.of(routeContext).pop(),
            onGuest: () => AppShell.openTab(routeContext, 0),
          ),
        ),
      ),
    );
  }

  Future<void> _openRegister(BuildContext context) async {
    final role = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(builder: (_) => const RoleChoicePage()),
    );
    if (!context.mounted || role == null) {
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (routeContext) => role == 'vendor'
            ? VendorRegisterPage(
                bootstrap: bootstrap,
                onSuccess: () => Navigator.of(routeContext).pop(),
              )
            : UserRegisterPage(
                bootstrap: bootstrap,
                onSuccess: () => Navigator.of(routeContext).pop(),
              ),
      ),
    );
  }

  void _open(BuildContext context, String title) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => PlaceholderPage(title: title)),
    );
  }

  void _openPage(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
  }

  Future<void> _logOut(BuildContext context) async {
    final shouldLogOut = await showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF191A1F),
        title: const Text(
          'Log out?',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800),
        ),
        content: const Text(
          'Are you sure you want to sign out of your account?',
          style: TextStyle(color: Color(0xFFC9C4BB)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            style: FilledButton.styleFrom(backgroundColor: LensColors.primary),
            child: const Text('Log Out'),
          ),
        ],
      ),
    );
    if (!context.mounted || shouldLogOut != true) {
      return;
    }
    await SessionStore.instance.signOut();
    if (!context.mounted) {
      return;
    }
    AuthNav.openLogin(context, bootstrap: bootstrap, clearStack: true);
  }
}

class _AuthScreen extends StatelessWidget {
  const _AuthScreen({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LensColors.charcoal,
      body: Stack(
        children: [
          child,
          SafeArea(
            child: IconButton(
              tooltip: 'Back',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(
                Icons.chevron_left_rounded,
                color: Colors.white,
                size: 30,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LanguagePicker extends StatelessWidget {
  const _LanguagePicker();

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: SessionStore.instance,
      builder: (context, _) {
        final locale = SessionStore.instance.locale;
        return Container(
          padding: const EdgeInsets.fromLTRB(16, 14, 14, 14),
          decoration: BoxDecoration(
            color: const Color(0xFF161412),
            borderRadius: BorderRadius.circular(16),
          ),
          child: Row(
            children: [
              const Icon(Icons.translate_rounded, color: LensColors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  LensLocalizations.text('Language'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              _chip(id: 'en', label: 'English', selected: locale == 'en'),
              const SizedBox(width: 8),
              _chip(id: 'ar', label: 'Arabic', selected: locale == 'ar'),
            ],
          ),
        );
      },
    );
  }

  Widget _chip({
    required String id,
    required String label,
    required bool selected,
  }) {
    return GestureDetector(
      onTap: () => SessionStore.instance.setLocale(id),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? LensColors.primary : const Color(0xFF24140E),
          borderRadius: BorderRadius.circular(99),
          border: Border.all(
            color: selected ? LensColors.primary : const Color(0xFF2A2A2E),
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? Colors.white : const Color(0xFFD0CBC3),
            fontWeight: FontWeight.w800,
            fontSize: 12.5,
          ),
        ),
      ),
    );
  }
}

class _StatsRow extends StatefulWidget {
  const _StatsRow();

  @override
  State<_StatsRow> createState() => _StatsRowState();
}

class _StatsRowState extends State<_StatsRow> {
  int _upcoming = 0;
  int _completed = 0;
  int _canceled = 0;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    SessionStore.instance.addListener(_onSession);
    _load();
  }

  @override
  void dispose() {
    SessionStore.instance.removeListener(_onSession);
    super.dispose();
  }

  void _onSession() {
    if (!mounted) {
      return;
    }
    _load();
  }

  Future<void> _load() async {
    final session = SessionStore.instance;
    if (session.isGuest) {
      setState(() {
        _upcoming = 0;
        _completed = 0;
        _canceled = 0;
        _loading = false;
      });
      return;
    }

    setState(() => _loading = true);

    if (!LensConfig.useNetwork) {
      if (!mounted) {
        return;
      }
      setState(() {
        _upcoming = 0;
        _completed = 0;
        _canceled = 0;
        _loading = false;
      });
      return;
    }

    try {
      final payload = await ApiClient().getJson('/app/bookings');
      final summary = payload['summary'];
      var upcoming = 0;
      var completed = 0;
      var canceled = 0;
      if (summary is Map) {
        upcoming = (summary['upcoming'] as num?)?.toInt() ?? 0;
        completed = (summary['completed'] as num?)?.toInt() ?? 0;
        canceled = (summary['canceled'] as num?)?.toInt() ?? 0;
      } else {
        for (final item
            in (payload['bookings'] as List<dynamic>? ?? const [])) {
          if (item is! Map) {
            continue;
          }
          switch (item['group']?.toString()) {
            case 'completed':
              completed += 1;
            case 'canceled':
              canceled += 1;
            default:
              upcoming += 1;
          }
        }
      }
      if (!mounted) {
        return;
      }
      setState(() {
        _upcoming = upcoming;
        _completed = completed;
        _canceled = canceled;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) {
        return;
      }
      setState(() {
        _upcoming = 0;
        _completed = 0;
        _canceled = 0;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (SessionStore.instance.isGuest) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(
        children: [
          _Stat(value: _loading ? '…' : '$_upcoming', label: 'Upcoming'),
          const _Divider(),
          _Stat(value: _loading ? '…' : '$_completed', label: 'Completed'),
          const _Divider(),
          _Stat(value: _loading ? '…' : '$_canceled', label: 'Canceled'),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            LensLocalizations.text(label),
            style: const TextStyle(color: Color(0xFF8E8B84), fontSize: 12.5),
          ),
        ],
      ),
    );
  }
}

class _Divider extends StatelessWidget {
  const _Divider();

  @override
  Widget build(BuildContext context) {
    return Container(width: 1, height: 36, color: const Color(0xFF2A2A2E));
  }
}
