import 'package:lens/core/models/home_data.dart';
import 'package:lens/features/home/book_draft.dart';

class BookProjectField {
  const BookProjectField({
    required this.key,
    required this.label,
    required this.options,
    this.required = true,
  });

  final String key;
  final String label;
  final List<String> options;
  final bool required;
}

class BookProjectCatalog {
  const BookProjectCatalog._();

  static const shootTypeVendorSlugs = {
    'photographer',
    'videographer',
    'reels',
    'ugc',
    'voice',
    'model',
    'bloggers',
    'ai_motion',
    'food_stylist',
  };

  static const shootTypeOptions = [
    'Food & Drinks',
    'Weddings & Parties',
    'Products & E-Commerce',
    'Personal Shoot',
    'Events',
    'Corporate & Business',
    'Furniture',
    'Car Trading',
    'Fashion',
    'Jewellery & Accessories',
    'Export & Import',
    'Factories & Industrial',
    'Real Estate',
    'Interior Designs',
    'Hotels & Hospitality',
    'Gyms & Sport Clubs',
    'Medical & Healthcare',
    'Maternity & Newborn',
    'Graduation',
    'Pets',
    'Sports & Fitness',
    'Travel & Tourism',
    'Automotive',
    'Architecture & Interior Design',
    'Broadcast',
    'Talk',
  ];

  static bool usesShootType(String vendorType) => shootTypeVendorSlugs.contains(vendorType);

  /// Same shoot catalog, labeled Project type (voice / bloggers / AI motion).
  static const projectTypeLabelVendorSlugs = {
    'voice',
    'bloggers',
    'ai_motion',
  };

  static bool showsProjectType(String vendorType) => vendorType != 'studio';

  static String typeLabel(String vendorType) {
    if (projectTypeLabelVendorSlugs.contains(vendorType)) {
      return 'Project type';
    }
    if (usesShootType(vendorType)) {
      return 'Shoot type';
    }
    return 'Project type';
  }

  static List<String> typeOptions(String vendorType) {
    if (!showsProjectType(vendorType)) {
      return const [];
    }
    if (usesShootType(vendorType)) {
      return shootTypeOptions;
    }
    return const ['Brand Campaign', 'Product', 'Editorial', 'Social Content', 'Event', 'Personal'];
  }

  static const studioLocationOptions = [
    'Living Room',
    'Bedroom',
    'Kitchen',
    'Dining Room',
    'Bathroom',
    'Luxury Apartment',
    "Kids' Room",
    'Dressing Room',
    'Home Office',
    'Balcony & Terrace',
    'Garden',
    'Corporate Office',
    'Meeting Room',
    'Conference Room',
    'Reception Area',
    'Co-working Space',
    'Executive Office',
    'Industrial Office',
    'Product Photography Studio',
    'E-Commerce Studio',
    'Fashion Studio',
    'Beauty Studio',
    'Jewellery Photography Setup',
    'Food Photography Kitchen',
    'Restaurant Setup',
    'Café Setup',
    'Retail Store Setup',
    'Supermarket Setup',
    'Rooftop',
    'Private Garden',
    'Swimming Pool',
    'Beach Setup',
    'Farm',
    'Industrial Warehouse',
    'Villa',
    'Luxury Hotel',
    'Poolside',
  ];

  static List<BookProjectField> extraFields(String vendorType) {
    return switch (vendorType) {
      'photographer' => const [],
      'videographer' => const [],
      'reels' => const [],
      'studio' => const [
        BookProjectField(key: 'locations', label: 'Locations', options: studioLocationOptions),
        BookProjectField(key: 'hours', label: 'Hours needed', options: ['2 hours', '4 hours', '6 hours', '8 hours', '12 hours', 'Full day']),
      ],
      'model' => const [],
      'ugc' => const [],
      'food_stylist' => const [
        BookProjectField(key: 'cuisine', label: 'Cuisine / food type', options: ['Egyptian', 'Levantine', 'Pastry', 'Beverages', 'Mixed menu']),
      ],
      _ => const [],
    };
  }

  static List<BookPriceOption> pricesFor(VendorCard vendor, {List<BookPriceOption> remote = const []}) {
    if (remote.isNotEmpty) {
      return remote;
    }

    // Only real package columns — never invent half/full from startingFrom.
    final fromBackend = <BookPriceOption>[
      if ((vendor.hourlyPrice ?? 0) > 0)
        BookPriceOption(
          key: 'hourly',
          label: 'Price per hour per location',
          price: vendor.hourlyPrice!,
          durationHours: 1,
        ),
      if ((vendor.halfDayPrice ?? 0) > 0)
        BookPriceOption(
          key: 'half_day',
          label: 'Half-day price (6 hours)',
          price: vendor.halfDayPrice!,
          durationHours: 6,
        ),
      if ((vendor.fullDayPrice ?? 0) > 0)
        BookPriceOption(
          key: 'full_day',
          label: 'Full-day price (12 hours)',
          price: vendor.fullDayPrice!,
          durationHours: 12,
        ),
      if ((vendor.perVideoPrice ?? 0) > 0)
        BookPriceOption(
          key: 'per_video',
          label: 'Price per video',
          price: vendor.perVideoPrice!,
        ),
      if ((vendor.perMinutePrice ?? 0) > 0)
        BookPriceOption(
          key: 'per_minute',
          label: 'Price per minute',
          price: vendor.perMinutePrice!,
        ),
    ];
    return fromBackend;
  }
}
