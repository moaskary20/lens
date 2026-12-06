import 'package:flutter/material.dart';
import 'package:lens/core/l10n/lens_localizations.dart';
import 'package:lens/core/models/home_data.dart';
import 'package:lens/core/theme/lens_colors.dart';
import 'package:lens/features/home/category_catalog.dart';

class HomeCategoriesSection extends StatelessWidget {
  const HomeCategoriesSection({
    super.key,
    required this.types,
    required this.home,
    this.onViewAll,
  });

  final List<VendorTypeItem> types;
  final HomeData home;
  final VoidCallback? onViewAll;

  @override
  Widget build(BuildContext context) {
    final categories = CategoryCatalog.entries(types);

    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 0, 10, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 0, 2, 6),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    LensLocalizations.text('Categories'),
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (onViewAll != null)
                  GestureDetector(
                    onTap: onViewAll,
                    child: Text(
                      LensLocalizations.text('View all'),
                      style: TextStyle(
                        color: LensColors.primary,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              const columns = 4;
              const gap = 6.0;
              const tileHeight = 60.0;
              final width = constraints.maxWidth;
              final tileWidth = (width - (gap * (columns - 1))) / columns;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: [
                  for (final category in categories)
                    SizedBox(
                      width: tileWidth,
                      height: tileHeight,
                      child: CategoryTile(
                        key: Key('home-category-${category.slug}'),
                        category: category,
                        onTap: () => CategoryCatalog.open(
                          context,
                          home: home,
                          category: category,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
