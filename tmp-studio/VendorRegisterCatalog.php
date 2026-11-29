<?php

namespace App\Support;

use App\Models\City;
use App\Models\FilterGroup;
use App\Models\FilterTag;
use App\Models\PricingModel;
use App\Models\VendorType;
use App\Support\BookProjectCatalog;
use App\Support\Finance;
use App\Support\VendorProfile;
use Illuminate\Support\Str;

class VendorRegisterCatalog
{
    /**
     * @return list<array<string, mixed>>
     */
    public static function types(): array
    {
        // Full active marketplace list (same source as bootstrap vendor_types), not feature-gated only.
        return VendorType::query()
            ->marketplace()
            ->with(['pricingModel.fields' => fn ($query) => $query->orderBy('sort_order')])
            ->orderBy('sort_order')
            ->get()
            ->map(fn (VendorType $type): array => [
                'slug' => $type->slug,
                'label' => $type->name_en,
                'profile_title' => self::profileTitle($type->slug),
                'profile_description' => self::profileDescription($type->slug),
                'fields' => self::fieldsFor($type->slug),
                'pricing_model' => $type->pricingModel?->name_en,
                'pricing_model_id' => $type->pricingModel?->id,
                'pricing_models' => self::modelsFor($type),
                'pricing' => self::pricingFor($type),
            ])
            ->values()
            ->all();
    }

    /**
     * @return list<array<string, mixed>>
     */
    public static function fieldsFor(string $slug): array
    {
        if (VendorProfile::isFollowersOnlyType($slug)) {
            return [];
        }

        $fields = [];
        foreach (VendorProfile::filterProfileGroups($slug) as $group) {
            $options = self::optionsForGroup($group);
            // Single-pick dropdowns (not multi-select checklists).
            $singleChoice = $group->input_type === 'segment'
                || in_array($group->slug, ['model_identity', 'model_age', 'ugc_gender'], true);
            $fields[] = $singleChoice
                ? self::choice('filter.'.$group->slug, $group->name, $options)
                : self::multi('filter.'.$group->slug, $group->name, $options);
        }

        return array_merge($fields, self::extraFieldsFor($slug));
    }

    /**
     * Egyptian Cities / UGC City filters use every active governorate from cities.
     *
     * @return array<string, string>
     */
    protected static function optionsForGroup(FilterGroup $group): array
    {
        if (in_array($group->slug, ['food_cities', 'ugc_cities'], true)) {
            return self::governorateFilterOptions($group);
        }

        return $group->options
            ->mapWithKeys(fn (FilterTag $option): array => [$option->slug => $option->name_en])
            ->all();
    }

    /**
     * @return array<string, string>
     */
    protected static function governorateFilterOptions(FilterGroup $group): array
    {
        $prefix = $group->slug === 'ugc_cities' ? 'ugc-city-' : 'food-city-';
        $options = [];
        $sort = 0;

        foreach (City::query()->where('is_active', true)->orderBy('sort_order')->orderBy('name_en')->get() as $city) {
            $slug = $prefix.Str::slug($city->name_en);
            FilterTag::query()->updateOrCreate(
                ['slug' => $slug],
                [
                    'filter_group_id' => $group->id,
                    'name_en' => $city->name_en,
                    'name_ar' => filled($city->name_ar) ? $city->name_ar : $city->name_en,
                    'group_key' => $group->slug,
                    'is_active' => true,
                    'sort_order' => $sort++,
                ],
            );
            $options[$slug] = $city->name_en;
        }

        return $options;
    }

    /**
     * @return list<array<string, mixed>>
     */
    protected static function extraFieldsFor(string $slug): array
    {
        $gear = array_map(
            fn (string $key, string $label): array => self::textarea('extras.'.$key, $label),
            array_keys(VendorProfile::freeTextGearFieldsFor($slug)),
            array_values(VendorProfile::freeTextGearFieldsFor($slug)),
        );

        return match ($slug) {
            'photographer' => [
                ...$gear,
                self::multi('specialties', 'Primary specialties', VendorProfile::specialtyOptions()),
            ],
            'videographer' => $gear,
            'reels' => [
                ...$gear,
                self::url('extras.tiktok_url', 'TikTok sample link'),
                self::url('extras.instagram_url', 'Instagram / Reels sample link'),
                self::number('extras.standard_session_hours', 'Standard session length (hours)'),
            ],
            'studio' => [
                self::multi(
                    'extras.studio_locations',
                    'Locations',
                    collect(BookProjectCatalog::studioLocationOptions())
                        ->mapWithKeys(fn (string $label): array => [$label => $label])
                        ->all(),
                ),
                ...$gear,
            ],
            'model' => [
                ...$gear,
                self::text('extras.hair_color', 'Hair color'),
                self::text('extras.eye_color', 'Eye color'),
            ],
            'ugc' => $gear,
            'food_stylist' => $gear,
            default => $gear,
        };
    }

    /**
     * @return list<array<string, mixed>>
     */
    /**
     * @return list<array<string, mixed>>
     */
    public static function modelsFor(VendorType $type): array
    {
        return PricingModel::query()
            ->where('is_active', true)
            ->where(function ($query) use ($type): void {
                $query->where('vendor_type_id', $type->id)
                    ->orWhere('id', $type->pricing_model_id);
            })
            ->with(['fields' => fn ($query) => $query->orderBy('sort_order')])
            ->orderBy('sort_order')
            ->get()
            ->map(fn (PricingModel $model): array => [
                'id' => $model->id,
                'slug' => $model->slug,
                'name' => $model->name_en,
                'fields' => self::fieldsFromModel($model, $type->slug),
            ])
            ->values()
            ->all();
    }

    public static function pricingFor(VendorType $type): array
    {
        return $type->pricingModel
            ? self::fieldsFromModel($type->pricingModel, $type->slug)
            : [];
    }

    /**
     * @return list<array<string, mixed>>
     */
    public static function fieldsFromModel(PricingModel $model, string $slug): array
    {
        $fields = [];
        foreach ($model->fields as $field) {
            $fields[] = self::number(
                $field->statePath(),
                $field->label,
                Finance::currency(),
                $field->helper_text,
            );
        }

        return $fields;
    }

    public static function profileTitle(string $slug): string
    {
        return match ($slug) {
            'photographer' => 'Photographer profile',
            'videographer' => 'Videographer profile',
            'reels' => 'Mobile Reels Creator profile',
            'studio' => 'Studio profile',
            'model' => 'Model profile',
            'ugc' => 'UGC Creator profile',
            'food_stylist' => 'Food Stylist profile',
            'bloggers', 'blogger', 'instructor', 'instructors', 'influencer', 'influencers' => 'Social reach profile',
            default => 'Type profile',
        };
    }

    public static function profileDescription(string $slug): string
    {
        return match ($slug) {
            'photographer' => 'Write your camera, lenses, lighting, and equipment extras freely — shown on your public vendor profile.',
            'videographer' => 'Write camera type, lights, and lenses freely — shown on your public vendor profile.',
            'reels' => 'Write reel quality, gear, and setup freely, then add sample links.',
            'studio' => 'Write features, sets, amenities, and equipment freely. Studio type and area stay as search tags.',
            'model' => 'Write tops/waist and experience freely. Gender, category, age, height, and shoe size stay as search tags.',
            'ugc' => 'Write content capabilities and production notes freely. Niche and city stay as search tags.',
            'food_stylist' => 'Write expertise, content type, and add-ons freely. Cuisine and city stay as search tags.',
            'bloggers', 'blogger', 'instructor', 'instructors', 'influencer', 'influencers' => 'Enter Instagram, TikTok, and Facebook links with follower counts on Identity. No gear fields for this type.',
            default => 'Write your gear and capabilities freely — shown on your public vendor profile.',
        };
    }

    /**
     * @param  array<string, string>  $options
     * @return array<string, mixed>
     */
    protected static function multi(string $key, string $label, array $options): array
    {
        return [
            'key' => $key,
            'type' => 'multi',
            'label' => $label,
            'options' => collect($options)
                ->map(fn (string $label, string $id): array => ['id' => $id, 'label' => $label])
                ->values()
                ->all(),
        ];
    }

    /**
     * @param  array<string, string>  $options
     * @return array<string, mixed>
     */
    protected static function choice(string $key, string $label, array $options): array
    {
        return [
            'key' => $key,
            'type' => 'choice',
            'label' => $label,
            'options' => collect($options)
                ->map(fn (string $label, string $id): array => ['id' => $id, 'label' => $label])
                ->values()
                ->all(),
        ];
    }

    /**
     * @return array<string, mixed>
     */
    protected static function tags(string $key, string $label, string $placeholder = ''): array
    {
        return ['key' => $key, 'type' => 'tags', 'label' => $label, 'placeholder' => $placeholder];
    }

    /**
     * @return array<string, mixed>
     */
    protected static function text(string $key, string $label, string $placeholder = ''): array
    {
        return ['key' => $key, 'type' => 'text', 'label' => $label, 'placeholder' => $placeholder];
    }

    /**
     * @return array<string, mixed>
     */
    protected static function url(string $key, string $label): array
    {
        return ['key' => $key, 'type' => 'url', 'label' => $label];
    }

    /**
     * @return array<string, mixed>
     */
    protected static function textarea(string $key, string $label): array
    {
        return ['key' => $key, 'type' => 'textarea', 'label' => $label];
    }

    /**
     * @return array<string, mixed>
     */
    protected static function number(string $key, string $label, ?string $prefix = null, ?string $helper = null): array
    {
        return [
            'key' => $key,
            'type' => 'number',
            'label' => $label,
            'prefix' => $prefix,
            'helper' => $helper,
        ];
    }
}
