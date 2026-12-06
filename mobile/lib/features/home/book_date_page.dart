import 'package:flutter/material.dart';
import 'package:lens/core/api/api_client.dart';
import 'package:lens/core/config.dart';
import 'package:lens/core/l10n/lens_localizations.dart';
import 'package:lens/core/models/home_data.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/core/vendor_photos.dart';
import 'package:lens/core/widgets/brand_logo.dart';
import 'package:lens/core/widgets/support_header_button.dart';
import 'package:lens/features/home/book_draft.dart';
import 'package:lens/features/home/book_project_page.dart';
import 'package:lens/features/home/favorite_heart.dart';

class BookDatePage extends StatefulWidget {
  const BookDatePage({super.key, required this.vendor, required this.home});

  final VendorCard vendor;
  final HomeData home;

  @override
  State<BookDatePage> createState() => _BookDatePageState();
}

class _BookDatePageState extends State<BookDatePage> {
  static const _fallbackTimes = [
    '10:00 AM',
    '12:00 PM',
    '2:00 PM',
    '4:00 PM',
    '6:00 PM',
  ];
  static const _months = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];
  static const _monthShort = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];
  static const _weekShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  static const _dow = ['SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'];

  late DateTime _visible;
  late DateTime _selected;
  String _time = '10:00 AM → 12:00 PM';
  final List<_VendorSlot> _slots = [];
  bool _loadingSlots = false;
  String? _slotsError;
  int? _selectedSlotId;

  VendorCard get vendor => widget.vendor;
  bool get _live => LensConfig.useNetwork && vendor.id > 0;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _visible = DateTime(now.year, now.month);
    _selected = DateTime(now.year, now.month, now.day);
    _loadSlots();
  }

  String get _location {
    if (vendor.location.isNotEmpty) {
      return vendor.location;
    }
    return vendor.city.isEmpty ? 'Cairo, Egypt' : '${vendor.city}, Egypt';
  }

  String get _dateLabel {
    return '${LensLocalizations.text(_weekShort[_selected.weekday - 1])}, ${LensLocalizations.text(_monthShort[_selected.month - 1])} ${_selected.day}, ${_selected.year}';
  }

  DateTime get _scheduledAt {
    final slot = _selectedSlot ?? _selectedWindow;
    if (slot != null) {
      return slot.startsAt;
    }
    final parsed = _parseAmPm(_time);
    return DateTime(
      _selected.year,
      _selected.month,
      _selected.day,
      parsed.$1,
      parsed.$2,
    );
  }

  _VendorSlot? get _selectedWindow {
    for (final slot in _windowOptions) {
      if (slot.rangeLabel == _time) {
        return slot;
      }
    }
    return null;
  }

  (int, int) _parseAmPm(String label) {
    final match = RegExp(
      r'^(\d{1,2}):(\d{2})\s*(AM|PM)$',
      caseSensitive: false,
    ).firstMatch(label.trim());
    var hour = int.tryParse(match?.group(1) ?? '') ?? 10;
    final minute = int.tryParse(match?.group(2) ?? '') ?? 0;
    final meridiem = (match?.group(3) ?? 'AM').toUpperCase();
    if (meridiem == 'PM' && hour < 12) {
      hour += 12;
    }
    if (meridiem == 'AM' && hour == 12) {
      hour = 0;
    }
    return (hour, minute);
  }

  _VendorSlot? get _selectedSlot {
    for (final slot in _slots) {
      if (slot.id == _selectedSlotId) {
        return slot;
      }
    }
    return null;
  }

  List<_VendorSlot> get _slotsForSelectedDay {
    return _slots.where((slot) => _sameDay(slot.startsAt, _selected)).toList()
      ..sort((a, b) => a.startsAt.compareTo(b.startsAt));
  }

  /// Booking options match vendor weekly windows: From → To per open slot.
  List<_VendorSlot> get _windowOptions {
    if (_live) {
      return _slotsForSelectedDay;
    }
    return [
      for (final label in _fallbackTimes)
        _VendorSlot(
          id: 0,
          startsAt: _scheduledFromLabel(label),
          endsAt: _scheduledFromLabel(label).add(const Duration(hours: 2)),
        ),
    ];
  }

  DateTime _scheduledFromLabel(String label) {
    final parsed = _parseAmPm(label);
    return DateTime(
      _selected.year,
      _selected.month,
      _selected.day,
      parsed.$1,
      parsed.$2,
    );
  }

  String get _availabilityHint {
    if (_loadingSlots) {
      return 'Loading calendar…';
    }
    if (_slotsError != null) {
      return LensLocalizations.text(_slotsError!);
    }
    if (_live && _slots.isEmpty) {
      return 'No open slots right now';
    }
    if (_live &&
        _slots.any((slot) {
          final weekday = slot.startsAt.weekday;
          return weekday == DateTime.friday || weekday == DateTime.saturday;
        })) {
      return 'Available this weekend';
    }
    if (_live) {
      return '${_slots.length} open slot${_slots.length == 1 ? '' : 's'}';
    }
    return 'Available this weekend';
  }

  bool get _canContinue {
    if (_loadingSlots) {
      return false;
    }
    if (_live) {
      return _selectedSlot != null;
    }
    return _isAvailable(_selected);
  }

  bool _sameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _loadSlots() async {
    if (!_live) {
      setState(() {
        _slots.clear();
        _loadingSlots = false;
        _slotsError = null;
      });
      return;
    }
    setState(() {
      _loadingSlots = true;
      _slotsError = null;
    });
    try {
      final from = DateTime(_visible.year, _visible.month, 1);
      final to = DateTime(_visible.year, _visible.month + 2, 0, 23, 59, 59);
      final payload = await ApiClient().getJson(
        '/app/vendors/${vendor.id}/availability'
        '?from=${Uri.encodeComponent(from.toIso8601String())}'
        '&to=${Uri.encodeComponent(to.toIso8601String())}',
      );
      if (!mounted) {
        return;
      }
      final rows = payload['availabilities'] as List<dynamic>? ?? const [];
      final next = <_VendorSlot>[];
      for (final row in rows) {
        if (row is! Map) {
          continue;
        }
        final map = Map<String, dynamic>.from(row);
        final id = map['id'] is int
            ? map['id'] as int
            : int.tryParse('${map['id']}');
        final starts = DateTime.tryParse(map['starts_at']?.toString() ?? '');
        final ends = DateTime.tryParse(map['ends_at']?.toString() ?? '');
        if (id == null || starts == null || ends == null) {
          continue;
        }
        next.add(
          _VendorSlot(
            id: id,
            startsAt: starts.toLocal(),
            endsAt: ends.toLocal(),
          ),
        );
      }
      setState(() {
        _slots
          ..clear()
          ..addAll(next);
        _loadingSlots = false;
        _alignSelectionToSlots();
      });
    } catch (error) {
      if (!mounted) {
        return;
      }
      setState(() {
        _loadingSlots = false;
        _slotsError = error.toString().replaceFirst('ApiException: ', '');
        _slots.clear();
      });
    }
  }

  void _alignSelectionToSlots() {
    if (!_live) {
      return;
    }
    if (_slots.isEmpty) {
      _selectedSlotId = null;
      return;
    }
    final daySlots = _slotsForSelectedDay;
    if (daySlots.isEmpty) {
      final first = _slots.first;
      _selected = DateTime(
        first.startsAt.year,
        first.startsAt.month,
        first.startsAt.day,
      );
      _selectedSlotId = first.id;
      _time = first.rangeLabel;
      if (first.startsAt.month != _visible.month ||
          first.startsAt.year != _visible.year) {
        _visible = DateTime(first.startsAt.year, first.startsAt.month);
      }
      return;
    }
    _VendorSlot? match;
    for (final slot in daySlots) {
      if (slot.id == _selectedSlotId) {
        match = slot;
        break;
      }
    }
    final chosen = match ?? daySlots.first;
    _selectedSlotId = chosen.id;
    _time = chosen.rangeLabel;
  }

  bool _isAvailable(DateTime date) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final day = DateTime(date.year, date.month, date.day);
    if (day.isBefore(today)) {
      return false;
    }
    if (_live) {
      return _slots.any((slot) => _sameDay(slot.startsAt, day));
    }
    if (_sameDay(day, today)) {
      return true;
    }
    final seed = vendor.id + date.day;
    if (date.day == 13 || date.day == 20 || date.day == 23 || date.day == 27) {
      return false;
    }
    return seed % 5 != 0;
  }

  void _selectDay(DateTime date) {
    setState(() {
      _selected = DateTime(date.year, date.month, date.day);
      if (_live) {
        final daySlots = _slotsForSelectedDay;
        if (daySlots.isEmpty) {
          _selectedSlotId = null;
          return;
        }
        _selectedSlotId = daySlots.first.id;
        _time = daySlots.first.rangeLabel;
      }
    });
  }

  void _selectWindow(_VendorSlot slot) {
    setState(() {
      _selectedSlotId = slot.id == 0 ? null : slot.id;
      _time = slot.rangeLabel;
      if (!_live) {
        _selected = DateTime(
          slot.startsAt.year,
          slot.startsAt.month,
          slot.startsAt.day,
        );
      }
    });
  }

  void _continue() {
    if (!_canContinue) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            LensLocalizations.text(
              _live
                  ? 'Pick an open date and time from this creator’s calendar.'
                  : 'Pick an available date first.',
            ),
          ),
        ),
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BookProjectPage(
          draft: BookDraft(
            vendor: vendor,
            home: widget.home,
            dateLabel: _dateLabel,
            time: _time,
            scheduledAt: _scheduledAt,
            availabilityId: _selectedSlotId,
          ),
        ),
      ),
    );
  }

  List<DateTime> _cells() {
    final first = DateTime(_visible.year, _visible.month, 1);
    final leading = first.weekday % 7;
    final start = first.subtract(Duration(days: leading));
    final daysInMonth = DateTime(_visible.year, _visible.month + 1, 0).day;
    final total = ((leading + daysInMonth + 6) ~/ 7) * 7;
    return [for (var i = 0; i < total; i++) start.add(Duration(days: i))];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LensColors.charcoal,
      body: SafeArea(
        child: Column(
          children: [
            _header(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                children: [
                  _vendorCard(),
                  const SizedBox(height: 22),
                  Text(
                    LensLocalizations.text('Choose Your Date'),
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                      height: 1.1,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    LensLocalizations.text(
                      'Select an available date to see time slots',
                    ),
                    style: const TextStyle(
                      color: Color(0xFF8E8B84),
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _calendarCard(),
                  const SizedBox(height: 22),
                  _timesHeader(),
                  const SizedBox(height: 12),
                  _timeGrid(),
                  const SizedBox(height: 16),
                  _scheduleSummary(),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: SizedBox(
                height: 54,
                width: double.infinity,
                child: FilledButton(
                  onPressed: _canContinue ? _continue : null,
                  style: FilledButton.styleFrom(
                    backgroundColor: LensColors.primary,
                    disabledBackgroundColor: const Color(0xFF3A3A3E),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: const StadiumBorder(),
                  ),
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      Text(
                        LensLocalizations.text(
                          _loadingSlots ? 'Loading…' : 'Continue',
                        ),
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Align(
                        alignment: Alignment.centerRight,
                        child: Icon(Icons.chevron_right_rounded, size: 26),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
      child: Row(
        textDirection: TextDirection.ltr,
        children: [
          IconButton(
            tooltip: LensLocalizations.text('Back'),
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(
              Icons.chevron_left_rounded,
              color: LensColors.cream,
              size: 32,
            ),
          ),
          const Expanded(child: Center(child: BrandHeader(height: 36))),
          const SupportHeaderButton(),
          FavoriteHeart(vendor: vendor, size: 22),
          IconButton(
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(LensLocalizations.text('Profile link copied')),
                ),
              );
            },
            icon: const Icon(Icons.ios_share_rounded, color: LensColors.cream),
          ),
        ],
      ),
    );
  }

  Widget _vendorCard() {
    final photo =
        vendor.profilePhotoUrl ??
        VendorPhotos.portrait(vendor.vendorType, vendor.id);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 78,
          height: 78,
          decoration: BoxDecoration(
            color: LensColors.charcoal,
            borderRadius: BorderRadius.circular(18),
          ),
          clipBehavior: Clip.antiAlias,
          child: LensConfig.useNetwork
              ? Image.network(
                  photo,
                  fit: BoxFit.cover,
                  errorBuilder: (_, __, ___) => _photoFallback(),
                )
              : _photoFallback(),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Flexible(
                    child: Text(
                      vendor.displayName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        height: 1.15,
                      ),
                    ),
                  ),
                  if (vendor.verified) ...[
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.verified,
                      color: Color(0xFF3B82F6),
                      size: 18,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 3),
              Text(
                LensLocalizations.text(vendor.vendorTypeName),
                style: const TextStyle(
                  color: Color(0xFFB0ABA3),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(
                    Icons.location_on_outlined,
                    color: Color(0xFF8E8B84),
                    size: 14,
                  ),
                  const SizedBox(width: 2),
                  Expanded(
                    child: Text(
                      _location,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: Color(0xFF8E8B84),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
              if (widget.home.on('reviews')) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Icon(
                      Icons.star_rounded,
                      color: Color(0xFFF5C451),
                      size: 16,
                    ),
                    const SizedBox(width: 3),
                    Text(
                      '${vendor.ratingAvg.toStringAsFixed(1)}  (${vendor.ratingCount} ${LensLocalizations.text('reviews')})',
                      style: const TextStyle(
                        color: Color(0xFFB0ABA3),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 6),
              Row(
                children: [
                  Icon(
                    Icons.circle,
                    color: _live && _slots.isEmpty && !_loadingSlots
                        ? const Color(0xFF8E8B84)
                        : const Color(0xFF3DDC84),
                    size: 8,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      LensLocalizations.text(_availabilityHint),
                      style: TextStyle(
                        color: _live && _slots.isEmpty && !_loadingSlots
                            ? const Color(0xFF8E8B84)
                            : const Color(0xFF4ADE80),
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _photoFallback() {
    return ColoredBox(
      color: LensColors.graphite,
      child: Center(
        child: Text(
          vendor.initials,
          style: const TextStyle(
            color: LensColors.cream,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
    );
  }

  Widget _calendarCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      decoration: BoxDecoration(
        color: const Color(0xFF141416),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF242428)),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${LensLocalizations.text(_months[_visible.month - 1])} ${_visible.year}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
              _monthBtn(Icons.chevron_left_rounded, () {
                setState(
                  () => _visible = DateTime(_visible.year, _visible.month - 1),
                );
                _loadSlots();
              }),
              const SizedBox(width: 4),
              _monthBtn(Icons.chevron_right_rounded, () {
                setState(
                  () => _visible = DateTime(_visible.year, _visible.month + 1),
                );
                _loadSlots();
              }),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              for (final label in _dow)
                Expanded(
                  child: Text(
                    LensLocalizations.text(label),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Color(0xFF6B6B70),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.4,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          GridView.count(
            crossAxisCount: 7,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            childAspectRatio: 0.92,
            children: _cells().map(_dayCell).toList(),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _LegendDot(
                color: LensColors.primary,
                label: LensLocalizations.text('Selected'),
              ),
              SizedBox(width: 18),
              _LegendDot(
                color: LensColors.primary,
                label: LensLocalizations.text('Available'),
              ),
              SizedBox(width: 18),
              _LegendDot(
                color: Color(0xFF5C5F66),
                label: LensLocalizations.text('Unavailable'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _monthBtn(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 32,
        height: 32,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFF3A3A3E)),
        ),
        child: Icon(icon, color: LensColors.cream, size: 22),
      ),
    );
  }

  Widget _dayCell(DateTime date) {
    final inMonth = date.month == _visible.month;
    final available = inMonth && _isAvailable(date);
    final selected = inMonth && _sameDay(date, _selected);

    Color textColor = const Color(0xFF3A3A3E);
    if (inMonth && selected) {
      textColor = Colors.white;
    } else if (inMonth && available) {
      textColor = const Color(0xFFE8E4DC);
    } else if (inMonth) {
      textColor = const Color(0xFF5C5F66);
    }

    return GestureDetector(
      onTap: available ? () => _selectDay(date) : null,
      child: Center(
        child: Container(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected
                ? LensColors.primary
                : available
                ? const Color(0xFF2A1C14)
                : Colors.transparent,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '${date.day}',
                style: TextStyle(
                  color: textColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  height: 1,
                ),
              ),
              const SizedBox(height: 3),
              if (selected || available)
                Container(
                  width: 4,
                  height: 4,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: selected
                        ? const Color(0xFFFFE0C8)
                        : LensColors.primary,
                  ),
                )
              else
                const SizedBox(height: 4),
            ],
          ),
        ),
      ),
    );
  }

  Widget _timesHeader() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                LensLocalizations.text('Available Times'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                ),
              ),
              SizedBox(height: 4),
              Text(
                'Same From → To windows the creator opened',
                style: TextStyle(
                  color: Color(0xFF8E8B84),
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.location_on_outlined,
                color: Color(0xFF8E8B84),
                size: 14,
              ),
              const SizedBox(width: 4),
              Text(
                '$_location (GMT+2)',
                style: const TextStyle(
                  color: Color(0xFF8E8B84),
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _timeGrid() {
    final options = _windowOptions;
    if (_live && options.isEmpty) {
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 18),
        decoration: BoxDecoration(
          color: const Color(0xFF141416),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFF3A3A3E)),
        ),
        child: Text(
          LensLocalizations.text(
            _loadingSlots
                ? 'Checking open times…'
                : 'No open times on this day. Pick another available date.',
          ),
          style: const TextStyle(
            color: Color(0xFF8E8B84),
            fontSize: 13.5,
            height: 1.35,
          ),
        ),
      );
    }
    return Column(
      children: [
        for (var i = 0; i < options.length; i++) ...[
          if (i > 0) const SizedBox(height: 10),
          Builder(
            builder: (context) {
              final slot = options[i];
              final selected = _live
                  ? slot.id == _selectedSlotId
                  : slot.rangeLabel == _time;
              return GestureDetector(
                onTap: () => _selectWindow(slot),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? LensColors.primary
                        : const Color(0xFF141416),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: selected
                          ? LensColors.primary
                          : const Color(0xFF3A3A3E),
                      width: 1.2,
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          LensLocalizations.text('From'),
                          style: TextStyle(
                            color: selected
                                ? const Color(0xFF1A0E08)
                                : const Color(0xFF8E8B84),
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          slot.fromLabel,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: selected
                                ? const Color(0xFF1A0E08)
                                : const Color(0xFFE8E4DC),
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      Text(
                        '→',
                        style: TextStyle(
                          color: selected
                              ? const Color(0xFF1A0E08)
                              : const Color(0xFF8E8B84),
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Expanded(
                        flex: 2,
                        child: Text(
                          slot.toLabel,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: selected
                                ? const Color(0xFF1A0E08)
                                : const Color(0xFFE8E4DC),
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          LensLocalizations.text('To'),
                          textAlign: TextAlign.end,
                          style: TextStyle(
                            color: selected
                                ? const Color(0xFF1A0E08)
                                : const Color(0xFF8E8B84),
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _scheduleSummary() {
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 14),
      decoration: BoxDecoration(
        color: const Color(0xFF141416),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFF242428)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            LensLocalizations.text('Selected schedule'),
            style: const TextStyle(
              color: Color(0xFF8E8B84),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _meta(Icons.calendar_today_outlined, 'Date', _dateLabel),
              ),
              Expanded(child: _meta(Icons.access_time_rounded, 'Time', _time)),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            LensLocalizations.text(
              'Choose the package and price on the next step.',
            ),
            style: const TextStyle(
              color: Color(0xFF8E8B84),
              fontSize: 12.5,
              height: 1.35,
            ),
          ),
        ],
      ),
    );
  }

  Widget _meta(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: const Color(0xFF8E8B84), size: 18),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                LensLocalizations.text(label),
                style: const TextStyle(color: Color(0xFF8E8B84), fontSize: 12),
              ),
              Text(
                value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _VendorSlot {
  const _VendorSlot({
    required this.id,
    required this.startsAt,
    required this.endsAt,
  });

  final int id;
  final DateTime startsAt;
  final DateTime endsAt;

  String get fromLabel => _formatAmPm(startsAt);

  String get toLabel => _formatAmPm(endsAt);

  String get rangeLabel => '$fromLabel → $toLabel';

  String get label => rangeLabel;

  static String _formatAmPm(DateTime value) {
    final hour = value.hour;
    final minute = value.minute.toString().padLeft(2, '0');
    final h12 = hour % 12 == 0 ? 12 : hour % 12;
    final meridiem = hour >= 12 ? 'PM' : 'AM';
    return '$h12:$minute $meridiem';
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            color: Color(0xFF8E8B84),
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
