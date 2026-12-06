import 'package:flutter/material.dart';
import 'package:lens/core/api/api_client.dart';
import 'package:lens/core/config.dart';
import 'package:lens/core/favorites_store.dart';
import 'package:lens/core/l10n/lens_localizations.dart';
import 'package:lens/core/models/home_data.dart';
import 'package:lens/core/session_store.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/core/widgets/brand_logo.dart';
import 'package:lens/core/widgets/support_header_button.dart';
import 'package:lens/core/vendor_photos.dart';
import 'package:lens/features/home/favorite_heart.dart';
import 'package:lens/features/home/filter_page.dart';
import 'package:lens/features/home/inbox.dart';
import 'package:lens/features/home/map_page.dart';
import 'package:lens/features/home/sort_page.dart';
import 'package:lens/features/home/vendor_profile_page.dart';
import 'package:lens/features/shell/app_shell.dart';

class CategoryListPage extends StatefulWidget {
  const CategoryListPage({
    super.key,
    required this.type,
    required this.home,
    this.vendors = const [],
    this.initialFilters,
    this.displayTitle,
    this.showRecommendations = false,
  });

  final VendorTypeItem type;
  final HomeData home;
  final List<VendorCard> vendors;
  final CategoryFilters? initialFilters;
  final String? displayTitle;
  final bool showRecommendations;

  @override
  State<CategoryListPage> createState() => _CategoryListPageState();
}

class _CategoryListPageState extends State<CategoryListPage> {
  late List<VendorCard> _allVendors;
  late List<VendorCard> _vendors;
  String _sort = 'recommended';
  int? _total;
  late CategoryFilters _filters;

  @override
  void initState() {
    super.initState();
    _filters = widget.initialFilters ?? const CategoryFilters();
    _allVendors = List<VendorCard>.from(widget.vendors);
    _vendors = _sorted(_applyFilters(_allVendors));
    if (LensConfig.useNetwork) {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final params = <String, String>{
        'vendor_type': widget.type.slug,
        'limit': '40',
        if (_filters.verifiedOnly) 'verified': '1',
      };
      final cities = _filters.cities.difference({'All Cities'});
      if (cities.length == 1) {
        final needle = cities.first.toLowerCase();
        for (final city in widget.home.cities) {
          final name = '${city['name_en'] ?? city['name'] ?? ''}'.toLowerCase();
          if (name == needle ||
              name.contains(needle) ||
              needle.contains(name)) {
            final id = city['id'];
            params['city_id'] = id is int ? '$id' : '$id';
            break;
          }
        }
      }
      final query = params.entries
          .map(
            (e) =>
                '${Uri.encodeQueryComponent(e.key)}=${Uri.encodeQueryComponent(e.value)}',
          )
          .join('&');
      final payload = await ApiClient().getJson('/app/vendors?$query');
      final vendors = (payload['vendors'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => VendorCard.fromJson(Map<String, dynamic>.from(item)))
          .toList();
      if (!mounted || vendors.isEmpty) {
        return;
      }
      setState(() {
        _allVendors = vendors;
        _total = _asCount(payload['total']) ?? vendors.length;
        _vendors = _sorted(_applyFilters(vendors));
      });
      FavoritesStore.instance.remember(vendors);
    } catch (_) {
      // Keep the Home snapshot when the listing API is offline.
    }
  }

  List<VendorCard> _applyFilters(List<VendorCard> input) {
    return input.where((vendor) {
      final types = _filters.services.difference({
        'All Types',
        'All Categories',
        'All Expertise',
      });
      final cuisines = _filters.accents.difference({
        'All Accents',
        'All Cuisines',
      });
      if (cuisines.isNotEmpty && vendor.filterTags.isNotEmpty) {
        final hit = cuisines.any((item) {
          final needle = item.toLowerCase();
          return vendor.filterTags.any(
            (tag) =>
                tag.contains(needle.replaceAll(' ', '-')) ||
                needle.contains(tag.replaceAll('-', ' ')),
          );
        });
        if (!hit) {
          return false;
        }
      }
      if (types.isNotEmpty) {
        final haystack = [
          ...vendor.tags,
          vendor.vendorTypeName,
          ...vendor.filterTags,
        ].map((item) => item.toLowerCase()).toList();
        final hit = types.any((service) {
          final needle = service.toLowerCase().replaceAll(' studio', '');
          return haystack.any(
            (item) => item.contains(needle) || needle.contains(item),
          );
        });
        if (!hit) {
          return false;
        }
      }
      final cities = _filters.cities.difference({'All Cities'});
      if (cities.isNotEmpty) {
        final location = '${vendor.city} ${vendor.location}'.toLowerCase();
        if (!cities.any((city) => location.contains(city.toLowerCase()))) {
          return false;
        }
      }
      final content = _filters.contentTypes.difference({'All Types'});
      if (content.isNotEmpty && vendor.filterTags.isNotEmpty) {
        final hit = content.any((item) {
          final needle = item.toLowerCase();
          return vendor.filterTags.any(
            (tag) =>
                tag.contains(needle.replaceAll(' ', '-')) ||
                needle.contains(tag.replaceAll('-', ' ')),
          );
        });
        if (!hit) {
          return false;
        }
      }
      final equipment = _filters.equipment.difference({'All Equipment'});
      if (equipment.isNotEmpty && vendor.filterTags.isNotEmpty) {
        final hit = equipment.any(
          (item) => vendor.filterTags.any(
            (tag) =>
                tag.contains(item.toLowerCase().replaceAll(' ', '-')) ||
                item.toLowerCase().contains(tag.replaceAll('-', ' ')),
          ),
        );
        if (!hit) {
          return false;
        }
      }
      if (widget.type.slug == 'model' &&
          _filters.gender != 'All' &&
          vendor.filterTags.isNotEmpty) {
        final genderSlug = switch (_filters.gender) {
          'Women' => 'model-female',
          'Kids' => 'model-kids',
          _ => 'model-male',
        };
        final hasGender = vendor.filterTags.any(
          (tag) =>
              tag == 'model-male' ||
              tag == 'model-female' ||
              tag == 'model-kids',
        );
        if (hasGender && !vendor.filterTags.contains(genderSlug)) {
          return false;
        }
      }
      final price = vendor.startingFrom;
      if (price != null && !_filters.isDefaultPrice(widget.type.slug)) {
        if (price < _filters.price.start) {
          return false;
        }
        final openEnded = widget.type.slug == 'studio'
            ? _filters.price.end >= 2000
            : _filters.price.end >= 10000;
        if (!openEnded && price > _filters.price.end) {
          return false;
        }
      }
      if (_filters.minRating != null &&
          vendor.ratingAvg < _filters.minRating!) {
        return false;
      }
      if (_filters.verifiedOnly && !vendor.verified) {
        return false;
      }
      return true;
    }).toList();
  }

  void _selectModelGender(String gender) {
    var age = _filters.age;
    var height = _filters.height;
    if (gender == 'Kids') {
      age = const RangeValues(0, 17);
      if (height.start >= 140) {
        height = const RangeValues(80, 160);
      }
    } else if (_filters.gender == 'Kids') {
      if (age.end.round() <= 17) {
        age = const RangeValues(18, 50);
      }
      if (height.start.round() < 140) {
        height = const RangeValues(140, 190);
      }
    }
    setState(() {
      // Tap again to clear back to All.
      final next = _filters.gender == gender ? 'All' : gender;
      _filters = _filters.copyWith(gender: next, age: age, height: height);
      _vendors = _sorted(_applyFilters(_allVendors));
    });
  }

  Future<void> _openMap() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            MapPage(type: widget.type, home: widget.home, vendors: _vendors),
      ),
    );
  }

  Future<void> _openFilters() async {
    final result = await Navigator.of(context).push<CategoryFilters>(
      MaterialPageRoute(
        builder: (_) => FilterPage(
          title: widget.displayTitle ?? widget.type.label,
          vendorTypeSlug: widget.type.slug,
          initial: _filters,
          catalog: widget.home.filterCatalog,
        ),
      ),
    );
    if (!mounted || result == null) {
      return;
    }
    setState(() {
      _filters = result;
      _vendors = _sorted(_applyFilters(_allVendors));
      _total = _vendors.length;
    });
    if (LensConfig.useNetwork) {
      _load();
    }
  }

  List<VendorCard> _sorted(List<VendorCard> input) => sortVendors(input, _sort);

  Future<void> _openSort() async {
    final isStudio = widget.type.slug == 'studio';
    final result = await Navigator.of(context).push<SortResult>(
      MaterialPageRoute(
        builder: (_) => SortPage(
          initial: _sort,
          initialPrice: _filters.price,
          priceMin: isStudio ? 0 : (widget.type.slug == 'model' ? 500 : 0),
          priceMax: isStudio ? 2000 : 10000,
        ),
      ),
    );
    if (!mounted || result == null) {
      return;
    }
    setState(() {
      _sort = result.sort;
      if (result.price != null) {
        _filters = _filters.copyWith(price: result.price);
      }
      _vendors = _sorted(_applyFilters(_allVendors));
      _total = _vendors.length;
    });
  }

  @override
  Widget build(BuildContext context) {
    final home = widget.home;
    final count = _total ?? _vendors.length;
    final categoryTitle = widget.displayTitle ?? widget.type.label;
    final localizedCategoryTitle = LensLocalizations.text(categoryTitle);
    return Scaffold(
      backgroundColor: LensColors.charcoal,
      bottomNavigationBar: AppShell.navBar(context, index: 0),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 12, 0),
              child: Row(
                textDirection: TextDirection.ltr,
                children: [
                  const Expanded(child: BrandHeader()),
                  IconButton(
                    onPressed: () =>
                        AppShell.openTab(context, AppShell.searchIndex),
                    icon: const Icon(Icons.search, color: LensColors.cream),
                  ),
                  const SupportHeaderButton(),
                  if (home.on('notifications'))
                    IconButton(
                      onPressed: () => openNotifications(context, home),
                      icon: const Icon(
                        Icons.notifications_none_rounded,
                        color: LensColors.cream,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 4, 20, 8),
              child: Row(
                textDirection: TextDirection.ltr,
                children: [
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.chevron_left_rounded,
                      color: LensColors.cream,
                      size: 30,
                    ),
                  ),
                  Expanded(
                    child: Text(
                      LensLocalizations.text(
                        widget.displayTitle ?? widget.type.label,
                      ),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 26,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (widget.showRecommendations)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(18),
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF32190F), Color(0xFF1B1716)],
                    ),
                    border: Border.all(
                      color: LensColors.primary.withValues(alpha: 0.38),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.auto_awesome_rounded,
                        color: LensColors.primary,
                        size: 21,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              LensLocalizations.text('Recommended for you'),
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              LensLocalizations.text(
                                'Curated ${localizedCategoryTitle.toLowerCase()} based on your choices',
                              ),
                              style: const TextStyle(
                                color: Color(0xFFB9AFA7),
                                fontSize: 11,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (widget.type.slug == 'model')
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: Row(
                  children: [
                    for (
                      var i = 0;
                      i < CategoryFilters.genders.length;
                      i++
                    ) ...[
                      if (i > 0) const SizedBox(width: 8),
                      Expanded(
                        child: _ActionPill(
                          icon: switch (CategoryFilters.genders[i]) {
                            'Women' => Icons.female_rounded,
                            'Kids' => Icons.escalator_warning_rounded,
                            _ => Icons.male_rounded,
                          },
                          label: CategoryFilters.genders[i],
                          selected:
                              _filters.gender == CategoryFilters.genders[i],
                          onTap: () =>
                              _selectModelGender(CategoryFilters.genders[i]),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Row(
                children: [
                  Expanded(
                    child: _ActionPill(
                      icon: Icons.swap_vert_rounded,
                      label: LensLocalizations.text('Sort'),
                      onTap: _openSort,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ActionPill(
                      icon: Icons.tune_rounded,
                      label: LensLocalizations.text('Filter'),
                      onTap: _openFilters,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _ActionPill(
                      icon: Icons.location_on_outlined,
                      label: LensLocalizations.text('Map'),
                      onTap: _openMap,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 12, 8),
              child: Row(
                children: [
                  Text(
                    '$count $localizedCategoryTitle',
                    style: const TextStyle(
                      color: LensColors.slate,
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    onTap: _openSort,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 6,
                      ),
                      child: Row(
                        children: [
                          Text(
                            LensLocalizations.text(_sortLabel),
                            style: const TextStyle(
                              color: LensColors.primary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Icon(
                            Icons.expand_more_rounded,
                            color: LensColors.primary,
                            size: 20,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: _vendors.isEmpty
                  ? SingleChildScrollView(
                      padding: const EdgeInsets.all(28),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            width: 58,
                            height: 58,
                            decoration: BoxDecoration(
                              color: LensColors.primary.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: const Icon(
                              Icons.tune_rounded,
                              color: LensColors.primary,
                              size: 27,
                            ),
                          ),
                          const SizedBox(height: 16),
                          Text(
                            LensLocalizations.text('No exact matches yet'),
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const SizedBox(height: 7),
                          Text(
                            LensLocalizations.text(
                              'Try adjusting your choices and we’ll find more creatives for you.',
                            ),
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: LensColors.slate,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                          const SizedBox(height: 14),
                          TextButton.icon(
                            onPressed: _openFilters,
                            icon: const Icon(Icons.tune_rounded),
                            label: Text(
                              LensLocalizations.text('Adjust filters'),
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: LensColors.primary,
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 96),
                      itemCount: _vendors.length,
                      separatorBuilder: (_, __) =>
                          const Divider(color: Color(0xFF22242A), height: 28),
                      itemBuilder: (context, index) =>
                          _ListingRow(vendor: _vendors[index], home: home),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  String get _sortLabel => switch (_sort) {
    'rating' => 'Top rated',
    'reviews' => 'Best review',
    'location' => 'Location',
    'price_asc' => 'Price: low',
    'price_desc' => 'Price: high',
    _ => 'Recommended',
  };
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({
    required this.icon,
    required this.label,
    this.onTap,
    this.selected = false,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onTap;
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final accent = selected ? LensColors.primary : LensColors.cream;
    final body = Container(
      height: 48,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? const Color(0x22FF5A1F) : const Color(0xFF141518),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: selected ? LensColors.primary : const Color(0xFF2A2D34),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: accent, size: 18),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              LensLocalizations.text(label),
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: selected ? Colors.white : Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );

    if (onTap == null) {
      return body;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(18),
        child: body,
      ),
    );
  }
}

class _ListingRow extends StatelessWidget {
  const _ListingRow({required this.vendor, required this.home});

  final VendorCard vendor;
  final HomeData home;

  @override
  Widget build(BuildContext context) {
    final location = vendor.location.isEmpty ? vendor.city : vendor.location;

    return InkWell(
      onTap: () => openVendorProfile(context, vendor, home),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: SizedBox(
              width: 86,
              height: 86,
              child: _Thumb(
                url: vendor.coverUrl ?? vendor.profilePhotoUrl,
                typeSlug: vendor.vendorType,
                seed: vendor.id,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: ListenableBuilder(
                        listenable: SessionStore.instance,
                        builder: (context, _) => Text(
                          vendor.publicName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ),
                    if (vendor.verified) ...[
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.verified,
                        color: Color(0xFF3D8B5F),
                        size: 16,
                      ),
                    ],
                    const Spacer(),
                    FavoriteHeart(
                      vendor: vendor,
                      size: 20,
                      color: LensColors.slate,
                    ),
                  ],
                ),
                if (home.on('reviews')) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        color: Color(0xFFF5C451),
                        size: 16,
                      ),
                      const SizedBox(width: 2),
                      Text(
                        vendor.ratingAvg.toStringAsFixed(1),
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        '  (${vendor.ratingCount})',
                        style: const TextStyle(
                          color: LensColors.slate,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ],
                if (vendor.tags.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: vendor.tags.take(3).map((tag) {
                      return Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1A1B1F),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: const Color(0xFF2A2D34)),
                        ),
                        child: Text(
                          LensLocalizations.text(tag),
                          style: const TextStyle(
                            color: Color(0xFFD0CBC3),
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ],
                const SizedBox(height: 8),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      color: LensColors.slate,
                      size: 16,
                    ),
                    const SizedBox(width: 2),
                    Expanded(
                      child: Text(
                        location,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: LensColors.slate,
                          fontSize: 12,
                        ),
                      ),
                    ),
                    if (vendor.startingFrom != null)
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            LensLocalizations.text('Starting from'),
                            style: TextStyle(
                              color: LensColors.slate,
                              fontSize: 11,
                            ),
                          ),
                          Text(
                            _money(vendor.startingFrom!),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Thumb extends StatelessWidget {
  const _Thumb({required this.url, required this.typeSlug, required this.seed});

  final String? url;
  final String typeSlug;
  final int seed;

  @override
  Widget build(BuildContext context) {
    if (url == null || url!.isEmpty) {
      return Container(
        color: LensColors.graphite,
        alignment: Alignment.center,
        child: const Icon(
          Icons.photo_camera_outlined,
          color: LensColors.primary,
        ),
      );
    }

    return Image.network(
      url!,
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => Image.network(
        VendorPhotos.cover(typeSlug, seed),
        fit: BoxFit.cover,
        errorBuilder: (context, error, stackTrace) => Container(
          color: LensColors.graphite,
          alignment: Alignment.center,
          child: const Icon(
            Icons.photo_camera_outlined,
            color: LensColors.primary,
          ),
        ),
      ),
    );
  }
}

int? _asCount(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value);
  }
  return null;
}

String _money(double value) {
  final raw = value.round().toString();
  final buffer = StringBuffer('EGP ');
  for (var i = 0; i < raw.length; i++) {
    if (i > 0 && (raw.length - i) % 3 == 0) {
      buffer.write(',');
    }
    buffer.write(raw[i]);
  }
  return buffer.toString();
}
