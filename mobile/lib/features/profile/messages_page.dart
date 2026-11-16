import 'package:flutter/material.dart';
import 'package:lens/core/api/api_client.dart';
import 'package:lens/core/config.dart';
import 'package:lens/core/contact_launch.dart';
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
    this.embedded = false,
    this.onOpenMenu,
  });

  final HomeData home;
  final bool embedded;
  final VoidCallback? onOpenMenu;

  @override
  State<MessagesPage> createState() => _MessagesPageState();
}

class _MessagesPageState extends State<MessagesPage> {
  final _api = ApiClient();
  List<_Project> _items = [];
  int? _selected;
  bool _loading = false;

  bool get _live =>
      LensConfig.useNetwork && !SessionStore.instance.isGuest;

  _Project? get _current {
    if (_items.isEmpty) {
      return null;
    }
    return _items.cast<_Project?>().firstWhere((item) => item?.id == _selected, orElse: () => _items.first);
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_live) {
      setState(() {
        _items = const [];
        _selected = null;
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
        _selected = items.isEmpty ? null : items.first.id;
        _loading = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _items = const [];
          _selected = null;
          _loading = false;
        });
      }
    }
  }

  Future<void> _call(_Project project) async {
    if (project.phone.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No phone number from this booking yet.')),
        );
      }
      return;
    }
    final opened = await ContactLaunch.confirmAndCall(context, project.phone);
    if (opened == false && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not open the phone app.')),
      );
    }
  }

  Future<void> _whatsApp(_Project project) async {
    final number = project.whatsapp.isNotEmpty ? project.whatsapp : project.phone;
    if (number.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('No WhatsApp number from this booking yet.')),
        );
      }
      return;
    }
    final opened = await ContactLaunch.open(ContactLaunch.whatsapp(number));
    if (!opened && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('WhatsApp $number')));
    }
  }

  void _chat(_Project project) {
    final vendor = project.vendor;
    if (vendor == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            SessionStore.instance.isVendor
                ? 'This project has no client yet.'
                : 'This project has no vendor yet.',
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
    final project = _current;
    return ProfileScaffold(
      title: 'Messages',
      showBrand: true,
      embedded: widget.embedded,
      navIndex: AppShell.vendorMode ? 0 : AppShell.profileIndex,
      action: LensHeaderActions(home: widget.home, onOpenMenu: widget.onOpenMenu),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          const Text('Choose the current project, then call, WhatsApp, or open Chat in App.', style: TextStyle(color: Color(0xFF8E8B84))),
          const SizedBox(height: 16),
          if (_loading) const Center(child: CircularProgressIndicator(color: LensColors.primary)),
          if (!_loading && _items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 40),
              child: Text(
                SessionStore.instance.isVendor
                    ? 'No current projects yet. Incoming bookings will appear here.'
                    : 'No current projects yet. Book a creator first.',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFF8E8B84)),
              ),
            ),
          for (final item in _items) _projectTile(item),
          if (project != null) ...[
            const SizedBox(height: 18),
            _contact(project),
          ],
        ],
      ),
    );
  }

  Widget _projectTile(_Project item) {
    final selected = item.id == _selected;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: selected ? const Color(0xFF24140E) : const Color(0xFF161412),
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: () => setState(() => _selected = item.id),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(selected ? Icons.radio_button_checked : Icons.radio_button_off, color: selected ? LensColors.primary : const Color(0xFF8E8B84)),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.title, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 4),
                      Text(
                        item.vendor?.displayName ??
                            (SessionStore.instance.isVendor ? 'Client' : 'Creator'),
                        style: const TextStyle(color: Color(0xFF8E8B84), fontSize: 13),
                      ),
                      if (item.when.isNotEmpty) Text(item.when, style: const TextStyle(color: Color(0xFF8E8B84), fontSize: 12)),
                    ],
                  ),
                ),
                Text(item.status, style: const TextStyle(color: Color(0xFF7DCEA0), fontWeight: FontWeight.w700, fontSize: 12)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _contact(_Project project) {
    return Column(
      children: [
        _pill(Icons.call_outlined, 'Call Now', Colors.black, const Color(0xFF3A3A3E), () => _call(project)),
        const SizedBox(height: 10),
        _pill(Icons.chat_outlined, 'WhatsApp', const Color(0xFF128C7E), const Color(0xFF128C7E), () => _whatsApp(project)),
        const SizedBox(height: 10),
        _pill(Icons.forum_outlined, 'Chat in App', LensColors.primary, LensColors.primary, () => _chat(project)),
      ],
    );
  }

  Widget _pill(IconData icon, String label, Color fill, Color border, VoidCallback onTap) {
    return Material(
      color: fill,
      shape: StadiumBorder(side: BorderSide(color: border)),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: SizedBox(
          height: 52,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Text(label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800)),
            ],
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
    final vendorJson = json['vendor'] is Map ? Map<String, dynamic>.from(json['vendor'] as Map) : null;
    return _Project(
      id: json['id'] is int ? json['id'] as int : int.tryParse('${json['id']}') ?? 0,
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
