import 'package:flutter/material.dart';
import 'package:lens/core/config.dart';
import 'package:lens/core/models/home_data.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/features/home/category_list_page.dart';
import 'package:lens/features/home/filter_page.dart';

class HomeCategoryEntry {
  const HomeCategoryEntry({
    required this.slug,
    required this.label,
    required this.icon,
    required this.type,
    this.filters,
  });

  final String slug;
  final String label;
  final IconData icon;
  final VendorTypeItem type;
  final CategoryFilters? filters;
}

class CategoryCatalog {
  const CategoryCatalog._();

  /// Exact Vendor Types from admin (`/api/app/bootstrap` → `vendor_types`).
  static List<HomeCategoryEntry> entries(List<VendorTypeItem> types) {
    final seen = <String>{};
    return [
      for (final type in types)
        if (type.slug.isNotEmpty && seen.add(type.slug))
          HomeCategoryEntry(
            slug: type.slug,
            label: type.label.isNotEmpty ? type.label : type.slug,
            icon: iconFor(type.slug, type.icon, type.label),
            type: type,
          ),
    ];
  }

  static IconData iconFor(String slug, [String? remote, String? label]) {
    final key = normalizeKey(slug);
    final labelKey = normalizeKey(label ?? '');
    final mapped = switch (key) {
      'photographer' => Icons.photo_camera_outlined,
      'videographer' => Icons.videocam_outlined,
      'reels' => Icons.phone_iphone,
      'model' => Icons.person_outline,
      'studio' => Icons.home_outlined,
      'ugc' => Icons.groups_2_outlined,
      'food_stylist' => Icons.restaurant,
      'ai_video' ||
      'ai_motion' ||
      'ai_and_motion_videos' ||
      'ai_motion_videos' ||
      'ai_videos_motion' ||
      'ai_videos_and_motion' =>
        Icons.auto_awesome_motion,
      'voice' ||
      'voive' ||
      'voiceover' ||
      'voice_over' ||
      'vo' ||
      'vo_voice_over' =>
        Icons.record_voice_over_rounded,
      'bloggers' ||
      'blogger' ||
      'influencer' ||
      'influencers' ||
      'bloggers_and_influencers' ||
      'blogers_and_infrance' ||
      'bloggers_and_infrance' =>
        Icons.campaign_outlined,
      _ => null,
    };
    if (mapped != null) {
      return mapped;
    }
    if (labelKey.contains('voice') || labelKey.contains('voive')) {
      return Icons.record_voice_over_rounded;
    }
    if (labelKey.contains('motion') ||
        (labelKey.contains('ai') && labelKey.contains('video'))) {
      return Icons.auto_awesome_motion;
    }
    if (labelKey.contains('blog') || labelKey.contains('influenc')) {
      return Icons.campaign_outlined;
    }
    return _iconFromName(remote) ?? Icons.category_outlined;
  }

  static String normalizeKey(String value) {
    return value
        .trim()
        .toLowerCase()
        .replaceAll('&', ' and ')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'_+'), '_')
        .replaceAll(RegExp(r'^_|_$'), '');
  }

  /// Same photo cards as the website (`/branding/categories/{slug}.jpg`).
  static String imageUrl(String slug, {String? label}) {
    final origin = LensConfig.apiBaseUrl.replaceFirst(RegExp(r'/api/?$'), '');
    final file = _imageFile(slug, label);
    return '$origin/branding/categories/$file.jpg';
  }

  static const _knownCategoryImages = {
    'photographer',
    'videographer',
    'reels',
    'studio',
    'model',
    'ugc',
    'food_stylist',
    'ai_motion',
    'voice',
    'bloggers',
  };

  static String _imageFile(String slug, [String? label]) {
    final key = normalizeKey(slug);
    final labelKey = normalizeKey(label ?? '');
    final mapped = switch (key) {
      'ai_video' ||
      'ai_motion' ||
      'ai_and_motion_videos' ||
      'ai_motion_videos' ||
      'ai_videos_motion' ||
      'ai_videos_and_motion' =>
        'ai_motion',
      'voice' ||
      'voive' ||
      'voiceover' ||
      'voice_over' ||
      'vo' ||
      'vo_voice_over' =>
        'voice',
      'bloggers' ||
      'blogger' ||
      'influencer' ||
      'influencers' ||
      'bloggers_and_influencers' ||
      'blogers_and_infrance' ||
      'bloggers_and_infrance' =>
        'bloggers',
      _ => key,
    };
    if (_knownCategoryImages.contains(mapped)) {
      return mapped;
    }
    if (labelKey.contains('voice') || labelKey.contains('voive')) {
      return 'voice';
    }
    if (labelKey.contains('motion') ||
        (labelKey.contains('ai') && labelKey.contains('video'))) {
      return 'ai_motion';
    }
    if (labelKey.contains('blog') || labelKey.contains('influenc')) {
      return 'bloggers';
    }
    return 'photographer';
  }

  static IconData? _iconFromName(String? name) {
    if (name == null || name.trim().isEmpty) {
      return null;
    }
    final key = normalizeKey(name);
    return switch (key) {
      'camera' || 'photo_camera' || 'photo' => Icons.photo_camera_outlined,
      'video' || 'videocam' || 'film' => Icons.videocam_outlined,
      'phone' || 'mobile' || 'reels' => Icons.phone_iphone,
      'person' || 'user' || 'model' => Icons.person_outline,
      'home' || 'studio' || 'building' => Icons.home_outlined,
      'users' || 'group' || 'groups' || 'ugc' => Icons.groups_2_outlined,
      'restaurant' || 'food' || 'utensils' => Icons.restaurant,
      'mic' || 'microphone' || 'voice' || 'record_voice_over' =>
        Icons.record_voice_over_rounded,
      'sparkles' ||
      'ai' ||
      'display' ||
      'auto_awesome' ||
      'auto_awesome_motion' ||
      'motion' =>
        Icons.auto_awesome_motion,
      'campaign' || 'megaphone' || 'influencer' || 'blogger' =>
        Icons.campaign_outlined,
      _ => null,
    };
  }

  static void open(BuildContext context, {required HomeData home, required HomeCategoryEntry category}) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => CategoryListPage(
          type: category.type,
          home: home,
          displayTitle: category.label,
          initialFilters: category.filters,
          vendors: home.popular
              .where((section) => section.slug == category.type.slug)
              .expand((section) => section.vendors)
              .toList(),
        ),
      ),
    );
  }
}

/// Image category card — same look as Search / website `.srch-type`.
class CategoryImageCard extends StatelessWidget {
  const CategoryImageCard({
    super.key,
    required this.slug,
    required this.label,
    required this.icon,
    required this.onTap,
    this.selected = false,
    this.width = 168,
    this.height = 96,
  });

  factory CategoryImageCard.fromEntry({
    Key? key,
    required HomeCategoryEntry category,
    required VoidCallback onTap,
    bool selected = false,
    double width = 168,
    double height = 96,
  }) {
    return CategoryImageCard(
      key: key,
      slug: category.slug,
      label: category.slug == 'ugc' ? 'UGC' : category.label,
      icon: category.icon,
      onTap: onTap,
      selected: selected,
      width: width,
      height: height,
    );
  }

  final String slug;
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool selected;
  final double width;
  final double height;

  @override
  Widget build(BuildContext context) {
    final imageUrl = CategoryCatalog.imageUrl(slug, label: label);
    final fallbackUrl = CategoryCatalog.imageUrl('photographer');
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected
                ? const Color(0xB3FF8A50)
                : const Color(0xFF2A2D34),
            width: selected ? 1.5 : 1,
          ),
          boxShadow: selected
              ? const [
                  BoxShadow(
                    color: Color(0x40FF8A50),
                    blurRadius: 0,
                    spreadRadius: 1,
                  ),
                ]
              : null,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(17),
          child: Stack(
            fit: StackFit.expand,
            children: [
              ColoredBox(
                color: const Color(0xFF141518),
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.cover,
                  alignment: Alignment.center,
                  errorBuilder: (_, __, ___) => Image.network(
                    fallbackUrl,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) => const ColoredBox(
                      color: Color(0xFF141518),
                    ),
                  ),
                ),
              ),
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0x2607080B),
                      Color(0xE007080B),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 10,
                right: 10,
                bottom: 10,
                child: Row(
                  children: [
                    Icon(icon, color: LensColors.primary, size: 15),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 12.5,
                          fontWeight: FontWeight.w800,
                          height: 1.15,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CategoryTile extends StatelessWidget {
  const CategoryTile({
    super.key,
    required this.category,
    required this.onTap,
  });

  final HomeCategoryEntry category;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xFF141518),
      borderRadius: BorderRadius.circular(8),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFF22242A)),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 4),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(category.icon, color: LensColors.primary, size: 23),
              const SizedBox(height: 2),
              Text(
                category.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: LensColors.cream,
                  fontSize: 10,
                  height: 1.05,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class CategoryGrid extends StatelessWidget {
  const CategoryGrid({
    super.key,
    required this.categories,
    required this.onOpen,
    this.shrinkWrap = false,
    this.physics,
    this.keyPrefix = 'category',
  });

  final List<HomeCategoryEntry> categories;
  final ValueChanged<HomeCategoryEntry> onOpen;
  final bool shrinkWrap;
  final ScrollPhysics? physics;
  final String keyPrefix;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: shrinkWrap,
      physics: physics,
      itemCount: categories.length,
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 4,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        mainAxisExtent: 60,
      ),
      itemBuilder: (context, index) {
        final category = categories[index];
        return CategoryTile(
          key: Key('$keyPrefix-${category.slug}'),
          category: category,
          onTap: () => onOpen(category),
        );
      },
    );
  }
}
