import 'package:lens/core/booked_vendors_store.dart';
import 'package:lens/core/session_store.dart';
import 'package:lens/core/support_shortcut.dart';

class HomeData {
  const HomeData({
    required this.features,
    required this.name,
    required this.logoUrl,
    required this.vendorTypes,
    this.categories = const [],
    required this.popular,
    required this.aiPrompt,
    required this.aiHelper,
    required this.searchPlaceholder,
    required this.tagline,
    required this.unreadNotifications,
    this.favoriteIds = const [],
    this.filterCatalog = const [],
    this.cities = const [],
    this.governorates = const [],
    this.banks = const [],
    this.telecomWallets = const [],
    this.vendorRegister = const [],
    this.policyPages = const [],
    this.slides = const [],
    this.voiceInput = true,
    this.moodboardMode = 'after_payment',
  });

  factory HomeData.fromJson(Map<String, dynamic> json) {
    final rawFeatures = json['features'];
    if (rawFeatures is Map && rawFeatures.containsKey('issue_reports')) {
      SupportShortcut.enabled = _asBool(rawFeatures['issue_reports']);
    }
    return HomeData(
      name: json['name']?.toString() ?? 'Lens',
      logoUrl: json['logo']?.toString(),
      features: Map<String, bool>.from(
        (json['features'] as Map? ?? const {}).map((key, value) => MapEntry('$key', _asBool(value))),
      ),
      vendorTypes: (json['vendor_types'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => VendorTypeItem.fromJson(Map<String, dynamic>.from(item)))
          .where((item) => item.slug.isNotEmpty)
          .toList(),
      categories: (json['categories'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => ProjectCategoryItem.fromJson(Map<String, dynamic>.from(item)))
          .where((item) => item.slug.isNotEmpty)
          .toList(),
      popular: (json['popular'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => PopularSection.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
      aiPrompt: json['ai_prompt']?.toString() ?? 'What will you create today?',
      aiHelper: json['ai_helper']?.toString() ??
          'Describe your idea and let AI find the right creatives for you.',
      searchPlaceholder: json['search_placeholder']?.toString() ??
          'Search photographers, studios, models...',
      tagline: json['tagline']?.toString() ?? 'Find. Book. Create.',
      unreadNotifications: _asInt(json['unread_notifications']),
      favoriteIds: (json['favorite_ids'] as List<dynamic>? ?? const [])
          .map((item) => item is int ? item : int.tryParse('$item') ?? 0)
          .where((id) => id > 0)
          .toList(),
      filterCatalog: (json['filter_catalog'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => FilterGroupItem.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
      cities: (json['cities'] as List<dynamic>? ?? const []).whereType<Map>().map(Map<String, dynamic>.from).toList(),
      governorates: (json['governorates'] as List<dynamic>? ?? const []).whereType<Map>().map(Map<String, dynamic>.from).toList(),
      banks: (json['banks'] as List<dynamic>? ?? const []).whereType<Map>().map(Map<String, dynamic>.from).toList(),
      telecomWallets: (json['telecom_wallets'] as List<dynamic>? ?? const []).whereType<Map>().map(Map<String, dynamic>.from).toList(),
      vendorRegister: (json['vendor_register'] as List<dynamic>? ?? const []).whereType<Map>().map(Map<String, dynamic>.from).toList(),
      policyPages: (json['policy_pages'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => PolicyPageItem.fromJson(Map<String, dynamic>.from(item)))
          .where((item) => item.slug.isNotEmpty && item.title.isNotEmpty)
          .toList(),
      slides: (json['slides'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => HomeSlide.fromJson(Map<String, dynamic>.from(item)))
          .where((item) => item.image.isNotEmpty && item.title.isNotEmpty)
          .toList(),
      voiceInput: json['voice_input_enabled'] != false,
      moodboardMode: json['moodboard_mode']?.toString() ?? 'after_payment',
    );
  }

  final Map<String, bool> features;
  final String name;
  final String? logoUrl;
  final List<VendorTypeItem> vendorTypes;
  final List<ProjectCategoryItem> categories;
  final List<PopularSection> popular;
  final String aiPrompt;
  final String aiHelper;
  final String searchPlaceholder;
  final String tagline;
  final int unreadNotifications;
  final List<int> favoriteIds;
  final List<FilterGroupItem> filterCatalog;
  final List<Map<String, dynamic>> cities;
  /// All active Egyptian governorates (registration / edit profile).
  final List<Map<String, dynamic>> governorates;
  final List<Map<String, dynamic>> banks;
  final List<Map<String, dynamic>> telecomWallets;
  final List<Map<String, dynamic>> vendorRegister;
  final List<PolicyPageItem> policyPages;
  final List<HomeSlide> slides;
  final bool voiceInput;
  final String moodboardMode;

  bool on(String key) => features[key] ?? false;
  bool get moodboardLocked => moodboardMode == 'after_payment';
  bool get moodboardOn => moodboardMode != 'off';

  Map<String, dynamic> get registerCatalog => {
        'vendor_types': vendorTypes.map((item) => {'slug': item.slug, 'label': item.label}).toList(),
        'cities': cities,
        'governorates': governorates.isNotEmpty ? governorates : cities,
        'banks': banks,
        'telecom_wallets': telecomWallets,
        'vendor_register': vendorRegister,
      };
}

class HomeSlide {
  const HomeSlide({
    required this.image,
    required this.kicker,
    required this.title,
    required this.body,
  });

  factory HomeSlide.fromJson(Map<String, dynamic> json) {
    return HomeSlide(
      image: json['image']?.toString() ?? '',
      kicker: json['kicker']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
    );
  }

  final String image;
  final String kicker;
  final String title;
  final String body;
}

class PolicyPageItem {
  const PolicyPageItem({
    required this.slug,
    required this.title,
    required this.body,
  });

  factory PolicyPageItem.fromJson(Map<String, dynamic> json) {
    return PolicyPageItem(
      slug: json['slug']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      body: json['body']?.toString() ?? '',
    );
  }

  final String slug;
  final String title;
  final String body;
}

class FilterGroupItem {
  const FilterGroupItem({
    required this.slug,
    required this.name,
    required this.scope,
    required this.inputType,
    this.vendorTypeSlugs = const [],
    this.options = const [],
  });

  factory FilterGroupItem.fromJson(Map<String, dynamic> json) {
    return FilterGroupItem(
      slug: json['slug']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      scope: json['scope']?.toString() ?? '',
      inputType: json['input_type']?.toString() ?? '',
      vendorTypeSlugs: (json['vendor_type_slugs'] as List<dynamic>? ?? const []).map((item) => '$item').toList(),
      options: (json['options'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => FilterOptionItem.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
    );
  }

  final String slug;
  final String name;
  final String scope;
  final String inputType;
  final List<String> vendorTypeSlugs;
  final List<FilterOptionItem> options;
}

class FilterOptionItem {
  const FilterOptionItem({required this.slug, required this.label});

  factory FilterOptionItem.fromJson(Map<String, dynamic> json) {
    return FilterOptionItem(
      slug: json['slug']?.toString() ?? '',
      label: json['label']?.toString() ?? json['name_en']?.toString() ?? '',
    );
  }

  final String slug;
  final String label;
}

class VendorTypeItem {
  const VendorTypeItem({required this.slug, required this.label, this.icon});

  factory VendorTypeItem.fromJson(Map<String, dynamic> json) {
    return VendorTypeItem(
      slug: json['slug']?.toString() ?? '',
      label: json['label']?.toString() ?? json['name']?.toString() ?? '',
      icon: json['icon']?.toString(),
    );
  }

  final String slug;
  final String label;
  final String? icon;
}

class ProjectCategoryItem {
  const ProjectCategoryItem({required this.slug, required this.label, this.icon, this.nameAr});

  factory ProjectCategoryItem.fromJson(Map<String, dynamic> json) {
    return ProjectCategoryItem(
      slug: json['slug']?.toString() ?? '',
      label: json['label']?.toString() ?? json['name']?.toString() ?? json['name_en']?.toString() ?? '',
      icon: json['icon']?.toString(),
      nameAr: json['name_ar']?.toString(),
    );
  }

  final String slug;
  final String label;
  final String? icon;
  final String? nameAr;
}

class PopularSection {
  const PopularSection({required this.slug, required this.title, required this.vendors});

  factory PopularSection.fromJson(Map<String, dynamic> json) {
    return PopularSection(
      slug: json['slug']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      vendors: (json['vendors'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map((item) => VendorCard.fromJson(Map<String, dynamic>.from(item)))
          .toList(),
    );
  }

  final String slug;
  final String title;
  final List<VendorCard> vendors;
}

class VendorCard {
  const VendorCard({
    required this.id,
    required this.displayName,
    required this.vendorTypeName,
    required this.vendorType,
    required this.city,
    required this.location,
    required this.ratingAvg,
    required this.ratingCount,
    required this.badges,
    required this.coverUrl,
    required this.profilePhotoUrl,
    required this.initials,
    required this.tags,
    required this.startingFrom,
    required this.verified,
    required this.latitude,
    required this.longitude,
    this.filterTags = const [],
    this.completedSessions = 0,
    this.assistedSessions = 0,
    this.yearsExperience = 0,
    this.clientSatisfaction = 0,
    this.halfDayPrice,
    this.fullDayPrice,
    this.hourlyPrice,
    this.perVideoPrice,
    this.perMinutePrice,
    this.instagramFollowers,
    this.tiktokFollowers,
    this.facebookFollowers,
  });

  factory VendorCard.fromJson(Map<String, dynamic> json) {
    final social = (json['social'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
    int? socialFollowers(String key) {
      for (final item in social) {
        final label = item['label']?.toString().toLowerCase() ?? '';
        if (label.contains(key)) {
          final raw = item['followers'];
          if (raw is num) {
            return raw.toInt();
          }
          return int.tryParse('$raw');
        }
      }
      return null;
    }

    return VendorCard(
      id: _asInt(json['id']),
      displayName: json['display_name']?.toString() ?? '',
      vendorTypeName: json['vendor_type_name']?.toString() ?? '',
      vendorType: json['vendor_type']?.toString() ?? '',
      city: json['city']?.toString() ?? '',
      location: json['location']?.toString() ?? '',
      ratingAvg: _asDouble(json['rating_avg']),
      ratingCount: _asInt(json['rating_count']),
      badges: (json['badges'] as List<dynamic>? ?? const []).map((item) => '$item').toList(),
      coverUrl: _mediaField(json['cover_url']),
      profilePhotoUrl: _mediaField(json['profile_photo_url']),
      initials: () {
        final fromApi = json['initials']?.toString().trim() ?? '';
        final fromName = vendorInitials(json['display_name']?.toString() ?? '');
        return fromName != 'L' ? fromName : (fromApi.isEmpty ? 'L' : fromApi);
      }(),
      tags: (json['tags'] as List<dynamic>? ?? const []).map((item) => '$item').where((item) => item.isNotEmpty).toList(),
      startingFrom: json['starting_from'] == null ? null : _asDouble(json['starting_from']),
      verified: json['verified'] == true || (json['badges'] as List<dynamic>? ?? const []).map((item) => '$item').contains('verified'),
      latitude: json['latitude'] == null ? null : _asDouble(json['latitude']),
      longitude: json['longitude'] == null ? null : _asDouble(json['longitude']),
      filterTags: (json['filter_tags'] as List<dynamic>? ?? const []).map((item) => '$item').toList(),
      completedSessions: _asInt(json['completed_sessions']),
      assistedSessions: _asInt(json['assisted_sessions']),
      yearsExperience: _asInt(json['years_experience']),
      clientSatisfaction: _asInt(json['client_satisfaction']),
      halfDayPrice: json['half_day_price'] == null ? null : _asDouble(json['half_day_price']),
      fullDayPrice: json['full_day_price'] == null ? null : _asDouble(json['full_day_price']),
      hourlyPrice: json['hourly_price'] == null ? null : _asDouble(json['hourly_price']),
      perVideoPrice: json['per_video_price'] == null ? null : _asDouble(json['per_video_price']),
      perMinutePrice: json['per_minute_price'] == null ? null : _asDouble(json['per_minute_price']),
      instagramFollowers: _followersForType(json, socialFollowers, 'instagram'),
      tiktokFollowers: _followersForType(json, socialFollowers, 'tiktok'),
      facebookFollowers: _followersForType(json, socialFollowers, 'facebook'),
    );
  }

  static int? _followersForType(
    Map<String, dynamic> json,
    int? Function(String key) socialFollowers,
    String network,
  ) {
    final slug = (json['vendor_type'] ?? json['vendor_type_slug'] ?? '').toString().toLowerCase();
    const followersOnly = {
      'bloggers',
      'blogger',
      'instructor',
      'instructors',
      'influencer',
      'influencers',
    };
    if (json['show_followers'] == false || !followersOnly.contains(slug)) {
      return null;
    }
    if (json['${network}_followers'] == null) {
      return socialFollowers(network);
    }
    return _asInt(json['${network}_followers']);
  }

  final int id;
  final String displayName;
  final String vendorTypeName;
  final String vendorType;
  final String city;
  final String location;
  final double ratingAvg;
  final int ratingCount;
  final List<String> badges;
  final String? coverUrl;
  final String? profilePhotoUrl;
  final String initials;
  final List<String> tags;
  final double? startingFrom;
  final bool verified;
  final double? latitude;
  final double? longitude;
  final List<String> filterTags;
  final int completedSessions;
  final int assistedSessions;
  final int yearsExperience;
  final int clientSatisfaction;
  final double? halfDayPrice;
  final double? fullDayPrice;
  final double? hourlyPrice;
  final double? perVideoPrice;
  final double? perMinutePrice;
  final int? instagramFollowers;
  final int? tiktokFollowers;
  final int? facebookFollowers;

  double get mapLatitude => latitude ?? LensCities.latitude(city);

  double get mapLongitude => longitude ?? LensCities.longitude(city);

  VendorCard withMedia({String? coverUrl, String? profilePhotoUrl}) {
    return VendorCard(
      id: id,
      displayName: displayName,
      vendorTypeName: vendorTypeName,
      vendorType: vendorType,
      city: city,
      location: location,
      ratingAvg: ratingAvg,
      ratingCount: ratingCount,
      badges: badges,
      coverUrl: coverUrl ?? this.coverUrl,
      profilePhotoUrl: profilePhotoUrl ?? this.profilePhotoUrl,
      initials: initials,
      tags: tags,
      startingFrom: startingFrom,
      verified: verified,
      latitude: latitude,
      longitude: longitude,
      filterTags: filterTags,
      completedSessions: completedSessions,
      assistedSessions: assistedSessions,
      yearsExperience: yearsExperience,
      clientSatisfaction: clientSatisfaction,
      halfDayPrice: halfDayPrice,
      fullDayPrice: fullDayPrice,
      hourlyPrice: hourlyPrice,
      perVideoPrice: perVideoPrice,
      perMinutePrice: perMinutePrice,
      instagramFollowers: instagramFollowers,
      tiktokFollowers: tiktokFollowers,
      facebookFollowers: facebookFollowers,
    );
  }

  /// First letter of the first name and last name (browse privacy).
  String get maskedName => maskVendorName(displayName);

  static List<String> vendorNameWords(String name) {
    return name
        .trim()
        .split(RegExp(r'\s+'))
        .map((part) => part.replaceAll(RegExp(r'[^A-Za-z\u0600-\u06FF]'), ''))
        .where((part) => part.isNotEmpty)
        .toList();
  }

  static String maskVendorWord(String word) {
    final first = word[0].toUpperCase();
    return word.length == 1 ? '$first.' : '$first••••';
  }

  static String maskVendorName(String name) {
    final words = vendorNameWords(name);
    if (words.isEmpty) {
      return 'C.';
    }
    if (words.length == 1) {
      return maskVendorWord(words.first);
    }
    return '${maskVendorWord(words.first)} ${maskVendorWord(words.last)}';
  }

  static String vendorInitials(String name) {
    final words = vendorNameWords(name);
    if (words.isEmpty) {
      return 'L';
    }
    final first = words.first[0].toUpperCase();
    if (words.length == 1) {
      return first;
    }
    return '$first${words.last[0].toUpperCase()}';
  }

  /// Browse / discovery name — full only after this client booked the vendor.
  String get publicName =>
      BookedVendorsStore.instance.has(id) ? displayName : maskedName;
}

class LensCities {
  const LensCities._();

  static (double, double) center(String? city) {
    return switch ((city ?? '').toLowerCase()) {
      'alexandria' => (31.2001, 29.9187),
      'giza' => (30.0131, 31.2089),
      _ => (30.0444, 31.2357),
    };
  }

  static double latitude(String? city) => center(city).$1;

  static double longitude(String? city) => center(city).$2;
}

String? _mediaField(Object? value) {
  final text = value?.toString().trim() ?? '';
  if (text.isEmpty || text.toLowerCase() == 'null') {
    return null;
  }
  return text;
}

bool _asBool(Object? value) {
  if (value == true || value == 1 || value == '1' || value == 'true') {
    return true;
  }
  return false;
}

int _asInt(Object? value) {
  if (value is int) {
    return value;
  }
  if (value is num) {
    return value.toInt();
  }
  if (value is String) {
    return int.tryParse(value) ?? double.tryParse(value)?.toInt() ?? 0;
  }
  return 0;
}

double _asDouble(Object? value) {
  if (value is num) {
    return value.toDouble();
  }
  if (value is String) {
    return double.tryParse(value) ?? 0;
  }
  return 0;
}
