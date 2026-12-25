import 'package:flutter/material.dart';
import 'package:lens/core/api/api_client.dart';
import 'package:lens/core/booked_vendors_store.dart';
import 'package:lens/core/config.dart';
import 'package:lens/core/l10n/lens_localizations.dart';
import 'package:lens/core/contact_launch.dart';
import 'package:lens/core/models/home_data.dart';
import 'package:lens/core/session_store.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/core/widgets/brand_logo.dart';
import 'package:lens/core/widgets/lens_header_actions.dart';
import 'package:lens/core/vendor_photos.dart';
import 'package:lens/features/auth/login_view.dart';
import 'package:lens/features/bookings/approve_delivery_sheet.dart';
import 'package:lens/features/bookings/booking_dispute_page.dart';
import 'package:lens/features/bookings/deliverables_page.dart';
import 'package:lens/features/bookings/request_edit_page.dart';
import 'package:lens/features/home/vendor_chat_page.dart';
import 'package:lens/features/home/vendor_profile_page.dart';
import 'package:lens/features/bookings/vendor_delivery_page.dart';

class BookingsPage extends StatefulWidget {
  const BookingsPage({
    super.key,
    required this.home,
    this.onBack,
    this.onGuest,
    this.asRoute = false,
    this.onOpenMenu,
  });

  final HomeData home;
  final VoidCallback? onBack;
  final VoidCallback? onGuest;
  final bool asRoute;
  final VoidCallback? onOpenMenu;

  @override
  State<BookingsPage> createState() => _BookingsPageState();
}

class _BookingsPageState extends State<BookingsPage> {
  List<_BookingItem> _items = [];
  bool _loading = false;
  late String _tab = SessionStore.instance.isVendor ? 'new' : 'upcoming';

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
      BookedVendorsStore.instance.clear();
      setState(() {
        _items = [];
        _loading = false;
      });
      return;
    }
    setState(() => _loading = true);
    if (!LensConfig.useNetwork) {
      final items = session.isVendor ? _demoVendor() : _demoClient();
      _rememberBookedVendors(items);
      setState(() {
        _items = items;
        _loading = false;
      });
      return;
    }
    try {
      final payload = await ApiClient().getJson('/app/bookings');
      final items = (payload['bookings'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => _BookingItem.fromJson(Map<String, dynamic>.from(item)))
          .toList();
      _rememberBookedVendors(items);
      if (mounted) {
        setState(() {
          _items = items;
          _loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _items = [];
          _loading = false;
        });
      }
    }
  }

  void _rememberBookedVendors(List<_BookingItem> items) {
    if (SessionStore.instance.isVendor) {
      return;
    }
    // Only active bookings unlock contact / hide Book Now. Cancel + delivered/approved clear them.
    BookedVendorsStore.instance.syncActive(
      items
          .where((item) => item.unlocksContact)
          .map((item) => item.vendorId ?? item.vendor?.id ?? 0),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (SessionStore.instance.isGuest && !widget.asRoute) {
      return LoginView(
        bootstrap: widget.home.registerCatalog,
        onGuest: widget.onGuest ?? widget.onBack,
      );
    }
    if (SessionStore.instance.isGuest || SessionStore.instance.isClient) {
      return _ClientBookings(
        home: widget.home,
        items: _items,
        loading: _loading,
        tab: _tab,
        onTab: (tab) => setState(() => _tab = tab),
        onBack: widget.onBack,
        onReload: _load,
        onOpenMenu: widget.onOpenMenu,
      );
    }
    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  textDirection: TextDirection.ltr,
                  children: [
                    const Expanded(child: BrandHeader()),
                    LensHeaderActions(
                      home: widget.home,
                      onOpenMenu: widget.onOpenMenu,
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  LensLocalizations.text('Incoming bookings'),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: _VendorBookings(
              items: _items,
              loading: _loading,
              tab: _tab,
              onTab: (tab) => setState(() => _tab = tab),
              onReload: _load,
            ),
          ),
        ],
      ),
    );
  }
}

class _ClientBookings extends StatelessWidget {
  const _ClientBookings({
    required this.home,
    required this.items,
    required this.loading,
    required this.tab,
    required this.onTab,
    this.onBack,
    this.onReload,
    this.onOpenMenu,
  });

  final HomeData home;
  final List<_BookingItem> items;
  final bool loading;
  final String tab;
  final ValueChanged<String> onTab;
  final VoidCallback? onBack;
  final VoidCallback? onReload;
  final VoidCallback? onOpenMenu;

  List<_BookingItem> get upcoming =>
      items.where((item) => item.group == 'upcoming').toList();
  List<_BookingItem> get completed =>
      items.where((item) => item.group == 'completed').toList();
  List<_BookingItem> get canceled =>
      items.where((item) => item.group == 'canceled').toList();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LensColors.charcoal,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 8, 0),
              child: Row(
                textDirection: TextDirection.ltr,
                children: [
                  const Expanded(child: BrandHeader()),
                  LensHeaderActions(home: home, onOpenMenu: onOpenMenu),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 20, 0),
              child: Row(
                textDirection: TextDirection.ltr,
                children: [
                  IconButton(
                    onPressed:
                        onBack ??
                        (Navigator.of(context).canPop()
                            ? () => Navigator.of(context).pop()
                            : null),
                    icon: const Icon(
                      Icons.chevron_left_rounded,
                      color: Colors.white,
                      size: 30,
                    ),
                  ),
                  Text(
                    LensLocalizations.text('My Bookings'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Row(
                children: [
                  _tabChip('Upcoming', upcoming.length, 'upcoming'),
                  _tabChip('Completed', completed.length, 'completed'),
                  _tabChip('Canceled', canceled.length, 'canceled'),
                ],
              ),
            ),
            Expanded(
              child: loading
                  ? const Center(
                      child: CircularProgressIndicator(
                        color: LensColors.primary,
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(20, 18, 20, 96),
                      children: _sections(),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _sections() {
    if (tab == 'completed') {
      return [
        _sectionTitle('Completed bookings', null),
        if (completed.isEmpty)
          _empty('No completed bookings yet')
        else
          ...completed.map(_card),
      ];
    }
    if (tab == 'canceled') {
      return [
        _sectionTitle('Canceled bookings', null),
        if (canceled.isEmpty)
          _empty('No canceled bookings yet')
        else
          ...canceled.map(_card),
      ];
    }
    return [
      _sectionTitle('Upcoming bookings', null),
      if (upcoming.isEmpty)
        _empty('No upcoming bookings yet')
      else
        ...upcoming.map(_card),
      if (completed.isNotEmpty) ...[
        const SizedBox(height: 18),
        _sectionTitle('Completed bookings', () => onTab('completed')),
        _card(completed.first),
      ],
      if (canceled.isNotEmpty) ...[
        const SizedBox(height: 18),
        _sectionTitle('Canceled bookings', () => onTab('canceled')),
        _card(canceled.first),
      ],
    ];
  }

  Widget _tabChip(String label, int count, String value) {
    final selected = tab == value;
    return Expanded(
      child: GestureDetector(
        onTap: () => onTab(value),
        child: Column(
          children: [
            Text(
              '${LensLocalizations.text(label)} ($count)',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: selected ? Colors.white : const Color(0xFF8E8B84),
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 8),
            Container(
              height: 2,
              color: selected ? LensColors.primary : Colors.transparent,
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionTitle(String title, VoidCallback? onViewAll) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Text(
              LensLocalizations.text(title),
              style: const TextStyle(
                color: Colors.white,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          if (onViewAll != null)
            GestureDetector(
              onTap: onViewAll,
              child: Row(
                children: [
                  Text(
                    LensLocalizations.text('View all'),
                    style: const TextStyle(
                      color: LensColors.primary,
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: LensColors.primary,
                    size: 18,
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _empty(String text) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Text(
        LensLocalizations.text(text),
        style: const TextStyle(color: Color(0xFF8E8B84)),
      ),
    );
  }

  Widget _card(_BookingItem item) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: _ClientCard(item: item, home: home, onReload: onReload),
    );
  }
}

class _ClientCard extends StatelessWidget {
  const _ClientCard({required this.item, required this.home, this.onReload});

  final _BookingItem item;
  final HomeData home;
  final VoidCallback? onReload;

  VendorCard get vendor => item.vendor ?? item.fallbackVendor;

  @override
  Widget build(BuildContext context) {
    final colors = item.badgeColors;
    final narrow = MediaQuery.sizeOf(context).width < 380;
    final photoSize = narrow ? 64.0 : 76.0;
    return Container(
      padding: EdgeInsets.all(narrow ? 12 : 14),
      decoration: BoxDecoration(
        color: const Color(0xFF121212),
        borderRadius: BorderRadius.circular(22),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              GestureDetector(
                onTap: () => _openVendor(context),
                child: _VendorPhoto(
                  url: item.photo ?? vendor.profilePhotoUrl ?? vendor.coverUrl,
                  size: photoSize,
                  initials: vendor.initials,
                ),
              ),
              SizedBox(width: narrow ? 10 : 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: GestureDetector(
                            onTap: () => _openVendor(context),
                            child: Text(
                              item.counterpart,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: narrow ? 15 : 16,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(color: colors.$1),
                          ),
                          child: Text(
                            LensLocalizations.text(item.badge),
                            maxLines: 1,
                            style: TextStyle(
                              color: colors.$1,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        PopupMenuButton<String>(
                          tooltip: LensLocalizations.text('Booking actions'),
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 32,
                            minHeight: 32,
                          ),
                          color: const Color(0xFF1A1A1A),
                          icon: const Icon(
                            Icons.more_horiz,
                            color: Color(0xFF8E8B84),
                            size: 20,
                          ),
                          onSelected: (value) => _menu(context, value),
                          itemBuilder: (context) => [
                            if (item.requiresDeliverables)
                              PopupMenuItem(
                                value: 'deliverables',
                                child: Text(
                                  LensLocalizations.text('Deliverables'),
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                            if (item.requiresDeliverables)
                              PopupMenuItem(
                                value: 'request_edit',
                                child: Text(
                                  LensLocalizations.text('Request edit'),
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                            PopupMenuItem(
                              value: 'approve',
                              child: Text(
                                LensLocalizations.text(
                                  item.requiresDeliverables
                                      ? 'Approve delivery'
                                      : 'Approve',
                                ),
                                style: const TextStyle(color: Colors.white),
                              ),
                            ),
                            if (home.on('disputes'))
                              PopupMenuItem(
                                value: 'dispute',
                                child: Text(
                                  LensLocalizations.text(
                                    item.dispute != null
                                        ? 'View dispute'
                                        : 'Open dispute',
                                  ),
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                            if (item.requiresDeliverables)
                              PopupMenuItem(
                                value: 'refuse',
                                child: Text(
                                  LensLocalizations.text('Refuse'),
                                  style: const TextStyle(color: Colors.white),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                    if (item.role.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        LensLocalizations.text(item.role),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF8E8B84),
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _meta(Icons.calendar_today_outlined, item.dateLabel),
          _meta(Icons.access_time_rounded, item.timeLabel),
          _meta(Icons.location_on_outlined, item.location),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () {
              if (item.requiresDeliverables) {
                _openProject(context);
              }
            },
            child: Text(
              item.displayProject,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: LensColors.primary,
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.25,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerRight,
            child: _action(context, item),
          ),
          const SizedBox(height: 12),
          if (item.canApproveAtAttendance) ...[
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: () => _menu(context, 'approve'),
                icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
                label: Text(LensLocalizations.text('Approve')),
                style: FilledButton.styleFrom(
                  backgroundColor: LensColors.success,
                  foregroundColor: Colors.white,
                  minimumSize: const Size.fromHeight(44),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              _BookingAction(
                icon: Icons.chat_bubble_outline_rounded,
                label: 'In-app chat',
                onTap: () => _openChat(context),
              ),
              _BookingAction(
                icon: Icons.call_outlined,
                label: 'Call',
                onTap: () => _call(context),
              ),
              _BookingAction(
                icon: Icons.message_outlined,
                label: 'WhatsApp',
                onTap: () => _whatsapp(context),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _openChat(BuildContext context) async {
    if (!item.canChat) {
      _toast(context, 'In-app chat is unavailable right now.');
      return;
    }
    final chatVendor = vendor;
    if (item.id <= 0 || chatVendor.id <= 0) {
      _toast(context, 'This booking chat is not ready yet.');
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VendorChatPage(
          vendor: chatVendor,
          bookingId: item.id,
          projectName: item.displayProject,
          dateLabel: item.dateLabel,
          time: item.timeLabel,
          location: item.location,
          status: item.statusLabel,
          phone: item.phone,
          whatsapp: item.whatsapp,
        ),
      ),
    );
  }

  Future<void> _call(BuildContext context) async {
    if (!ContactLaunch.hasNumber(item.phone)) {
      _toast(context, 'No phone number is available for this creator.');
      return;
    }
    final opened = await ContactLaunch.confirmAndCall(context, item.phone);
    if (opened == false && context.mounted) {
      _toast(context, 'Could not open the phone app.');
    }
  }

  Future<void> _whatsapp(BuildContext context) async {
    final number = item.whatsapp ?? item.phone;
    if (!ContactLaunch.hasNumber(number)) {
      _toast(context, 'No WhatsApp number is available for this creator.');
      return;
    }
    final opened = await ContactLaunch.open(ContactLaunch.whatsapp(number!));
    if (!opened && context.mounted) {
      _toast(context, 'Could not open WhatsApp.');
    }
  }

  Widget _meta(IconData icon, String text) {
    if (text.isEmpty) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFF8E8B84), size: 15),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Color(0xFFD0CBC3),
                fontSize: 13,
                height: 1.2,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _action(BuildContext context, _BookingItem item) {
    final cancel = item.group == 'upcoming' && _canCancelStatus(item.status);
    final narrow = MediaQuery.sizeOf(context).width < 380;
    return OutlinedButton.icon(
      onPressed: () {
        if (cancel) {
          _cancelBooking(context);
          return;
        }
        if (item.requiresDeliverables) {
          _openProject(context);
          return;
        }
        if (item.canApproveAtAttendance) {
          _menu(context, 'approve');
        }
      },
      icon: Icon(
        cancel ? Icons.delete_outline_rounded : Icons.chevron_right_rounded,
        size: 16,
      ),
      label: Text(
        cancel
            ? (narrow ? 'Cancel' : 'Cancel Booking')
            : item.canApproveAtAttendance
            ? LensLocalizations.text('Approve')
            : (narrow ? 'Details' : 'View Details'),
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12),
      ),
      style: OutlinedButton.styleFrom(
        foregroundColor: cancel ? const Color(0xFFFF3B30) : Colors.white,
        side: BorderSide(
          color: cancel ? const Color(0xFFFF3B30) : const Color(0xFF3A3A3E),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        minimumSize: Size.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: const StadiumBorder(),
      ),
    );
  }

  bool _canCancelStatus(String status) {
    return const {
      'pending',
      'accepted',
      'checked_in',
      'in_progress',
    }.contains(status);
  }

  Future<void> _cancelBooking(BuildContext context) async {
    if (!context.mounted) {
      return;
    }

    // Show the policy sheet immediately; load the live quote inside it.
    final result =
        await showModalBottomSheet<
          ({bool confirmed, String reason, Map<String, dynamic> quote})
        >(
          context: context,
          isScrollControlled: true,
          backgroundColor: const Color(0xFF191A1F),
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          builder: (sheetContext) => _ClientCancelSheet(item: item),
        );

    if (!context.mounted || result == null || !result.confirmed) {
      return;
    }
    final note = result.reason.trim();
    if (note.isEmpty) {
      _toast(context, 'Add a reason before cancelling.');
      return;
    }

    final quote = result.quote;
    if (!LensConfig.useNetwork ||
        !SessionStore.instance.isClient ||
        item.id <= 0) {
      final policy = quote['policy'];
      final policyName = policy is Map
          ? policy['name']?.toString() ?? 'policy'
          : 'policy';
      final refund = (quote['client_refund'] as num?)?.toDouble() ?? 0;
      final currency = quote['currency']?.toString() ?? 'EGP';
      _toast(
        context,
        'Cancelled under $policyName. Refund ${_money(refund, currency)}.',
      );
      onReload?.call();
      return;
    }

    try {
      final payload = await ApiClient().postJson(
        '/app/bookings/${item.id}/cancel',
        {'reason': note},
      );
      if (!context.mounted) {
        return;
      }
      _toast(context, payload['message']?.toString() ?? 'Booking cancelled.');
      onReload?.call();
    } catch (error) {
      if (context.mounted) {
        _toast(context, error.toString().replaceFirst('ApiException: ', ''));
      }
    }
  }

  String _money(double amount, String currency) {
    return '$currency ${amount.toStringAsFixed(2)}';
  }

  void _toast(BuildContext context, String message) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) {
      return;
    }
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(LensLocalizations.text(message))));
  }

  void _openVendor(BuildContext context) {
    openVendorProfile(context, vendor, home, booked: item.unlocksContact);
  }

  Future<void> _openProject(BuildContext context) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DeliverablesPage(
          bookingId: item.id,
          projectName: item.displayProject,
          vendorName: item.counterpart,
          vendorRole: item.role,
          vendorPhoto: item.photo,
          dateLabel: item.dateLabel,
          total: item.total,
        ),
      ),
    );
    onReload?.call();
  }

  Future<void> _menu(BuildContext context, String value) async {
    switch (value) {
      case 'deliverables':
        await _openProject(context);
      case 'request_edit':
        final sent = await Navigator.of(context).push<bool>(
          MaterialPageRoute<bool>(
            builder: (_) => RequestEditPage(
              bookingId: item.id,
              fileName: item.displayProject,
              fileUrl: item.photo,
              vendorName: item.counterpart,
              vendorRole: item.role,
              projectName: item.projectName,
            ),
          ),
        );
        if (sent == true) {
          onReload?.call();
        }
      case 'approve':
        if (item.requiresDeliverables) {
          if (!const {
            'delivered',
            'in_revision',
            'checked_in',
          }.contains(item.status)) {
            _toast(context, 'Approve is available after delivery.');
            return;
          }
        } else if (!item.canApproveAtAttendance) {
          _toast(
            context,
            'Approve is available at attendance or when shooting starts.',
          );
          return;
        }
        final ok = await showApproveDeliverySheet(
          context,
          vendorName: item.counterpart,
          vendorRole: item.role,
          vendorPhoto: item.photo,
          projectName: item.displayProject,
          total: item.total,
        );
        if (ok && context.mounted) {
          await _post(
            context,
            '/app/bookings/${item.id}/approve',
            const {},
            item.requiresDeliverables
                ? 'Delivery approved. Files are unlocked.'
                : 'Session approved. Funds are released.',
          );
        }
      case 'dispute':
        final disputed = await openBookingDispute(
          context,
          bookingId: item.id,
          reference: item.reference,
          vendorName: item.counterpart,
          vendorRole: item.role,
          projectName: item.displayProject,
          dateLabel: item.dateLabel,
          total: item.total,
          photo: item.photo,
          status: item.status,
          dispute: item.dispute,
        );
        if (disputed) {
          onReload?.call();
        }
      case 'refuse':
        if (!item.requiresDeliverables) {
          _toast(context, 'This booking has no delivery files.');
          return;
        }
        if (!const {'delivered', 'in_revision'}.contains(item.status)) {
          _toast(context, 'You can refuse only after files are delivered.');
          return;
        }
        await _promptAction(
          context,
          title: 'Refuse delivery',
          hint: 'Why are you refusing this delivery?',
          confirm: 'Refuse',
          path: '/app/bookings/${item.id}/refuse',
          field: 'reason',
          done: 'Delivery refused. Admin will review the complaint.',
        );
    }
  }

  Future<void> _promptAction(
    BuildContext context, {
    required String title,
    required String hint,
    required String confirm,
    required String path,
    required String field,
    required String done,
  }) async {
    final note = TextEditingController();
    final sent = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF161412),
        title: Text(
          LensLocalizations.text(title),
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
          ),
        ),
        content: TextField(
          controller: note,
          maxLines: 4,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: LensLocalizations.text(hint),
            hintStyle: const TextStyle(color: Color(0xFF8E8B84)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(LensLocalizations.text('Cancel')),
          ),
          FilledButton(
            onPressed: () =>
                Navigator.pop(dialogContext, note.text.trim().isNotEmpty),
            style: FilledButton.styleFrom(backgroundColor: LensColors.primary),
            child: Text(LensLocalizations.text(confirm)),
          ),
        ],
      ),
    );
    final text = note.text.trim();
    note.dispose();
    if (sent == true && text.isNotEmpty && context.mounted) {
      await _post(context, path, {field: text}, LensLocalizations.text(done));
    }
  }

  Future<bool> _post(
    BuildContext context,
    String path,
    Map<String, dynamic> body,
    String fallback,
  ) async {
    var message = fallback;
    var success = !(LensConfig.useNetwork && SessionStore.instance.isClient);
    if (LensConfig.useNetwork && SessionStore.instance.isClient) {
      try {
        final payload = await ApiClient().postJson(path, body);
        message = LensLocalizations.text(
          payload['message']?.toString() ?? fallback,
        );
        success = true;
      } catch (error) {
        message = LensLocalizations.text(
          error is ApiException
              ? error.message
              : 'Could not update this booking.',
        );
        success = false;
      }
    }
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(LensLocalizations.text(message))));
      if (success) {
        onReload?.call();
      }
    }
    return success;
  }
}

class _VendorPhoto extends StatelessWidget {
  const _VendorPhoto({
    this.url,
    this.size = 76,
    this.initials,
    this.radius = 14,
  });

  final String? url;
  final double size;
  final String? initials;
  final double radius;

  String? get _resolved {
    final raw = url?.trim();
    if (raw == null || raw.isEmpty || raw.toLowerCase() == 'null') {
      return null;
    }
    if (raw.startsWith('http://') || raw.startsWith('https://')) {
      return raw;
    }
    final base = LensConfig.apiBaseUrl.replaceAll(RegExp(r'/api/?$'), '');
    if (raw.startsWith('/')) {
      return '$base$raw';
    }
    if (raw.startsWith('storage/')) {
      return '$base/$raw';
    }
    return '$base/storage/$raw';
  }

  Widget _placeholder() {
    final label = (initials ?? '').trim();
    return ColoredBox(
      color: LensColors.graphite,
      child: Center(
        child: label.isEmpty
            ? const Icon(Icons.person, color: LensColors.cream)
            : Text(
                LensLocalizations.text(label),
                style: TextStyle(
                  color: LensColors.primary,
                  fontWeight: FontWeight.w800,
                  fontSize: size * 0.32,
                ),
              ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final resolved = _resolved;
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: size,
        height: size,
        child: resolved == null
            ? _placeholder()
            : Image.network(
                resolved,
                fit: BoxFit.cover,
                alignment: Alignment.center,
                filterQuality: FilterQuality.high,
                errorBuilder: (_, __, ___) => _placeholder(),
              ),
      ),
    );
  }
}

class _ClientCancelSheet extends StatefulWidget {
  const _ClientCancelSheet({required this.item});

  final _BookingItem item;

  @override
  State<_ClientCancelSheet> createState() => _ClientCancelSheetState();
}

class _ClientCancelSheetState extends State<_ClientCancelSheet> {
  final _reason = TextEditingController();
  late Map<String, dynamic> _quote;
  bool _loadingQuote = false;
  String? _quoteError;

  @override
  void initState() {
    super.initState();
    _quote = _fallbackQuote(widget.item);
    _loadQuote();
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _loadQuote() async {
    if (!LensConfig.useNetwork ||
        !SessionStore.instance.isClient ||
        widget.item.id <= 0) {
      return;
    }
    setState(() {
      _loadingQuote = true;
      _quoteError = null;
    });
    try {
      final remote = await ApiClient().getJson(
        '/app/bookings/${widget.item.id}/cancellation-quote',
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _quote = remote;
        _loadingQuote = false;
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loadingQuote = false;
        _quoteError = error.toString().replaceFirst('ApiException: ', '');
      });
    }
  }

  Map<String, dynamic> _fallbackQuote(_BookingItem item) {
    final session = item.total > 0 ? item.total : 1800.0;
    return {
      'currency': 'EGP',
      'hours_notice': 96,
      'client_refund': session,
      'vendor_net': 0.0,
      'platform_fee': session * 0.10,
      'vendor_penalty': 0.0,
      'policy': {
        'name': 'Client cancel > 72 hours',
        'description':
            'Estimated from Lens cancellation tiers. Confirm to apply the live policy.',
        'client_refund_percent': 100,
        'vendor_payout_percent': 0,
        'platform_fee_percent': 10,
        'vendor_penalty_percent': 0,
      },
    };
  }

  String _money(double amount, String currency) =>
      '$currency ${amount.toStringAsFixed(2)}';

  Widget _line(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Expanded(
            child: Text(
              LensLocalizations.text(label),
              style: const TextStyle(color: Color(0xFFD0CBC3), fontSize: 13),
            ),
          ),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewInsetsOf(context).bottom;
    final currency = _quote['currency']?.toString() ?? 'EGP';
    final policy = _quote['policy'] is Map
        ? Map<String, dynamic>.from(_quote['policy'] as Map)
        : const <String, dynamic>{};
    final refund = (_quote['client_refund'] as num?)?.toDouble() ?? 0;
    final fee = (_quote['platform_fee'] as num?)?.toDouble() ?? 0;
    final vendorNet = (_quote['vendor_net'] as num?)?.toDouble() ?? 0;
    final hours = _quote['hours_notice']?.toString() ?? '0';
    final refundPct = policy['client_refund_percent']?.toString() ?? '0';

    return Padding(
      padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 42,
                height: 4,
                decoration: BoxDecoration(
                  color: const Color(0xFF55545A),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              LensLocalizations.text('Cancel this booking?'),
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              widget.item.displayProject,
              style: const TextStyle(color: Color(0xFF8E8B84), fontSize: 13),
            ),
            const SizedBox(height: 16),
            if (_loadingQuote)
              const Padding(
                padding: EdgeInsets.only(bottom: 14),
                child: LinearProgressIndicator(
                  color: LensColors.primary,
                  minHeight: 2,
                ),
              ),
            Text(
              LensLocalizations.text(
                policy['name']?.toString() ?? 'Cancellation policy',
              ),
              style: const TextStyle(
                color: LensColors.primary,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              LensLocalizations.text(
                '$hours hours notice · refund $refundPct%',
              ),
              style: const TextStyle(color: Color(0xFF8E8B84), fontSize: 13),
            ),
            if (_quoteError != null) ...[
              const SizedBox(height: 8),
              Text(
                LensLocalizations.text('Using estimated terms. $_quoteError'),
                style: const TextStyle(color: Color(0xFFFFB080), fontSize: 12),
              ),
            ],
            const SizedBox(height: 14),
            _line('Your refund', _money(refund, currency)),
            _line('Platform fee', _money(fee, currency)),
            _line('Creator compensation', _money(vendorNet, currency)),
            if ((policy['description']?.toString() ?? '').isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                LensLocalizations.text(policy['description'].toString()),
                style: const TextStyle(
                  color: Color(0xFF8E8B84),
                  fontSize: 12,
                  height: 1.35,
                ),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _reason,
              maxLines: 3,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: LensLocalizations.text('Why are you cancelling?'),
                hintStyle: const TextStyle(color: LensColors.slate),
                filled: true,
                fillColor: const Color(0xFF121316),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFF2B2C32)),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: Color(0xFF2B2C32)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: const BorderSide(color: LensColors.primary),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Color(0xFF3A3A3E)),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(LensLocalizations.text('Keep booking')),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton(
                    onPressed: () {
                      Navigator.pop(context, (
                        confirmed: true,
                        reason: _reason.text,
                        quote: _quote,
                      ));
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFFF3B30),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    child: Text(LensLocalizations.text('Cancel booking')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _VendorBookings extends StatelessWidget {
  const _VendorBookings({
    required this.items,
    required this.loading,
    required this.tab,
    required this.onTab,
    required this.onReload,
  });

  final List<_BookingItem> items;
  final bool loading;
  final String tab;
  final ValueChanged<String> onTab;
  final Future<void> Function() onReload;

  static const _tabs = ['new', 'active', 'delivered', 'history'];

  List<_BookingItem> _forTab(String selected) {
    return items.where((item) {
      return switch (selected) {
        'new' => item.status == 'pending',
        'active' => [
          'accepted',
          'checked_in',
          'in_progress',
          'in_revision',
          'disputed',
        ].contains(item.status),
        'delivered' => item.status == 'delivered',
        _ => [
          'approved',
          'completed',
          'cancelled',
          'rejected',
          'failed',
          'refunded',
        ].contains(item.status),
      };
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final selectedTab = _tabs.contains(tab) ? tab : 'new';
    final visible = _forTab(selectedTab);
    return Column(
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 14),
          child: Row(
            children: [
              _VendorTab(
                label: 'New requests',
                value: 'new',
                count: _forTab('new').length,
                selected: selectedTab == 'new',
                onTap: onTab,
              ),
              _VendorTab(
                label: 'In progress',
                value: 'active',
                count: _forTab('active').length,
                selected: selectedTab == 'active',
                onTap: onTab,
              ),
              _VendorTab(
                label: 'Delivered',
                value: 'delivered',
                count: _forTab('delivered').length,
                selected: selectedTab == 'delivered',
                onTap: onTab,
              ),
              _VendorTab(
                label: 'History',
                value: 'history',
                count: _forTab('history').length,
                selected: selectedTab == 'history',
                onTap: onTab,
              ),
            ],
          ),
        ),
        Expanded(
          child: loading
              ? const Center(
                  child: CircularProgressIndicator(color: LensColors.primary),
                )
              : visible.isEmpty
              ? RefreshIndicator(
                  onRefresh: onReload,
                  color: LensColors.primary,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    children: [
                      SizedBox(
                        height: MediaQuery.sizeOf(context).height * 0.16,
                      ),
                      Icon(
                        selectedTab == 'delivered'
                            ? Icons.cloud_done_outlined
                            : Icons.inbox_outlined,
                        color: LensColors.primary,
                        size: 44,
                      ),
                      const SizedBox(height: 14),
                      Center(
                        child: Text(
                          LensLocalizations.text(
                            items.isEmpty
                                ? 'No bookings yet'
                                : switch (selectedTab) {
                                    'new' => 'No new requests',
                                    'active' => 'Nothing in progress',
                                    'delivered' => 'No deliveries waiting',
                                    _ => 'Nothing in history yet',
                                  },
                          ),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Center(
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 36),
                          child: Text(
                            LensLocalizations.text(
                              selectedTab == 'new'
                                  ? 'When a client books you, accept or decline the request here — chat notifies them instantly.'
                                  : 'Your client requests, project files and deliveries will appear here.',
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: LensColors.slate,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: onReload,
                  color: LensColors.primary,
                  child: ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                    itemCount: visible.length,
                    separatorBuilder: (context, index) =>
                        const SizedBox(height: 12),
                    itemBuilder: (context, index) =>
                        _VendorCard(item: visible[index], onReload: onReload),
                  ),
                ),
        ),
      ],
    );
  }
}

class _VendorTab extends StatelessWidget {
  const _VendorTab({
    required this.label,
    required this.value,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String value;
  final int count;
  final bool selected;
  final ValueChanged<String> onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(22),
        onTap: () => onTap(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
          decoration: BoxDecoration(
            color: selected
                ? LensColors.primary.withValues(alpha: 0.16)
                : const Color(0xFF191A1F),
            borderRadius: BorderRadius.circular(22),
            border: Border.all(
              color: selected ? LensColors.primary : const Color(0xFF303138),
            ),
          ),
          child: Row(
            children: [
              Text(
                LensLocalizations.text(label),
                style: TextStyle(
                  color: selected ? LensColors.primary : LensColors.cream,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 7),
              Text(
                '$count',
                style: TextStyle(
                  color: selected ? LensColors.primary : LensColors.slate,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _VendorCard extends StatelessWidget {
  const _VendorCard({required this.item, required this.onReload});

  final _BookingItem item;
  final Future<void> Function() onReload;

  bool get _canCancel => [
    'pending',
    'accepted',
    'checked_in',
    'in_progress',
  ].contains(item.status);
  bool get _canDeliver =>
      item.requiresDeliverables &&
      [
        'accepted',
        'checked_in',
        'in_progress',
        'in_revision',
        'delivered',
      ].contains(item.status);
  bool get _canComplain => ![
    'cancelled',
    'rejected',
    'failed',
    'refunded',
    'approved',
    'completed',
    'disputed',
  ].contains(item.status);

  void _toast(BuildContext context, String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(LensLocalizations.text(message))));
  }

  Future<void> _cancel(BuildContext context) async {
    Map<String, dynamic>? quote;
    if (LensConfig.useNetwork) {
      try {
        quote = await ApiClient().getJson(
          '/app/bookings/${item.id}/cancellation-quote',
        );
      } catch (error) {
        if (context.mounted) {
          _toast(context, error.toString().replaceFirst('ApiException: ', ''));
        }
        return;
      }
    }

    final reason = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        final currency = quote?['currency']?.toString() ?? 'EGP';
        final policy = quote?['policy'] is Map
            ? Map<String, dynamic>.from(quote!['policy'] as Map)
            : const <String, dynamic>{};
        final refund = (quote?['client_refund'] as num?)?.toDouble() ?? 0;
        final penalty = (quote?['vendor_penalty'] as num?)?.toDouble() ?? 0;
        final hours = quote?['hours_notice']?.toString() ?? '—';

        return AlertDialog(
          backgroundColor: const Color(0xFF191A1F),
          title: Text(
            LensLocalizations.text('Cancel this booking?'),
            style: TextStyle(color: Colors.white),
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (policy.isNotEmpty) ...[
                  Text(
                    LensLocalizations.text(
                      policy['name']?.toString() ?? 'Cancellation policy',
                    ),
                    style: const TextStyle(
                      color: LensColors.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    LensLocalizations.text('$hours hours notice'),
                    style: const TextStyle(
                      color: Color(0xFF8E8B84),
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    LensLocalizations.text(
                      'Client refund: $currency ${refund.toStringAsFixed(2)}',
                    ),
                    style: const TextStyle(
                      color: Color(0xFFD0CBC3),
                      fontSize: 13,
                    ),
                  ),
                  if (penalty > 0)
                    Text(
                      LensLocalizations.text(
                        'Your penalty: $currency ${penalty.toStringAsFixed(2)}',
                      ),
                      style: const TextStyle(
                        color: Color(0xFFFF3B30),
                        fontSize: 13,
                      ),
                    ),
                  const SizedBox(height: 14),
                ],
                TextField(
                  controller: reason,
                  maxLines: 3,
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: LensLocalizations.text(
                      'Please tell the client why',
                    ),
                    hintStyle: const TextStyle(color: LensColors.slate),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: Text(LensLocalizations.text('Keep booking')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, true),
              child: Text(LensLocalizations.text('Cancel booking')),
            ),
          ],
        );
      },
    );
    final note = reason.text.trim();
    reason.dispose();
    if (!context.mounted) {
      return;
    }
    if (confirmed != true || note.isEmpty) {
      if (confirmed == true) {
        _toast(context, 'Add a reason before cancelling.');
      }
      return;
    }
    try {
      final result = await ApiClient().postJson(
        '/app/bookings/${item.id}/cancel',
        {'reason': note},
      );
      if (!context.mounted) {
        return;
      }
      _toast(context, result['message']?.toString() ?? 'Booking cancelled.');
      await onReload();
    } catch (error) {
      if (context.mounted) {
        _toast(context, error.toString().replaceFirst('ApiException: ', ''));
      }
    }
  }

  Future<void> _complain(BuildContext context) async {
    final reason = TextEditingController();
    final submitted = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF191A1F),
        title: Text(
          LensLocalizations.text('Open a complaint'),
          style: const TextStyle(color: Colors.white),
        ),
        content: TextField(
          controller: reason,
          maxLines: 4,
          maxLength: 2000,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: LensLocalizations.text('Describe what happened'),
            hintStyle: const TextStyle(color: LensColors.slate),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(LensLocalizations.text('Not now')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, reason.text.trim()),
            child: Text(LensLocalizations.text('Send complaint')),
          ),
        ],
      ),
    );
    reason.dispose();
    if (!context.mounted) {
      return;
    }
    if (submitted == null) {
      return;
    }
    if (submitted.isEmpty) {
      _toast(context, 'Add details before sending the complaint.');
      return;
    }
    try {
      await ApiClient().postJson('/app/bookings/${item.id}/dispute', {
        'kind': 'complaint',
        'reason': submitted,
      });
      if (!context.mounted) {
        return;
      }
      _toast(context, 'Your complaint was sent to Lens support.');
      await onReload();
    } catch (error) {
      if (context.mounted) {
        _toast(context, error.toString().replaceFirst('ApiException: ', ''));
      }
    }
  }

  Future<void> _openChat(BuildContext context) async {
    if (!item.canChat) {
      _toast(context, 'In-app chat is unavailable right now.');
      return;
    }
    if (item.id <= 0 || item.clientId == null || item.clientId! <= 0) {
      _toast(context, 'This booking chat is not ready yet.');
      return;
    }
    final client = _clientCard;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => VendorChatPage(
          vendor: client,
          clientId: item.clientId,
          bookingId: item.id,
          projectName: item.displayProject,
          dateLabel: item.dateLabel,
          time: item.timeLabel,
          location: item.location,
          status: item.statusLabel,
          phone: item.phone,
          whatsapp: item.whatsapp,
        ),
      ),
    );
  }

  Future<void> _openDelivery(BuildContext context) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => VendorDeliveryPage(
          bookingId: item.id,
          projectName: item.displayProject,
        ),
      ),
    );
    if (changed == true) {
      await onReload();
    }
  }

  Future<void> _openRequestDetails(BuildContext context) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: const Color(0xFF141518),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (sheetContext) {
        final details = item.projectDetails.entries.toList();
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              14,
              20,
              20 + MediaQuery.viewInsetsOf(sheetContext).bottom,
            ),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: const Color(0xFF3A3D45),
                        borderRadius: BorderRadius.circular(99),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    item.displayProject,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    item.reference,
                    style: const TextStyle(
                      color: LensColors.slate,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _RequestDetailBlock(
                    label: 'Client',
                    value: item.counterpart.isEmpty
                        ? LensLocalizations.text('Client')
                        : item.counterpart,
                  ),
                  if (item.projectType.trim().isNotEmpty)
                    _RequestDetailBlock(
                      label: 'Project type',
                      value: LensLocalizations.text(item.projectType),
                    ),
                  _RequestDetailBlock(
                    label: 'Client brief',
                    value: item.clientBrief.trim().isEmpty
                        ? LensLocalizations.text('No brief was added.')
                        : item.clientBrief,
                  ),
                  if (details.isNotEmpty) ...[
                    Text(
                      LensLocalizations.text('Project details'),
                      style: const TextStyle(
                        color: LensColors.primary,
                        fontWeight: FontWeight.w800,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ...details.map(
                      (entry) => Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Text(
                          '${LensLocalizations.text(entry.key)}: ${entry.value}',
                          style: const TextStyle(
                            color: Color(0xFFD0CBC3),
                            height: 1.4,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  if (item.package.trim().isNotEmpty)
                    _RequestDetailBlock(
                      label: 'Package',
                      value: item.durationHours != null
                          ? '${LensLocalizations.text(item.package)} · ${item.durationHours!.toStringAsFixed(item.durationHours! % 1 == 0 ? 0 : 1)} ${LensLocalizations.text('hours')}'
                          : LensLocalizations.text(item.package),
                    ),
                  if (item.when.trim().isNotEmpty)
                    _RequestDetailBlock(label: 'When', value: item.when),
                  if (item.location.trim().isNotEmpty)
                    _RequestDetailBlock(
                      label: 'Location',
                      value: item.location,
                    ),
                  if (item.total > 0)
                    _RequestDetailBlock(
                      label: 'Total',
                      value: 'EGP ${item.total.toStringAsFixed(0)}',
                    ),
                  if (item.notes.trim().isNotEmpty)
                    _RequestDetailBlock(
                      label: 'Notes / moodboard',
                      value: item.notes,
                    ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: () => Navigator.pop(sheetContext),
                      child: Text(LensLocalizations.text('Close')),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _accept(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF191A1F),
        title: Text(
          LensLocalizations.text('Accept this request?'),
          style: const TextStyle(color: Colors.white),
        ),
        content: Text(
          LensLocalizations.text(
            'Confirm ${item.displayProject} for ${item.counterpart.isEmpty ? 'this client' : item.counterpart}.',
          ),
          style: const TextStyle(color: Color(0xFFD0CBC3), height: 1.4),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(LensLocalizations.text('Not now')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(LensLocalizations.text('Accept')),
          ),
        ],
      ),
    );
    if (!context.mounted || confirmed != true) {
      return;
    }
    try {
      final result = await ApiClient().postJson(
        '/app/bookings/${item.id}/accept',
        const {},
      );
      if (!context.mounted) {
        return;
      }
      _toast(context, result['message']?.toString() ?? 'Request accepted.');
      await onReload();
    } catch (error) {
      if (context.mounted) {
        _toast(context, error.toString().replaceFirst('ApiException: ', ''));
      }
    }
  }

  Future<void> _reject(BuildContext context) async {
    final reason = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: const Color(0xFF191A1F),
        title: Text(
          LensLocalizations.text('Decline this request?'),
          style: const TextStyle(color: Colors.white),
        ),
        content: TextField(
          controller: reason,
          maxLines: 3,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: LensLocalizations.text('Optional note for your records'),
            hintStyle: const TextStyle(color: LensColors.slate),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(LensLocalizations.text('Keep request')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(LensLocalizations.text('Decline')),
          ),
        ],
      ),
    );
    final note = reason.text.trim();
    reason.dispose();
    if (!context.mounted || confirmed != true) {
      return;
    }
    try {
      final result = await ApiClient().postJson(
        '/app/bookings/${item.id}/reject',
        note.isEmpty ? const {} : {'reason': note},
      );
      if (!context.mounted) {
        return;
      }
      _toast(context, result['message']?.toString() ?? 'Request declined.');
      await onReload();
    } catch (error) {
      if (context.mounted) {
        _toast(context, error.toString().replaceFirst('ApiException: ', ''));
      }
    }
  }

  VendorCard get _clientCard {
    final name = item.counterpart.isEmpty
        ? LensLocalizations.text('Client')
        : item.counterpart;
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    final initials = parts.isEmpty
        ? 'م'
        : parts
              .take(2)
              .map((part) => part.substring(0, 1).toUpperCase())
              .join();
    return VendorCard(
      id: item.clientId ?? item.id,
      displayName: name,
      vendorTypeName: item.role,
      vendorType: item.role.toLowerCase().contains('video')
          ? 'videographer'
          : 'photographer',
      city: item.location,
      location: item.location,
      ratingAvg: 0,
      ratingCount: 0,
      badges: const [],
      coverUrl: item.photo,
      profilePhotoUrl: item.photo,
      initials: initials,
      tags: const [],
      startingFrom: null,
      verified: false,
      latitude: null,
      longitude: null,
    );
  }

  Future<void> _call(BuildContext context) async {
    if (!ContactLaunch.hasNumber(item.phone)) {
      _toast(context, 'No phone number is available for this client.');
      return;
    }
    final opened = await ContactLaunch.confirmAndCall(context, item.phone);
    if (opened == false && context.mounted) {
      _toast(context, 'Could not open the phone app.');
    }
  }

  Future<void> _whatsapp(BuildContext context) async {
    final number = item.whatsapp ?? item.phone;
    if (!ContactLaunch.hasNumber(number)) {
      _toast(context, 'No WhatsApp number is available for this client.');
      return;
    }
    final opened = await ContactLaunch.open(ContactLaunch.whatsapp(number!));
    if (!opened && context.mounted) {
      _toast(context, 'Could not open WhatsApp.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < 380;
    final acceptAction = item.canAccept
        ? _BookingAction(
            key: const Key('incoming-accept'),
            icon: Icons.check_rounded,
            label: 'Accept',
            filled: true,
            prominent: true,
            color: LensColors.success,
            onTap: () => _accept(context),
          )
        : null;
    final decisionActions = <Widget>[
      if (item.hasRequestDetails)
        _BookingAction(
          icon: Icons.description_outlined,
          label: 'View request',
          highlighted: true,
          onTap: () => _openRequestDetails(context),
        ),
      if (item.canReject)
        _BookingAction(
          icon: Icons.thumb_down_alt_outlined,
          label: 'Decline',
          onTap: () => _reject(context),
        ),
      if (_canDeliver)
        _BookingAction(
          icon: Icons.cloud_upload_outlined,
          label: 'Delivery',
          highlighted: item.status != 'pending' && !item.hasRequestDetails,
          onTap: () => _openDelivery(context),
        ),
    ];
    final moreActions = <Widget>[
      if (_canCancel)
        _BookingAction(
          icon: Icons.event_busy_outlined,
          label: 'Cancel',
          onTap: () => _cancel(context),
        ),
      if (_canComplain)
        _BookingAction(
          icon: Icons.support_agent_rounded,
          label: 'Complaint',
          onTap: () => _complain(context),
        ),
    ];

    return Container(
      padding: EdgeInsets.all(narrow ? 12 : 14),
      decoration: BoxDecoration(
        color: const Color(0xFF121212),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFF26282F)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _VendorPhoto(
                url: item.photo,
                size: narrow ? 52 : 58,
                initials: _clientCard.initials,
                radius: 99,
              ),
              SizedBox(width: narrow ? 10 : 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.counterpart.isEmpty
                                ? LensLocalizations.text('Client')
                                : item.counterpart,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: narrow ? 15 : 16,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: LensColors.primary.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(99),
                            border: Border.all(
                              color: LensColors.primary.withValues(alpha: 0.35),
                            ),
                          ),
                          child: Text(
                            LensLocalizations.text(item.statusLabel),
                            maxLines: 1,
                            style: const TextStyle(
                              color: LensColors.primary,
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.reference,
                      style: const TextStyle(
                        color: Color(0xFF8E8B84),
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            item.displayProject,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: LensColors.cream,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 10),
          if (item.when.isNotEmpty)
            _BookingDetailRow(
              icon: Icons.calendar_month_outlined,
              text: item.when,
            ),
          if (item.location.isNotEmpty) ...[
            const SizedBox(height: 6),
            _BookingDetailRow(
              icon: Icons.location_on_outlined,
              text: item.location,
            ),
          ],
          if (item.total > 0) ...[
            const SizedBox(height: 6),
            _BookingDetailRow(
              icon: Icons.payments_outlined,
              text: 'EGP ${item.total.toStringAsFixed(0)}',
            ),
          ],
          if (item.status == 'pending')
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: Text(
                LensLocalizations.text(
                  'Review the brief, then accept or chat with the client.',
                ),
                style: const TextStyle(color: Color(0xFF8E8B84), fontSize: 12),
              ),
            ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: _VendorContactChip(
                  icon: Icons.chat_bubble_outline_rounded,
                  label: 'Chat',
                  onTap: () => _openChat(context),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _VendorContactChip(
                  icon: Icons.call_outlined,
                  label: 'Call',
                  onTap: () => _call(context),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _VendorContactChip(
                  icon: Icons.message_outlined,
                  label: 'WhatsApp',
                  onTap: () => _whatsapp(context),
                ),
              ),
            ],
          ),
          if (acceptAction != null || decisionActions.isNotEmpty) ...[
            const SizedBox(height: 12),
            if (acceptAction != null)
              SizedBox(width: double.infinity, child: acceptAction),
            if (acceptAction != null && decisionActions.isNotEmpty)
              const SizedBox(height: 8),
            if (decisionActions.isNotEmpty)
              Wrap(spacing: 8, runSpacing: 8, children: decisionActions),
          ],
          if (moreActions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 8, children: moreActions),
          ],
        ],
      ),
    );
  }
}

class _RequestDetailBlock extends StatelessWidget {
  const _RequestDetailBlock({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            LensLocalizations.text(label),
            style: const TextStyle(
              color: LensColors.primary,
              fontWeight: FontWeight.w800,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            value,
            style: const TextStyle(
              color: Color(0xFFD0CBC3),
              height: 1.45,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

class _BookingDetailRow extends StatelessWidget {
  const _BookingDetailRow({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: LensColors.primary, size: 15),
        const SizedBox(width: 7),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(color: Color(0xFFD0CBC3), fontSize: 12),
          ),
        ),
      ],
    );
  }
}

class _VendorContactChip extends StatelessWidget {
  const _VendorContactChip({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF1A1B20),
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 42,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: const Color(0xFF303238)),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 15, color: LensColors.primary),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  LensLocalizations.text(label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: LensColors.cream,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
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

class _BookingAction extends StatelessWidget {
  const _BookingAction({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.highlighted = false,
    this.filled = false,
    this.prominent = false,
    this.color,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool highlighted;
  final bool filled;
  final bool prominent;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final fill = color ?? (highlighted ? LensColors.primary : LensColors.cream);
    if (filled) {
      return FilledButton.icon(
        onPressed: onTap,
        icon: Icon(icon, size: prominent ? 22 : 16),
        label: Text(LensLocalizations.text(label)),
        style: FilledButton.styleFrom(
          backgroundColor: fill,
          foregroundColor: Colors.white,
          minimumSize: prominent ? const Size.fromHeight(52) : const Size(0, 40),
          padding: EdgeInsets.symmetric(
            horizontal: prominent ? 18 : 12,
            vertical: prominent ? 14 : 8,
          ),
          textStyle: TextStyle(
            fontSize: prominent ? 16 : 12,
            fontWeight: FontWeight.w800,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(prominent ? 14 : 20),
          ),
        ),
      );
    }

    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(icon, size: 15),
      label: Text(LensLocalizations.text(label)),
      style: OutlinedButton.styleFrom(
        foregroundColor: highlighted ? LensColors.primary : LensColors.cream,
        side: BorderSide(
          color: highlighted ? LensColors.primary : const Color(0xFF383A41),
        ),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        textStyle: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      ),
    );
  }
}

class _BookingItem {
  const _BookingItem({
    required this.id,
    required this.reference,
    required this.status,
    required this.statusLabel,
    required this.badge,
    required this.group,
    required this.when,
    required this.dateLabel,
    required this.timeLabel,
    required this.package,
    required this.location,
    required this.total,
    required this.counterpart,
    required this.role,
    this.photo,
    this.projectName = '',
    this.vendorId,
    this.clientId,
    this.vendor,
    this.phone,
    this.whatsapp,
    this.canChat = true,
    this.canAccept = false,
    this.canReject = false,
    this.projectType = '',
    this.clientBrief = '',
    this.notes = '',
    this.durationHours,
    this.projectDetails = const {},
    this.dispute,
    this.requiresDeliverables = true,
  });

  static String _projectNameOf(Map<String, dynamic> json) {
    for (final key in ['project_name', 'project', 'title']) {
      final value = json[key]?.toString().trim() ?? '';
      if (value.isNotEmpty && value.toLowerCase() != 'null') {
        return value;
      }
    }
    return '';
  }

  static String? _photoOf(
    Map<String, dynamic> json,
    Map<String, dynamic>? vendorJson,
  ) {
    final clientJson = json['client'] is Map
        ? Map<String, dynamic>.from(json['client'] as Map)
        : null;
    final sources = <dynamic>[
      json['photo'],
      clientJson?['avatar'],
      clientJson?['avatar_url'],
      clientJson?['profile_photo_url'],
    ];
    if (clientJson == null) {
      sources.addAll([
        vendorJson?['profile_photo_url'],
        vendorJson?['cover_url'],
      ]);
    }
    for (final raw in sources) {
      final value = raw?.toString().trim() ?? '';
      if (value.isNotEmpty && value.toLowerCase() != 'null') {
        return value;
      }
    }
    return null;
  }

  factory _BookingItem.fromJson(Map<String, dynamic> json) {
    final status = json['status']?.toString() ?? '';
    final group = json['group']?.toString() ?? _groupFor(status);
    final vendorJson = json['vendor'] is Map
        ? Map<String, dynamic>.from(json['vendor'] as Map)
        : null;
    return _BookingItem(
      id: json['id'] is int
          ? json['id'] as int
          : int.tryParse('${json['id']}') ?? 0,
      reference: json['reference']?.toString() ?? '',
      status: status,
      statusLabel: json['status_label']?.toString() ?? status,
      badge: json['badge']?.toString() ?? _badgeFor(group, status),
      group: group,
      when: json['when']?.toString() ?? '',
      dateLabel:
          json['date_label']?.toString() ?? json['when']?.toString() ?? '',
      timeLabel: json['time_label']?.toString() ?? '',
      package: json['package']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
      total: json['total'] is num
          ? (json['total'] as num).toDouble()
          : double.tryParse('${json['total']}') ?? 0,
      counterpart: json['counterpart']?.toString() ?? '',
      role: json['role']?.toString() ?? json['vendor_type']?.toString() ?? '',
      photo: _BookingItem._photoOf(json, vendorJson),
      projectName: _BookingItem._projectNameOf(json),
      vendorId: json['vendor_id'] is int
          ? json['vendor_id'] as int
          : int.tryParse('${json['vendor_id']}'),
      clientId: json['client_id'] is int
          ? json['client_id'] as int
          : int.tryParse('${json['client_id']}'),
      vendor: vendorJson == null ? null : VendorCard.fromJson(vendorJson),
      phone: _BookingItem._contactDigits(json['phone']),
      whatsapp: _BookingItem._contactDigits(json['whatsapp']),
      canChat: json['can_chat'] != false,
      canAccept:
          json['can_accept'] == true ||
          (json['can_accept'] == null &&
              status == 'pending' &&
              json['client_id'] != null),
      canReject:
          json['can_reject'] == true ||
          (json['can_reject'] == null &&
              status == 'pending' &&
              json['client_id'] != null),
      projectType: json['project_type']?.toString() ?? '',
      clientBrief: json['client_brief']?.toString() ?? '',
      notes: json['notes']?.toString() ?? '',
      durationHours: json['duration_hours'] is num
          ? (json['duration_hours'] as num).toDouble()
          : double.tryParse('${json['duration_hours']}'),
      projectDetails: _BookingItem._detailsOf(json['project_details']),
      dispute: _BookingItem._disputeOf(json['dispute']),
      requiresDeliverables:
          json['requires_deliverables'] != false &&
          json['escrow_on_checkin'] != true,
    );
  }

  static Map<String, String> _detailsOf(dynamic raw) {
    if (raw is! Map) {
      return const {};
    }
    final out = <String, String>{};
    raw.forEach((key, value) {
      final label = key.toString().trim();
      if (label.isEmpty || value == null) {
        return;
      }
      final text = value.toString().trim();
      if (text.isEmpty || text.toLowerCase() == 'null') {
        return;
      }
      out[label.replaceAll('_', ' ')] = text;
    });
    return out;
  }

  static String? _contactDigits(dynamic value) {
    final digits = ContactLaunch.digits(value?.toString());
    return digits.isEmpty ? null : digits;
  }

  final int id;
  final String reference;
  final String status;
  final String statusLabel;
  final String badge;
  final String group;
  final String when;
  final String dateLabel;
  final String timeLabel;
  final String package;
  final String location;
  final double total;
  final String counterpart;
  final String role;
  final String? photo;
  final String projectName;
  String get displayProject {
    final name = projectName.trim();
    if (name.isNotEmpty && name.toLowerCase() != 'null') {
      return name;
    }
    final pack = package.trim();
    if (pack.isNotEmpty) {
      return '${pack[0].toUpperCase()}${pack.substring(1)} session';
    }
    return 'Creative session';
  }

  final int? vendorId;
  final int? clientId;
  final VendorCard? vendor;
  final String? phone;
  final String? whatsapp;
  final bool canChat;
  final bool canAccept;
  final bool canReject;
  final String projectType;
  final String clientBrief;
  final String notes;
  final double? durationHours;
  final Map<String, String> projectDetails;
  final Map<String, dynamic>? dispute;
  final bool requiresDeliverables;

  bool get canApproveAtAttendance =>
      !requiresDeliverables &&
      const {'accepted', 'checked_in', 'in_progress'}.contains(status);

  bool get hasRequestDetails =>
      clientBrief.trim().isNotEmpty ||
      projectType.trim().isNotEmpty ||
      notes.trim().isNotEmpty ||
      projectDetails.isNotEmpty ||
      package.trim().isNotEmpty ||
      location.trim().isNotEmpty;

  VendorCard get fallbackVendor {
    final name = counterpart.isEmpty ? 'Creator' : counterpart;
    final parts = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .toList();
    final initials = parts.isEmpty
        ? 'C'
        : parts
              .take(2)
              .map((part) => part.substring(0, 1).toUpperCase())
              .join();
    final slug = switch (role.toLowerCase()) {
      final value when value.contains('studio') => 'studio',
      final value when value.contains('video') => 'videographer',
      final value when value.contains('food') => 'food_stylist',
      _ => 'photographer',
    };
    return VendorCard(
      id: vendorId ?? id,
      displayName: name,
      vendorTypeName: role,
      vendorType: slug,
      city: location.contains(',') ? location.split(',').first.trim() : 'Cairo',
      location: location,
      ratingAvg: 0,
      ratingCount: 0,
      badges: const [],
      coverUrl: photo,
      profilePhotoUrl: photo,
      initials: initials,
      tags: const [],
      startingFrom: total > 0 ? total : null,
      verified: true,
      latitude: null,
      longitude: null,
    );
  }

  /// Matches backend Booking::contactUnlockStatuses — cancel / deliver / approve / complete hide contact.
  bool get unlocksContact {
    const closed = {
      'cancelled',
      'rejected',
      'failed',
      'refunded',
      'delivered',
      'approved',
      'completed',
    };
    return status.isNotEmpty && !closed.contains(status);
  }

  bool get _disputeOpen {
    final state = dispute?['status']?.toString();
    return status == 'disputed' || state == 'open' || state == 'reviewing';
  }

  (Color, Color) get badgeColors {
    if (_disputeOpen) {
      return (LensColors.primary, LensColors.primary);
    }
    return switch (group) {
      'canceled' => (const Color(0xFFFF4D4F), const Color(0xFFFF4D4F)),
      'completed' => (const Color(0xFFD0CBC3), const Color(0xFFD0CBC3)),
      _ => (const Color(0xFF3D8B5F), const Color(0xFF3D8B5F)),
    };
  }

  static String _groupFor(String status) {
    return switch (status) {
      'cancelled' || 'rejected' || 'failed' || 'refunded' => 'canceled',
      'delivered' || 'approved' || 'completed' => 'completed',
      _ => 'upcoming',
    };
  }

  static String _badgeFor(String group, String status) {
    if (status == 'disputed') {
      return 'Disputed';
    }
    return switch (group) {
      'canceled' => 'Canceled',
      'completed' => 'Completed',
      _ => switch (status) {
        'pending' => 'Pending',
        'in_progress' => 'In progress',
        'in_revision' => 'In revision',
        _ => 'Confirmed',
      },
    };
  }

  static Map<String, dynamic>? _disputeOf(dynamic value) {
    if (value is! Map) {
      return null;
    }
    return Map<String, dynamic>.from(value);
  }
}

List<_BookingItem> _demoClient() {
  return [
    _BookingItem(
      id: 1,
      reference: 'LN-1003',
      status: 'accepted',
      statusLabel: 'Accepted',
      badge: 'Confirmed',
      group: 'upcoming',
      when: '20 Sep 2026 · 10:00',
      dateLabel: 'Saturday, Sep 20, 2026',
      timeLabel: '10:00 AM – 1:00 PM',
      package: 'half day',
      location: 'Cairo, Egypt',
      total: 1980,
      counterpart: 'Lana Mostafa',
      role: 'Food Stylist',
      projectName: 'Yasmin Hall wedding',
      photo: VendorPhotos.shots('food_stylist', 0).first,
      phone: '01011112233',
      whatsapp: '01011112233',
    ),
    _BookingItem(
      id: 2,
      reference: 'LN-1004',
      status: 'accepted',
      statusLabel: 'Accepted',
      badge: 'Confirmed',
      group: 'upcoming',
      when: '21 Sep 2026 · 14:00',
      dateLabel: 'Sunday, Sep 21, 2026',
      timeLabel: '2:00 PM – 5:00 PM',
      package: 'half day',
      location: 'Cairo, Egypt',
      total: 2200,
      counterpart: 'Ahmed Zaki',
      role: 'Photographer',
      projectName: 'Brand portraits',
      photo: VendorPhotos.cover('photographer', 2),
      phone: '01022223344',
      whatsapp: '01022223344',
    ),
    _BookingItem(
      id: 3,
      reference: 'LN-1005',
      status: 'accepted',
      statusLabel: 'Accepted',
      badge: 'Confirmed',
      group: 'upcoming',
      when: '23 Sep 2026 · 11:00',
      dateLabel: 'Tuesday, Sep 23, 2026',
      timeLabel: '11:00 AM – 3:00 PM',
      package: 'half day',
      location: 'Giza, Egypt',
      total: 2600,
      counterpart: 'Mariam Saad',
      role: 'Videographer',
      projectName: 'Product film',
      photo: VendorPhotos.cover('videographer', 1),
      phone: '01033334455',
      whatsapp: '01033334455',
    ),
    _BookingItem(
      id: 4,
      reference: 'LN-1001',
      status: 'completed',
      statusLabel: 'Completed',
      badge: 'Completed',
      group: 'completed',
      when: '12 Sep 2026 · 10:00',
      dateLabel: 'Saturday, Sep 12, 2026',
      timeLabel: '10:00 AM – 1:00 PM',
      package: 'half day',
      location: 'Cairo, Egypt',
      total: 1980,
      counterpart: 'Omar Fathy',
      role: 'Food Stylist',
      projectName: 'Kitchen menu recap',
      photo: VendorPhotos.cover('food_stylist', 1),
      phone: '01044445566',
      whatsapp: '01044445566',
    ),
    _BookingItem(
      id: 5,
      reference: 'LN-1006',
      status: 'cancelled',
      statusLabel: 'Cancelled',
      badge: 'Canceled',
      group: 'canceled',
      when: '5 Sep 2026 · 13:00',
      dateLabel: 'Friday, Sep 5, 2026',
      timeLabel: '1:00 PM – 4:00 PM',
      package: 'half day',
      location: 'Cairo, Egypt',
      total: 1600,
      counterpart: 'Sara Khaled',
      role: 'Food Photographer',
      projectName: 'Café launch',
      photo: VendorPhotos.cover('food_stylist', 2),
      phone: '01055556677',
      whatsapp: '01055556677',
    ),
  ];
}

List<_BookingItem> _demoVendor() {
  return [
    _BookingItem(
      id: 1,
      reference: 'LN-1003',
      status: 'pending',
      statusLabel: 'Pending acceptance',
      badge: 'Pending',
      group: 'upcoming',
      when: '11 Oct 2026 · 11:00',
      dateLabel: 'Sunday, Oct 11, 2026',
      timeLabel: '11:00 AM – 2:00 PM',
      package: 'half day',
      location: 'Zamalek rooftop, Cairo',
      total: 1980,
      counterpart: 'Sarah Bennett',
      role: 'Client',
      photo: 'https://lensapp.org/branding/hero-egypt-creators.jpg',
      clientId: 10,
      phone: '01011112233',
      whatsapp: '01011112233',
      canAccept: true,
      canReject: true,
      projectType: 'Weddings & Parties',
      clientBrief:
          'Rooftop couple portraits at golden hour. Soft natural light, 40 edited photos.',
      projectDetails: const {
        'style': 'Natural light',
        'deliverables': '40 edited photos',
      },
      durationHours: 6,
    ),
    _BookingItem(
      id: 2,
      reference: 'LN-1001',
      status: 'delivered',
      statusLabel: 'Delivered',
      badge: 'Completed',
      group: 'completed',
      when: '24 Sep 2026 · 10:00',
      dateLabel: 'Thursday, Sep 24, 2026',
      timeLabel: '10:00 AM – 4:00 PM',
      package: 'half day',
      location: 'Yasmin Hall, Cairo',
      total: 1980,
      counterpart: 'Sarah Bennett',
      role: 'Client',
      photo: 'https://lensapp.org/branding/hero-egypt-creators.jpg',
    ),
  ];
}
