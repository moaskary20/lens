import 'package:flutter/material.dart';
import 'package:lens/core/models/home_data.dart';
import 'package:lens/core/notifications_store.dart';
import 'package:lens/core/session_store.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/features/bookings/bookings_page.dart';
import 'package:lens/features/profile/messages_page.dart';
import 'package:lens/features/profile/report_issue_page.dart';
import 'package:lens/features/profile/wallet_page.dart';
import 'package:lens/features/shell/app_shell.dart';

/// Opens the screen related to an in-app notification.
Future<void> openNoticeTarget(
  BuildContext context,
  HomeData home,
  AppNotice notice,
) async {
  await NotificationsStore.instance.markRead(notice);
  if (!context.mounted) {
    return;
  }

  final screen = notice.targetScreen;
  switch (screen) {
    case 'bookings':
      _openBookings(context, home);
      return;
    case 'messages':
      _openMessages(context, home);
      return;
    case 'wallet':
      _openWallet(context, home);
      return;
    case 'issues':
      _openIssues(context, notice);
      return;
    case 'home':
      _openHome(context);
      return;
    default:
      return;
  }
}

void _openBookings(BuildContext context, HomeData home) {
  if (AppShell.openBookingsTab != null) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    AppShell.showBookings();
    return;
  }
  Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (routeContext) => Scaffold(
        backgroundColor: LensColors.charcoal,
        body: BookingsPage(
          home: home,
          asRoute: true,
          onBack: () => Navigator.of(routeContext).pop(),
        ),
      ),
    ),
  );
}

void _openMessages(BuildContext context, HomeData home) {
  if (SessionStore.instance.isVendor && AppShell.selectTab != null) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    AppShell.openTab(context, AppShell.messagesIndex);
    return;
  }
  Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => MessagesPage(home: home)),
  );
}

void _openWallet(BuildContext context, HomeData home) {
  if (SessionStore.instance.isVendor && AppShell.selectTab != null) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    AppShell.openTab(context, AppShell.walletIndex);
    return;
  }
  openWallet(context, home);
}

void _openIssues(BuildContext context, AppNotice notice) {
  openReportIssue(
    context,
    issueId: notice.issueId,
    openTickets: true,
  );
}

void _openHome(BuildContext context) {
  if (AppShell.selectTab != null) {
    Navigator.of(context).popUntil((route) => route.isFirst);
    AppShell.openTab(context, 0);
  }
}
