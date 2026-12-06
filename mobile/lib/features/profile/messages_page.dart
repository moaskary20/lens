import 'package:flutter/material.dart';
import 'package:lens/core/api/api_client.dart';
import 'package:lens/core/config.dart';
import 'package:lens/core/l10n/lens_localizations.dart';
import 'package:lens/core/models/home_data.dart';
import 'package:lens/core/session_store.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/core/widgets/lens_header_actions.dart';
import 'package:lens/features/home/vendor_chat_page.dart';
import 'package:lens/features/profile/profile_scaffold.dart';
import 'package:lens/features/shell/app_shell.dart';

class MessagesPage extends StatefulWidget {
  const MessagesPage({
    super.key,
    required this.home,
    this.api,
    this.embedded = false,
    this.onOpenMenu,
  });

  final HomeData home;
  final ApiClient? api;
  final bool embedded;
  final VoidCallback? onOpenMenu;

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  late final ApiClient _api;
  List<_Project> _items = [];
  bool _loading = false;

  bool get _live => LensConfig.useNetwork && !SessionStore.instance.isGuest;

  @override
  void initState() {
    super.initState();
    _api = widget.api ?? ApiClient();
    _load();
  }

  Future<void> _load() async {
    if (!_live) {
      setState(() {
        _items = const [];
        _loading = false;
      });
      return;
    }
    setState(() => _loading = true);
    try {
      final payload = await _api.getJson('/app/account/projects');
      if (!mounted) {
        return;
      }
      final items = (payload['projects'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => _Project.fromJson(Map<String, dynamic>.from(item)))
          .toList();
      setState(() {
        _items = items;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _items = const [];
          _loading = false;
        });
      }
    }
  }

  void _chat(_Project project) {
    final vendor = project.vendor;
    if (vendor == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            LensLocalizations.text(
              SessionStore.instance.isVendor
                  ? 'This project has no client yet.'
                  : 'This project has no vendor yet.',
            ),
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VendorChatPage(
          vendor: vendor,
          projectName: project.title,
          dateLabel: project.when,
          location: project.location,
          status: project.status,
          bookingId: project.id,
          clientId: SessionStore.instance.isVendor ? project.clientId : null,
          phone: project.phone,
          whatsapp: project.whatsapp,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ProfileScaffold(
      title: 'Messages',
      showBrand: true,
      embedded: widget.embedded,
      navIndex: AppShell.vendorMode ? 0 : AppShell.profileIndex,
      action: LensHeaderActions(
        home: widget.home,
        onOpenMenu: widget.onOpenMenu,
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          Text(
            LensLocalizations.text('Tap a project to open its in-app chat.'),
            style: TextStyle(color: Color(0xFF8E8B84)),
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Center(
              child: CircularProgressIndicator(color: LensColors.primary),
            ),
          if (!_loading && _items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Text(
                LensLocalizations.text(
                  SessionStore.instance.isVendor
                      ? 'No current projects yet. Incoming bookings will appear here.'
                      : 'No current projects yet. Book a creator first.',
                ),
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF8E8B84)),
              ),
            ),
          for (final item in _items) _projectTile(item),
        ],
      ),
    );
  }

  Widget _projectTile(_Project item) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: const Color(0xFF161412),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: () => _chat(item),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                const Icon(Icons.forum_outlined, color: LensColors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.vendor?.displayName ??
                            LensLocalizations.text(
                              SessionStore.instance.isVendor
                                  ? 'Client'
                                  : 'Creator',
                            ),
                        style: const TextStyle(
                          color: Color(0xFF8E8B84),
                          fontSize: 13,
                        ),
                      ),
                      if (item.when.isNotEmpty)
                        Text(
                          item.when,
                          style: const TextStyle(
                            color: Color(0xFF8E8B84),
                            fontSize: 12,
                          ),
                        ),
                    ],
                  ),
                ),
                Text(
                  LensLocalizations.text(item.status),
                  style: const TextStyle(
                    color: Color(0xFF7DCEA0),
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Project {
  const _Project({
    required this.id,
    required this.title,
    required this.when,
    required this.location,
    required this.status,
    required this.phone,
    required this.whatsapp,
    this.clientId,
    this.vendor,
  });

  factory _Project.fromJson(Map<String, dynamic> json) {
    final vendorJson = json['vendor'] is Map
        ? Map<String, dynamic>.from(json['vendor'] as Map)
        : null;
    return _Project(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse('${json['id']}') ?? 0,
      title: json['title']?.toString() ?? 'Session',
      when: json['when']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
      status: json['status_label']?.toString() ?? 'Confirmed',
      phone: json['phone']?.toString() ?? '',
      whatsapp: json['whatsapp']?.toString() ?? json['phone']?.toString() ?? '',
      clientId: json['client_id'] is int
          ? json['client_id'] as int
          : int.tryParse('${json['client_id']}'),
      vendor: vendorJson == null ? null : VendorCard.fromJson(vendorJson),
    );
  }

  final int id;
  final String title;
  final String when;
  final String location;
  final String status;
  final String phone;
  final String whatsapp;
  final int? clientId;
  final VendorCard? vendor;
}
