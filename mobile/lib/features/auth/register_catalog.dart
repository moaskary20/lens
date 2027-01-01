class CatalogOption {
  const CatalogOption({required this.id, required this.label});

  final String id;
  final String label;
}

class RegisterFieldSpec {
  const RegisterFieldSpec({
    required this.key,
    required this.type,
    required this.label,
    this.placeholder,
    this.helper,
    this.prefix,
    this.options = const [],
  });

  factory RegisterFieldSpec.fromJson(Map<String, dynamic> json) {
    return RegisterFieldSpec(
      key: json['key']?.toString() ?? '',
      type: json['type']?.toString() ?? 'text',
      label: json['label']?.toString() ?? '',
      placeholder: json['placeholder']?.toString(),
      helper: json['helper']?.toString(),
      prefix: json['prefix']?.toString(),
      options: RegisterCatalog.optionsOf(json['options']),
    );
  }

  final String key;
  final String type;
  final String label;
  final String? placeholder;
  final String? helper;
  final String? prefix;
  final List<CatalogOption> options;

  bool get isList =>
      type == 'tags' || type == 'multi' || type == 'choice' || type == 'select';
}

class PricingModelSpec {
  const PricingModelSpec({
    required this.id,
    required this.name,
    this.fields = const [],
  });

  factory PricingModelSpec.fromJson(Map<String, dynamic> json) {
    return PricingModelSpec(
      id: json['id']?.toString() ?? json['slug']?.toString() ?? '',
      name:
          json['name']?.toString() ??
          json['slug']?.toString() ??
          'Pricing model',
      fields: (json['fields'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map(
            (item) =>
                RegisterFieldSpec.fromJson(Map<String, dynamic>.from(item)),
          )
          .where((item) => item.key.isNotEmpty)
          .toList(),
    );
  }

  final String id;
  final String name;
  final List<RegisterFieldSpec> fields;
}

class VendorTypeSpec {
  const VendorTypeSpec({
    required this.slug,
    required this.label,
    required this.profileTitle,
    required this.profileDescription,
    this.pricingModelName,
    this.fields = const [],
    this.pricing = const [],
    this.pricingModels = const [],
  });

  factory VendorTypeSpec.fromJson(Map<String, dynamic> json) {
    final slug = json['slug']?.toString() ?? '';
    final pricing = (json['pricing'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map(
          (item) => RegisterFieldSpec.fromJson(Map<String, dynamic>.from(item)),
        )
        .where((item) => item.key.isNotEmpty)
        .toList();
    final fields = (json['fields'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map(
          (item) => RegisterFieldSpec.fromJson(Map<String, dynamic>.from(item)),
        )
        .where((item) => item.key.isNotEmpty)
        .where((field) {
          if (slug != 'reels') {
            return true;
          }
          return field.key != 'extras.tiktok_url' &&
              field.label.trim().toLowerCase() != 'tiktok sample link';
        })
        .toList();
    final models = (json['pricing_models'] as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map(
          (item) => PricingModelSpec.fromJson(Map<String, dynamic>.from(item)),
        )
        .where((item) => item.id.isNotEmpty)
        .toList();
    return VendorTypeSpec(
      slug: slug,
      label: json['label']?.toString() ?? json['name']?.toString() ?? '',
      profileTitle: json['profile_title']?.toString() ?? 'Type profile',
      profileDescription: json['profile_description']?.toString() ?? '',
      pricingModelName: json['pricing_model']?.toString(),
      fields: fields,
      pricing: pricing,
      pricingModels: models.isNotEmpty
          ? models
          : [
              if (pricing.isNotEmpty)
                PricingModelSpec(
                  id: json['pricing_model_id']?.toString() ?? 'default',
                  name: json['pricing_model']?.toString() ?? 'Pricing model',
                  fields: pricing,
                ),
            ],
    );
  }

  final String slug;
  final String label;
  final String profileTitle;
  final String profileDescription;
  final String? pricingModelName;
  final List<RegisterFieldSpec> fields;
  final List<RegisterFieldSpec> pricing;
  final List<PricingModelSpec> pricingModels;

  List<PricingModelSpec> get resolvedModels {
    if (pricingModels.isNotEmpty) {
      return pricingModels;
    }
    if (pricing.isEmpty) {
      return const [];
    }
    return [
      PricingModelSpec(
        id: slug,
        name: pricingModelName ?? 'Assigned model',
        fields: pricing,
      ),
    ];
  }
}

class RegisterCatalog {
  const RegisterCatalog({
    this.cities = const [],
    this.banks = const [],
    this.telecoms = const [],
    this.vendorTypes = const [],
    this.typeSpecs = const [],
  });

  factory RegisterCatalog.fromBootstrap(Map<String, dynamic> json) {
    // Prefer full governorates list for Home governorate on register/profile.
    final governorates = optionsOf(
      json['governorates'],
      idKey: 'id',
      labelKey: 'name',
    );
    final cities = optionsOf(json['cities'], idKey: 'id', labelKey: 'name');
    return RegisterCatalog(
      cities: governorates.isNotEmpty ? governorates : cities,
      banks: optionsOf(json['banks']),
      telecoms: optionsOf(json['telecom_wallets']),
      vendorTypes: optionsOf(
        json['vendor_types'],
        idKey: 'slug',
        labelKey: 'label',
        fallbackLabel: 'name',
      ),
      typeSpecs: (json['vendor_register'] as List<dynamic>? ?? const [])
          .whereType<Map>()
          .map(
            (item) => VendorTypeSpec.fromJson(Map<String, dynamic>.from(item)),
          )
          .where((item) => item.slug.isNotEmpty)
          .toList(),
    );
  }

  final List<CatalogOption> cities;
  final List<CatalogOption> banks;
  final List<CatalogOption> telecoms;
  final List<CatalogOption> vendorTypes;
  final List<VendorTypeSpec> typeSpecs;

  List<CatalogOption> get cityChoices =>
      cities.isNotEmpty ? cities : _fallbackCities;
  List<CatalogOption> get bankChoices =>
      banks.isNotEmpty ? banks : _fallbackBanks;
  List<CatalogOption> get telecomChoices =>
      telecoms.isNotEmpty ? telecoms : _fallbackTelecoms;

  /// Prefer full bootstrap `vendor_types` list from the API; fall back to register specs.
  List<CatalogOption> get typeChoices {
    if (vendorTypes.isNotEmpty) {
      return vendorTypes;
    }
    if (typeSpecs.isNotEmpty) {
      return typeSpecs
          .map((item) => CatalogOption(id: item.slug, label: item.label))
          .toList();
    }
    return _fallbackTypes;
  }

  VendorTypeSpec specFor(String? slug) {
    for (final item in typeSpecs) {
      if (item.slug == slug) {
        // For reels type, ensure specialties field is included
        if (slug == 'reels') {
          final fallback = _fallbackSpec(slug);
          final fallbackSpecialties = fallback.fields
              .where((f) => f.key == 'specialties')
              .toList();
          if (fallbackSpecialties.isNotEmpty) {
            final existingKeys = item.fields.map((f) => f.key).toSet();
            final mergedFields = [
              ...item.fields,
              ...fallbackSpecialties.where((f) => !existingKeys.contains(f.key)),
            ];
            return VendorTypeSpec(
              slug: item.slug,
              label: item.label,
              profileTitle: item.profileTitle,
              profileDescription: item.profileDescription,
              pricingModelName: item.pricingModelName,
              fields: mergedFields,
              pricing: item.pricing,
            );
          }
        }
        return item;
      }
    }
    return _fallbackSpec(slug);
  }

  /// Bloggers / instructors: Identity social links + followers (no Type profile gear).
  static bool isFollowersOnlyType(String? slug) {
    const ids = {
      'bloggers',
      'blogger',
      'instructor',
      'instructors',
      'influencer',
      'influencers',
    };
    return ids.contains((slug ?? '').toLowerCase());
  }

  static bool skipsTypeProfileStep(String? slug) {
    const typesWithoutProfileFields = {'voice', 'ai_motion'};
    final normalized = (slug ?? '').trim().toLowerCase();
    return isFollowersOnlyType(normalized) ||
        typesWithoutProfileFields.contains(normalized);
  }

  static List<CatalogOption> optionsOf(
    Object? raw, {
    String idKey = 'id',
    String labelKey = 'label',
    String? fallbackLabel,
  }) {
    return (raw as List<dynamic>? ?? const [])
        .whereType<Map>()
        .map((item) {
          final map = Map<String, dynamic>.from(item);
          final id = map[idKey]?.toString() ?? '';
          final label =
              map[labelKey]?.toString() ?? map[fallbackLabel]?.toString() ?? id;
          return CatalogOption(id: id, label: label);
        })
        .where((item) => item.id.isNotEmpty)
        .toList();
  }

  static VendorTypeSpec _fallbackSpec(String? slug) {
    return switch (slug) {
      'videographer' => const VendorTypeSpec(
        slug: 'videographer',
        label: 'Videographer',
        profileTitle: 'Videographer profile',
        profileDescription:
            'Choose primary specialties and write camera type, lights, lenses, and other equipments freely — shown on your public vendor profile.',
        fields: [
          RegisterFieldSpec(
            key: 'extras.video_quality',
            type: 'textarea',
            label: 'Camera type',
            placeholder:
                'Write freely — brands, models, kits, features, or notes',
          ),
          RegisterFieldSpec(
            key: 'extras.video_gear',
            type: 'textarea',
            label: 'Lights',
            placeholder:
                'Write freely — brands, models, kits, features, or notes',
          ),
          RegisterFieldSpec(
            key: 'extras.delivery_formats_notes',
            type: 'textarea',
            label: 'Lenses',
            placeholder:
                'Write freely — brands, models, kits, features, or notes',
          ),
          RegisterFieldSpec(
            key: 'extras.other_equipments',
            type: 'textarea',
            label: 'Other equipments',
            placeholder:
                'Write freely — brands, models, kits, features, or notes',
          ),
          RegisterFieldSpec(
            key: 'specialties',
            type: 'multi',
            label: 'Primary specialties',
            options: _specialties,
          ),
        ],
        pricing: _halfFullPricing,
      ),
      'reels' => const VendorTypeSpec(
        slug: 'reels',
        label: 'Mobile Reels Creator',
        profileTitle: 'Mobile Reels Creator profile',
        profileDescription:
            'Choose primary specialties, write mobile type, light type, and other equipments freely, and add samples under Previous projects.',
        fields: [
          RegisterFieldSpec(
            key: 'extras.mobile_type',
            type: 'textarea',
            label: 'Mobile type',
            placeholder:
                'Write freely — brands, models, kits, features, or notes',
          ),
          RegisterFieldSpec(
            key: 'extras.light_type',
            type: 'textarea',
            label: 'Light type',
            placeholder:
                'Write freely — brands, models, kits, features, or notes',
          ),
          RegisterFieldSpec(
            key: 'extras.other_equipments',
            type: 'textarea',
            label: 'Other equipments',
            placeholder:
                'Write freely — brands, models, kits, features, or notes',
          ),
          RegisterFieldSpec(
            key: 'extras.instagram_url',
            type: 'url',
            label: 'Instagram / Reels sample link',
          ),
          RegisterFieldSpec(
            key: 'specialties',
            type: 'multi',
            label: 'Primary specialties',
            options: _specialties,
          ),
        ],
        pricing: _halfFullPricing,
      ),
      'studio' => VendorTypeSpec(
        slug: 'studio',
        label: 'Studio',
        profileTitle: 'Studio profile',
        profileDescription:
            'Choose studio type and locations, then write features & equipment freely.',
        fields: [
          RegisterFieldSpec(
            key: 'filter.studio_type',
            type: 'multi',
            label: 'Studio Type',
            options: _studioTypes,
          ),
          RegisterFieldSpec(
            key: 'extras.studio_locations',
            type: 'multi',
            label: 'Locations',
            options: _studioLocations,
          ),
          const RegisterFieldSpec(
            key: 'extras.studio_features',
            type: 'textarea',
            label: 'Features & equipment',
            placeholder:
                'Write freely — brands, models, kits, features, or notes',
          ),
        ],
        pricing: const [
          RegisterFieldSpec(
            key: 'hourly_price',
            type: 'number',
            label: 'Price per hour per location',
            prefix: 'EGP',
          ),
        ],
      ),
      'model' => VendorTypeSpec(
        slug: 'model',
        label: 'Model',
        profileTitle: 'Model profile',
        profileDescription:
            'Choose size and write experience freely. Gender, category, age, height, and shoe size stay as search tags.',
        fields: [
          RegisterFieldSpec(
            key: 'filter.model_identity',
            type: 'choice',
            label: 'Gender',
            options: _modelGenders,
          ),
          RegisterFieldSpec(
            key: 'filter.model_category',
            type: 'multi',
            label: 'Category',
            options: _modelCategories,
          ),
          RegisterFieldSpec(
            key: 'filter.model_age',
            type: 'choice',
            label: 'Age Range',
            options: _modelAges,
          ),
          RegisterFieldSpec(
            key: 'filter.model_height',
            type: 'select',
            label: 'Height (cm)',
            options: _modelHeights,
          ),
          RegisterFieldSpec(
            key: 'filter.model_shoes',
            type: 'select',
            label: 'Shoes (EU)',
            options: _modelShoes,
          ),
          RegisterFieldSpec(
            key: 'extras.model_size',
            type: 'select',
            label: 'Size',
            options: _modelSizes,
          ),
          const RegisterFieldSpec(
            key: 'extras.model_experience_notes',
            type: 'textarea',
            label: 'Work experience',
            placeholder:
                'Write freely — brands, models, kits, features, or notes',
          ),
          const RegisterFieldSpec(
            key: 'extras.hair_color',
            type: 'text',
            label: 'Hair color',
          ),
          const RegisterFieldSpec(
            key: 'extras.eye_color',
            type: 'text',
            label: 'Eye color',
          ),
        ],
        pricing: _halfFullPricing,
      ),
      'ugc' => const VendorTypeSpec(
        slug: 'ugc',
        label: 'UGC Creator',
        profileTitle: 'UGC Creator profile',
        profileDescription:
            'Choose category, gender, age range, and language. Years of experience and About stay on Identity.',
        fields: [
          RegisterFieldSpec(
            key: 'filter.ugc_niche',
            type: 'multi',
            label: 'Category / Niche',
            options: _ugcNiches,
          ),
          RegisterFieldSpec(
            key: 'filter.ugc_gender',
            type: 'choice',
            label: 'Gender',
            options: _ugcGenders,
          ),
          RegisterFieldSpec(
            key: 'filter.ugc_age',
            type: 'choice',
            label: 'Age Range',
            options: _ugcAges,
          ),
          RegisterFieldSpec(
            key: 'filter.ugc_language',
            type: 'multi',
            label: 'Language',
            options: _ugcLanguages,
          ),
        ],
        pricing: [
          RegisterFieldSpec(
            key: 'per_video_price',
            type: 'number',
            label: 'Price per video',
            prefix: 'EGP',
          ),
        ],
      ),
      'voice' => const VendorTypeSpec(
        slug: 'voice',
        label: 'Voice Over',
        profileTitle: 'Voice Over profile',
        profileDescription: '',
        pricingModelName: 'Per minute',
        fields: [],
        pricing: [
          RegisterFieldSpec(
            key: 'per_minute_price',
            type: 'number',
            label: 'Price per minute',
            prefix: 'EGP',
            helper: 'Your rate for one minute of voice over.',
          ),
        ],
        pricingModels: [
          PricingModelSpec(
            id: 'per_minute',
            name: 'Per minute',
            fields: [
              RegisterFieldSpec(
                key: 'per_minute_price',
                type: 'number',
                label: 'Price per minute',
                prefix: 'EGP',
                helper: 'Your rate for one minute of voice over.',
              ),
            ],
          ),
          PricingModelSpec(
            id: 'per_video',
            name: 'Per video',
            fields: [
              RegisterFieldSpec(
                key: 'per_video_price',
                type: 'number',
                label: 'Price per video',
                prefix: 'EGP',
                helper: 'Your rate for one delivered video.',
              ),
            ],
          ),
        ],
      ),
      'food_stylist' => const VendorTypeSpec(
        slug: 'food_stylist',
        label: 'Food Stylist',
        profileTitle: 'Food Stylist profile',
        profileDescription:
            'Write expertise, content type, and add-ons freely. Cuisine and city stay as search tags.',
        fields: [
          RegisterFieldSpec(
            key: 'filter.food_cuisine',
            type: 'multi',
            label: 'Cuisine / Food Type',
            options: _foodCuisine,
          ),
          RegisterFieldSpec(
            key: 'filter.food_cities',
            type: 'multi',
            label: 'Egyptian Cities',
            options: _ugcCities,
          ),
          RegisterFieldSpec(
            key: 'extras.food_expertise_notes',
            type: 'textarea',
            label: 'Expertise & styling',
            placeholder:
                'Write freely — brands, models, kits, features, or notes',
          ),
          RegisterFieldSpec(
            key: 'extras.food_content_notes',
            type: 'textarea',
            label: 'Content type',
            placeholder:
                'Write freely — brands, models, kits, features, or notes',
          ),
          RegisterFieldSpec(
            key: 'extras.addon_notes',
            type: 'textarea',
            label: 'Add-on notes',
            placeholder:
                'Write freely — brands, models, kits, features, or notes',
          ),
        ],
        pricing: _halfFullPricing,
      ),
      _ => const VendorTypeSpec(
        slug: 'photographer',
        label: 'Photographer',
        profileTitle: 'Photographer profile',
        profileDescription:
            'Write your camera, lenses, lighting, and equipment extras freely — shown on your public vendor profile.',
        fields: [
          RegisterFieldSpec(
            key: 'extras.camera_type',
            type: 'textarea',
            label: 'Camera type',
            placeholder: 'Write freely — brands, models, kits, or notes',
          ),
          RegisterFieldSpec(
            key: 'extras.lenses_available',
            type: 'textarea',
            label: 'Lenses available',
            placeholder: 'Write freely — brands, models, kits, or notes',
          ),
          RegisterFieldSpec(
            key: 'extras.lighting_gear',
            type: 'textarea',
            label: 'Lighting gear',
            placeholder: 'Write freely — brands, models, kits, or notes',
          ),
          RegisterFieldSpec(
            key: 'extras.photo_extras',
            type: 'textarea',
            label: 'Equipments extras',
            placeholder: 'Write freely — brands, models, kits, or notes',
          ),
          RegisterFieldSpec(
            key: 'specialties',
            type: 'multi',
            label: 'Primary specialties',
            options: _specialties,
          ),
        ],
        pricing: _halfFullPricing,
      ),
    };
  }

  static const _fallbackCities = [
    CatalogOption(id: '1', label: 'Cairo'),
    CatalogOption(id: '2', label: 'Giza'),
    CatalogOption(id: '3', label: 'Alexandria'),
    CatalogOption(id: '4', label: 'Qalyubia'),
    CatalogOption(id: '5', label: 'Dakahlia'),
    CatalogOption(id: '6', label: 'Sharqia'),
    CatalogOption(id: '7', label: 'Gharbia'),
    CatalogOption(id: '8', label: 'Monufia'),
    CatalogOption(id: '9', label: 'Beheira'),
    CatalogOption(id: '10', label: 'Kafr El Sheikh'),
    CatalogOption(id: '11', label: 'Damietta'),
    CatalogOption(id: '12', label: 'Port Said'),
    CatalogOption(id: '13', label: 'Ismailia'),
    CatalogOption(id: '14', label: 'Suez'),
    CatalogOption(id: '15', label: 'North Sinai'),
    CatalogOption(id: '16', label: 'South Sinai'),
    CatalogOption(id: '17', label: 'Fayoum'),
    CatalogOption(id: '18', label: 'Beni Suef'),
    CatalogOption(id: '19', label: 'Minya'),
    CatalogOption(id: '20', label: 'Assiut'),
    CatalogOption(id: '21', label: 'Sohag'),
    CatalogOption(id: '22', label: 'Qena'),
    CatalogOption(id: '23', label: 'Luxor'),
    CatalogOption(id: '24', label: 'Aswan'),
    CatalogOption(id: '25', label: 'Red Sea'),
    CatalogOption(id: '26', label: 'New Valley'),
    CatalogOption(id: '27', label: 'Matrouh'),
  ];

  static const _fallbackBanks = [
    CatalogOption(id: 'Banque Misr', label: 'Banque Misr'),
    CatalogOption(
      id: 'National Bank of Egypt',
      label: 'National Bank of Egypt (NBE)',
    ),
    CatalogOption(id: 'CIB', label: 'Commercial International Bank (CIB)'),
  ];

  static const _fallbackTelecoms = [
    CatalogOption(id: 'vodafone', label: 'Vodafone Cash'),
    CatalogOption(id: 'orange', label: 'Orange Cash'),
    CatalogOption(id: 'etisalat', label: 'e& cash (Etisalat)'),
    CatalogOption(id: 'we', label: 'WE Pay'),
  ];

  static const _fallbackTypes = [
    CatalogOption(id: 'photographer', label: 'Photographer'),
    CatalogOption(id: 'videographer', label: 'Videographer'),
    CatalogOption(id: 'reels', label: 'Mobile Reels Creator'),
    CatalogOption(id: 'studio', label: 'Studio'),
    CatalogOption(id: 'model', label: 'Model'),
    CatalogOption(id: 'ugc', label: 'UGC Creator'),
    CatalogOption(id: 'food_stylist', label: 'Food Stylist'),
    CatalogOption(id: 'voice', label: 'Voice Over'),
    CatalogOption(id: 'bloggers', label: 'Influencers'),
    CatalogOption(id: 'instructor', label: 'Instructor'),
  ];

  static const _specialties = [
    CatalogOption(id: 'wedding', label: 'Wedding'),
    CatalogOption(id: 'product', label: 'Product'),
    CatalogOption(id: 'editorial', label: 'Editorial'),
    CatalogOption(id: 'corporate', label: 'Corporate'),
    CatalogOption(id: 'fnb', label: 'Food & drinks'),
    CatalogOption(id: 'events', label: 'Events'),
    CatalogOption(id: 'photosession', label: 'Personal photoshoot'),
  ];

  static const _primaryExtras = [
    CatalogOption(id: 'cinematic_video', label: 'Cinematic Video'),
    CatalogOption(id: 'drone_photography', label: 'Drone Photography'),
    CatalogOption(id: 'wedding_services', label: 'Wedding Services'),
    CatalogOption(id: 'raw-included', label: 'RAW unedited photos'),
    CatalogOption(id: 'retouching', label: 'High-end retouching'),
    CatalogOption(id: 'fast-delivery', label: 'Fast delivery 24-48h'),
  ];

  static const _deliveryFormats = [
    CatalogOption(id: '4K', label: '4K'),
    CatalogOption(id: 'ProRes', label: 'ProRes'),
    CatalogOption(id: 'MP4', label: 'MP4'),
    CatalogOption(id: 'Log', label: 'Log / Rec.709'),
  ];

  static const _videoQuality = [
    CatalogOption(id: '4k', label: '4K'),
    CatalogOption(id: 'hd', label: '1080p'),
    CatalogOption(id: 'vertical', label: 'Vertical / 9:16'),
  ];

  static const _videoGear = [
    CatalogOption(id: 'gimbal', label: 'Gimbal'),
    CatalogOption(id: 'drone', label: 'Drone'),
  ];

  static const _reelCreators = [
    CatalogOption(id: 'iphone', label: 'iPhone creator'),
    CatalogOption(id: 'android', label: 'Android creator'),
  ];

  static const _studioTypes = [
    CatalogOption(id: 'photo-studio', label: 'Photo Studio'),
    CatalogOption(id: 'video-studio', label: 'Video Studio'),
    CatalogOption(id: 'cyclorama', label: 'Cyclorama'),
  ];

  static const _studioLocations = [
    CatalogOption(id: 'Living Room', label: 'Living Room'),
    CatalogOption(id: 'Bedroom', label: 'Bedroom'),
    CatalogOption(id: 'Kitchen', label: 'Kitchen'),
    CatalogOption(id: 'Dining Room', label: 'Dining Room'),
    CatalogOption(id: 'Bathroom', label: 'Bathroom'),
    CatalogOption(id: 'Luxury Apartment', label: 'Luxury Apartment'),
    CatalogOption(id: "Kids' Room", label: "Kids' Room"),
    CatalogOption(id: 'Dressing Room', label: 'Dressing Room'),
    CatalogOption(id: 'Home Office', label: 'Home Office'),
    CatalogOption(id: 'Balcony & Terrace', label: 'Balcony & Terrace'),
    CatalogOption(id: 'Garden', label: 'Garden'),
    CatalogOption(id: 'Corporate Office', label: 'Corporate Office'),
    CatalogOption(id: 'Meeting Room', label: 'Meeting Room'),
    CatalogOption(id: 'Conference Room', label: 'Conference Room'),
    CatalogOption(id: 'Reception Area', label: 'Reception Area'),
    CatalogOption(id: 'Co-working Space', label: 'Co-working Space'),
    CatalogOption(id: 'Executive Office', label: 'Executive Office'),
    CatalogOption(id: 'Industrial Office', label: 'Industrial Office'),
    CatalogOption(
      id: 'Product Photography Studio',
      label: 'Product Photography Studio',
    ),
    CatalogOption(id: 'E-Commerce Studio', label: 'E-Commerce Studio'),
    CatalogOption(id: 'Fashion Studio', label: 'Fashion Studio'),
    CatalogOption(id: 'Beauty Studio', label: 'Beauty Studio'),
    CatalogOption(
      id: 'Jewellery Photography Setup',
      label: 'Jewellery Photography Setup',
    ),
    CatalogOption(
      id: 'Food Photography Kitchen',
      label: 'Food Photography Kitchen',
    ),
    CatalogOption(id: 'Restaurant Setup', label: 'Restaurant Setup'),
    CatalogOption(id: 'Café Setup', label: 'Café Setup'),
    CatalogOption(id: 'Retail Store Setup', label: 'Retail Store Setup'),
    CatalogOption(id: 'Supermarket Setup', label: 'Supermarket Setup'),
    CatalogOption(id: 'Rooftop', label: 'Rooftop'),
    CatalogOption(id: 'Private Garden', label: 'Private Garden'),
    CatalogOption(id: 'Swimming Pool', label: 'Swimming Pool'),
    CatalogOption(id: 'Beach Setup', label: 'Beach Setup'),
    CatalogOption(id: 'Farm', label: 'Farm'),
    CatalogOption(id: 'Industrial Warehouse', label: 'Industrial Warehouse'),
    CatalogOption(id: 'Villa', label: 'Villa'),
    CatalogOption(id: 'Luxury Hotel', label: 'Luxury Hotel'),
    CatalogOption(id: 'Poolside', label: 'Poolside'),
  ];

  static const _modelSizes = [
    CatalogOption(id: 'XS', label: 'XS'),
    CatalogOption(id: 'S', label: 'S'),
    CatalogOption(id: 'M', label: 'M'),
    CatalogOption(id: 'Large', label: 'Large'),
    CatalogOption(id: 'XL', label: 'XL'),
    CatalogOption(id: 'XXL', label: 'XXL'),
    CatalogOption(id: 'XXXL', label: 'XXXL'),
  ];

  static const _modelGenders = [
    CatalogOption(id: 'model-male', label: 'Men'),
    CatalogOption(id: 'model-female', label: 'Women'),
    CatalogOption(id: 'model-kids', label: 'Kids'),
  ];

  static const _modelCategories = [
    CatalogOption(id: 'fashion', label: 'Fashion'),
    CatalogOption(id: 'commercial', label: 'Commercial'),
    CatalogOption(id: 'acting', label: 'Acting'),
  ];

  static const kidsAgeIds = {
    'model-age-1-6',
    'model-age-7-12',
    'model-age-13-17',
    'ugc-age-1-6',
    'ugc-age-7-12',
    'ugc-age-13-17',
  };

  static const adultAgeIds = {
    'model-age-18-25',
    'model-age-26-35',
    'model-age-36-50',
    'ugc-age-17-25',
    'ugc-age-26-35',
    'ugc-age-36-50',
  };

  static const _modelAges = [
    CatalogOption(id: 'model-age-1-6', label: '1 - 6'),
    CatalogOption(id: 'model-age-7-12', label: '7 - 12'),
    CatalogOption(id: 'model-age-13-17', label: '13 - 17'),
    CatalogOption(id: 'model-age-18-25', label: '17 - 25'),
    CatalogOption(id: 'model-age-26-35', label: '26 - 35'),
    CatalogOption(id: 'model-age-36-50', label: '36 - 50'),
    CatalogOption(id: 'model-age-50-plus', label: '50+'),
  ];

  static const _ugcGenders = [
    CatalogOption(id: 'ugc-gender-men', label: 'Men'),
    CatalogOption(id: 'ugc-gender-women', label: 'Women'),
    CatalogOption(id: 'ugc-gender-kids', label: 'Kids'),
  ];

  static const _ugcAges = [
    CatalogOption(id: 'ugc-age-1-6', label: '1 - 6'),
    CatalogOption(id: 'ugc-age-7-12', label: '7 - 12'),
    CatalogOption(id: 'ugc-age-13-17', label: '13 - 17'),
    CatalogOption(id: 'ugc-age-17-25', label: '17 - 25'),
    CatalogOption(id: 'ugc-age-26-35', label: '26 - 35'),
    CatalogOption(id: 'ugc-age-36-50', label: '36 - 50'),
  ];

  static const _ugcLanguages = [
    CatalogOption(id: 'ugc-language-arabic', label: 'Arabic'),
    CatalogOption(id: 'ugc-language-english', label: 'English'),
    CatalogOption(id: 'ugc-language-khaliji', label: 'Khaliji'),
  ];

  static bool isKidsGender(String? genderId) =>
      genderId == 'model-kids' || genderId == 'ugc-gender-kids';

  static bool isAdultGender(String? genderId) =>
      genderId == 'model-male' ||
      genderId == 'model-female' ||
      genderId == 'ugc-gender-men' ||
      genderId == 'ugc-gender-women';

  static List<CatalogOption> agesForGender(
    String? genderId, {
    List<CatalogOption>? source,
  }) {
    final useUgc = (genderId ?? '').startsWith('ugc-');
    final all = (source == null || source.isEmpty)
        ? (useUgc ? _ugcAges : _modelAges)
        : source;
    if (isKidsGender(genderId)) {
      return all.where((item) => kidsAgeIds.contains(item.id)).toList();
    }
    if (isAdultGender(genderId)) {
      return all.where((item) => adultAgeIds.contains(item.id)).toList();
    }
    return all;
  }

  static const kidsHeightIds = {
    'model-height-70-90',
    'model-height-90-110',
    'model-height-110-130',
    'model-height-130-150',
    'model-height-150-160',
  };

  static const adultHeightIds = {
    'model-height-150-160',
    'model-height-160-170',
    'model-height-170-180',
    'model-height-180-190',
    'model-height-190-200',
    'model-height-200-plus',
  };

  /// Kids EU sizes stay smaller; adults start around 35.
  static const kidsShoeMax = 35;
  static const adultShoeMin = 35;

  static bool isKidsAgeContext({String? genderId, String? ageId}) {
    if (ageId != null && ageId.isNotEmpty) {
      if (kidsAgeIds.contains(ageId)) {
        return true;
      }
      if (adultAgeIds.contains(ageId)) {
        return false;
      }
    }
    return isKidsGender(genderId);
  }

  static const kidsHeightLabels = {
    '70 - 90',
    '90 - 110',
    '110 - 130',
    '130 - 150',
    '150 - 160',
  };

  static const adultHeightLabels = {
    '150 - 160',
    '160 - 170',
    '170 - 180',
    '180 - 190',
    '190 - 200',
    '200+',
  };

  static List<CatalogOption> heightsForAge({
    String? genderId,
    String? ageId,
    List<CatalogOption>? source,
  }) {
    final all = (source == null || source.isEmpty) ? _modelHeights : source;
    final kids = isKidsAgeContext(genderId: genderId, ageId: ageId);
    final allowedIds = kids ? kidsHeightIds : adultHeightIds;
    final allowedLabels = kids ? kidsHeightLabels : adultHeightLabels;
    final filtered = all
        .where(
          (item) =>
              allowedIds.contains(item.id) ||
              allowedLabels.contains(item.label.trim()),
        )
        .toList();
    // Never return an empty select — fall back to the age-appropriate local catalog.
    if (filtered.isNotEmpty) {
      return filtered;
    }
    return _modelHeights.where((item) => allowedIds.contains(item.id)).toList();
  }

  static int? _shoeSizeNumber(String id) {
    final match = RegExp(r'model-shoe-(\d+)').firstMatch(id);
    if (match == null) {
      return null;
    }
    return int.tryParse(match.group(1)!);
  }

  static List<CatalogOption> shoesForAge({
    String? genderId,
    String? ageId,
    List<CatalogOption>? source,
  }) {
    final all = source ?? _modelShoes;
    final kids = isKidsAgeContext(genderId: genderId, ageId: ageId);
    return all.where((item) {
      if (item.id == 'model-shoe-45-plus') {
        return !kids;
      }
      final size = _shoeSizeNumber(item.id);
      if (size == null) {
        return true;
      }
      return kids ? size <= kidsShoeMax : size >= adultShoeMin;
    }).toList();
  }

  static const _modelHeights = [
    CatalogOption(id: 'model-height-70-90', label: '70 - 90'),
    CatalogOption(id: 'model-height-90-110', label: '90 - 110'),
    CatalogOption(id: 'model-height-110-130', label: '110 - 130'),
    CatalogOption(id: 'model-height-130-150', label: '130 - 150'),
    CatalogOption(id: 'model-height-150-160', label: '150 - 160'),
    CatalogOption(id: 'model-height-160-170', label: '160 - 170'),
    CatalogOption(id: 'model-height-170-180', label: '170 - 180'),
    CatalogOption(id: 'model-height-180-190', label: '180 - 190'),
    CatalogOption(id: 'model-height-190-200', label: '190 - 200'),
    CatalogOption(id: 'model-height-200-plus', label: '200+'),
  ];

  static const _modelTops = [
    CatalogOption(id: 's', label: 'S'),
    CatalogOption(id: 'm', label: 'M'),
    CatalogOption(id: 'l', label: 'L'),
  ];

  static const _modelPants = [
    CatalogOption(id: '30', label: '30'),
    CatalogOption(id: '32', label: '32'),
    CatalogOption(id: '34', label: '34'),
  ];

  static const _modelShoes = [
    CatalogOption(id: 'model-shoe-9', label: '9'),
    CatalogOption(id: 'model-shoe-10', label: '10'),
    CatalogOption(id: 'model-shoe-11', label: '11'),
    CatalogOption(id: 'model-shoe-12', label: '12'),
    CatalogOption(id: 'model-shoe-13', label: '13'),
    CatalogOption(id: 'model-shoe-14', label: '14'),
    CatalogOption(id: 'model-shoe-15', label: '15'),
    CatalogOption(id: 'model-shoe-16', label: '16'),
    CatalogOption(id: 'model-shoe-17', label: '17'),
    CatalogOption(id: 'model-shoe-18', label: '18'),
    CatalogOption(id: 'model-shoe-19', label: '19'),
    CatalogOption(id: 'model-shoe-20', label: '20'),
    CatalogOption(id: 'model-shoe-21', label: '21'),
    CatalogOption(id: 'model-shoe-22', label: '22'),
    CatalogOption(id: 'model-shoe-23', label: '23'),
    CatalogOption(id: 'model-shoe-24', label: '24'),
    CatalogOption(id: 'model-shoe-25', label: '25'),
    CatalogOption(id: 'model-shoe-26', label: '26'),
    CatalogOption(id: 'model-shoe-27', label: '27'),
    CatalogOption(id: 'model-shoe-28', label: '28'),
    CatalogOption(id: 'model-shoe-29', label: '29'),
    CatalogOption(id: 'model-shoe-30', label: '30'),
    CatalogOption(id: 'model-shoe-31', label: '31'),
    CatalogOption(id: 'model-shoe-32', label: '32'),
    CatalogOption(id: 'model-shoe-33', label: '33'),
    CatalogOption(id: 'model-shoe-34', label: '34'),
    CatalogOption(id: 'model-shoe-35', label: '35'),
    CatalogOption(id: 'model-shoe-36', label: '36'),
    CatalogOption(id: 'model-shoe-37', label: '37'),
    CatalogOption(id: 'model-shoe-38', label: '38'),
    CatalogOption(id: 'model-shoe-39', label: '39'),
    CatalogOption(id: 'model-shoe-40', label: '40'),
    CatalogOption(id: 'model-shoe-41', label: '41'),
    CatalogOption(id: 'model-shoe-42', label: '42'),
    CatalogOption(id: 'model-shoe-43', label: '43'),
    CatalogOption(id: 'model-shoe-44', label: '44'),
    CatalogOption(id: 'model-shoe-45-plus', label: '45+'),
  ];

  static const _ugcNiches = [
    CatalogOption(id: 'beauty', label: 'Beauty'),
    CatalogOption(id: 'fashion', label: 'Fashion'),
    CatalogOption(id: 'food', label: 'Food & Beverages'),
  ];

  static const _ugcCities = [
    CatalogOption(id: 'cairo', label: 'Cairo'),
    CatalogOption(id: 'alexandria', label: 'Alexandria'),
    CatalogOption(id: 'giza', label: 'Giza'),
  ];

  static const _ugcContent = [
    CatalogOption(id: 'reels', label: 'Reels'),
    CatalogOption(id: 'stories', label: 'Stories'),
    CatalogOption(id: 'tiktok', label: 'TikTok'),
  ];

  static const _foodExpertise = [
    CatalogOption(id: 'recipe', label: 'Recipe development'),
    CatalogOption(id: 'styling', label: 'Food styling'),
    CatalogOption(id: 'props', label: 'Props'),
  ];

  static const _foodCuisine = [
    CatalogOption(id: 'egyptian', label: 'Egyptian'),
    CatalogOption(id: 'levantine', label: 'Levantine'),
    CatalogOption(id: 'pastry', label: 'Pastry'),
  ];

  static const _halfFullPricing = [
    RegisterFieldSpec(
      key: 'half_day_price',
      type: 'number',
      label: 'Half-day price (6 hours)',
      prefix: 'EGP',
      helper: 'Your rate for a 6-hour booking.',
    ),
    RegisterFieldSpec(
      key: 'full_day_price',
      type: 'number',
      label: 'Full-day price (12 hours)',
      prefix: 'EGP',
      helper: 'Your rate for a 12-hour booking.',
    ),
  ];
}
