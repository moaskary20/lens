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

    public static function typeLabel(string $vendorType): string
    {
        if (self::usesShootType($vendorType)) {
            return 'Shoot type';
        }

        return match ($vendorType) {
            'studio' => 'Studio use',
            'food_stylist' => 'Styling expertise',
            default => 'Project type',
        };
    }

    /**
     * @return list<string>
     */
    public static function typeOptions(string $vendorType): array
    {
        if (self::usesShootType($vendorType)) {
            return self::shootTypeOptions();
        }

        return match ($vendorType) {
            'studio' => ['Photo session', 'Video shoot', 'Podcast', 'Event / launch', 'Cyclorama'],
            'food_stylist' => ['Recipe development', 'Food styling', 'Food photography', 'Props & surfaces'],
            default => ['Brand Campaign', 'Product', 'Editorial', 'Social Content', 'Event', 'Personal'],
        };
    }

    /**
     * @return list<array{key: string, label: string, options: list<string>, required: bool}>
     */
    public static function extraFields(string $vendorType): array
    {
        return match ($vendorType) {
            'photographer' => [],
            'videographer' => [
                ['key' => 'runtime', 'label' => 'Runtime', 'options' => ['30–60 seconds', '1–3 minutes', '3–8 minutes', 'Full recap'], 'required' => true],
                ['key' => 'delivery_format', 'label' => 'Delivery format', 'options' => ['4K horizontal', 'Vertical 9:16', 'ProRes', 'Social cutdowns'], 'required' => true],
            ],
            'reels' => [
                ['key' => 'length', 'label' => 'Clip length', 'options' => ['15 seconds', '30 seconds', '60 seconds', 'Series of 3'], 'required' => true],
                ['key' => 'concept', 'label' => 'Concept', 'options' => ['Talking head', 'B-roll story', 'Product demo', 'Trend audio'], 'required' => true],
            ],
            'studio' => [
                ['key' => 'locations', 'label' => 'Locations', 'options' => self::studioLocationOptions(), 'required' => true],
                ['key' => 'hours', 'label' => 'Hours needed', 'options' => ['2 hours', '4 hours', '6 hours', 'Full day'], 'required' => true],
            ],
            'model' => [
                ['key' => 'look', 'label' => 'Look', 'options' => ['Commercial clean', 'Fashion editorial', 'Casual lifestyle', 'Fitness'], 'required' => true],
                ['key' => 'wardrobe', 'label' => 'Wardrobe', 'options' => ['Talent brings looks', 'Client provides', 'Mixed'], 'required' => false],
            ],
            'ugc' => [
                ['key' => 'platforms', 'label' => 'Posting platforms', 'options' => ['TikTok', 'Instagram', 'Both', 'Client will post'], 'required' => true],
                ['key' => 'content_type', 'label' => 'Content type', 'options' => ['Talking review', 'Unboxing', 'Lifestyle usage', 'Recipe / how-to'], 'required' => true],
            ],
            'food_stylist' => [
                ['key' => 'cuisine', 'label' => 'Cuisine / food type', 'options' => ['Egyptian', 'Levantine', 'Pastry', 'Beverages', 'Mixed menu'], 'required' => true],
                ['key' => 'dishes', 'label' => 'Number of dishes', 'options' => ['1–3 dishes', '4–6 dishes', 'Full menu'], 'required' => true],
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
