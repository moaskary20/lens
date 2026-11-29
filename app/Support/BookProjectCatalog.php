<?php

namespace App\Support;

class BookProjectCatalog
{
    /**
     * Vendor types that share the photographer Shoot type catalog.
     *
     * @return list<string>
     */
    public static function shootTypeVendorSlugs(): array
    {
        return [
            'photographer',
            'videographer',
            'reels',
            'ugc',
            'voice',
            'model',
            'bloggers',
            'ai_motion',
            'food_stylist',
        ];
    }

    /**
     * @return list<string>
     */
    public static function shootTypeOptions(): array
    {
        return [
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
    }

    /**
     * Studio booking + registration Locations options.
     *
     * @return list<string>
     */
    public static function studioLocationOptions(): array
    {
        return [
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
    }

    public static function usesShootType(string $vendorType): bool
    {
        return in_array($vendorType, self::shootTypeVendorSlugs(), true);
    }

    public static function showsProjectType(string $vendorType): bool
    {
        return $vendorType !== 'studio';
    }

    /**
     * Same shoot catalog, but labeled Project type instead of Shoot type.
     *
     * @return list<string>
     */
    public static function projectTypeLabelVendorSlugs(): array
    {
        return ['voice', 'bloggers', 'ai_motion'];
    }

    public static function typeLabel(string $vendorType): string
    {
        if (in_array($vendorType, self::projectTypeLabelVendorSlugs(), true)) {
            return 'Project type';
        }

        if (self::usesShootType($vendorType)) {
            return 'Shoot type';
        }

        return 'Project type';
    }

    /**
     * @return list<string>
     */
    public static function typeOptions(string $vendorType): array
    {
        if (! self::showsProjectType($vendorType)) {
            return [];
        }

        if (self::usesShootType($vendorType)) {
            return self::shootTypeOptions();
        }

        return ['Brand Campaign', 'Product', 'Editorial', 'Social Content', 'Event', 'Personal'];
    }

    /**
     * @return list<array{key: string, label: string, options: list<string>, required: bool}>
     */
    public static function extraFields(string $vendorType): array
    {
        return match ($vendorType) {
            'photographer' => [],
            'videographer' => [],
            'reels' => [],
            'studio' => [
                ['key' => 'locations', 'label' => 'Locations', 'options' => self::studioLocationOptions(), 'required' => true],
                ['key' => 'hours', 'label' => 'Hours needed', 'options' => ['2 hours', '4 hours', '6 hours', '8 hours', '12 hours', 'Full day'], 'required' => true],
            ],
            'model' => [],
            'ugc' => [],
            'food_stylist' => [
                ['key' => 'cuisine', 'label' => 'Cuisine / food type', 'options' => ['Egyptian', 'Levantine', 'Pastry', 'Beverages', 'Mixed menu'], 'required' => true],
            ],
            default => [],
        };
    }

    /**
     * @return list<string>
     */
    public static function timeSlots(): array
    {
        return ['10:00 AM', '12:00 PM', '2:00 PM', '4:00 PM', '6:00 PM'];
    }
}
