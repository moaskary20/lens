<?php

namespace App\Support;

use App\Models\PricingModel;
use App\Models\PricingModelField;
use App\Models\Vendor;
use App\Models\VendorType;
use Illuminate\Support\Collection;

class Pricing
{
    /**
     * @return array<string, array{label: string, package_type: string, unit: string, duration_hours: int|null, storage_key: string, helper_text: string}>
     */
    public static function templates(): array
    {
        return [
            'half_day_price' => [
                'label' => 'Half-day price (6 hours)',
                'package_type' => 'half_day',
                'unit' => 'session',
                'duration_hours' => 6,
                'storage_key' => 'half_day_price',
                'helper_text' => 'Vendor sets this amount. Client books a 6-hour package.',
            ],
            'full_day_price' => [
                'label' => 'Full-day price (12 hours)',
                'package_type' => 'full_day',
                'unit' => 'session',
                'duration_hours' => 12,
                'storage_key' => 'full_day_price',
                'helper_text' => 'Vendor sets this amount. Client books a 12-hour package.',
            ],
            'hourly_price' => [
                'label' => 'Price per hour per location',
                'package_type' => 'hourly',
                'unit' => 'hour',
                'duration_hours' => 1,
                'storage_key' => 'hourly_price',
                'helper_text' => 'Vendor sets the hourly rate for one studio location / room.',
            ],
            'per_video_price' => [
                'label' => 'Price per video',
                'package_type' => 'per_video',
                'unit' => 'video',
                'duration_hours' => null,
                'storage_key' => 'per_video_price',
                'helper_text' => 'Vendor sets the rate for one delivered video.',
            ],
            'per_minute_price' => [
                'label' => 'Price per minute',
                'package_type' => 'per_minute',
                'unit' => 'minute',
                'duration_hours' => null,
                'storage_key' => 'per_minute_price',
                'helper_text' => 'Vendor sets the rate per minute of voice over.',
            ],
            'custom' => [
                'label' => 'Custom package',
                'package_type' => 'custom',
                'unit' => 'session',
                'duration_hours' => null,
                'storage_key' => '',
                'helper_text' => 'Admin-defined package. Stored on the vendor extras and used when that package is booked.',
            ],
        ];
    }

    /**
     * @return array<string, string>
     */
    public static function keyOptions(): array
    {
        return collect(self::templates())
            ->mapWithKeys(fn (array $template, string $key): array => [$key => $template['label']])
            ->all();
    }

    /**
     * @return array<string, mixed>|null
     */
    public static function template(?string $key): ?array
    {
        return $key ? (self::templates()[$key] ?? null) : null;
    }

    public static function sessionAmount(Vendor $vendor, ?string $packageType, int|float|null $hours = null): ?float
    {
        $field = $vendor->pricingFieldFor($packageType);

        if (! $field) {
            return null;
        }

        $base = $field->amountFor($vendor);

        if ($base === null) {
            return null;
        }

        if ($field->unit === 'hour') {
            return round($base * max(1, (float) ($hours ?: $field->duration_hours ?: 1)), 2);
        }

        return $base;
    }

    /**
     * Pricing model slugs selectable by a vendor type (in display order).
     *
     * @return list<string>
     */
    public static function selectableModelSlugsFor(?string $vendorTypeSlug): array
    {
        return match ($vendorTypeSlug) {
            'voice' => ['per_minute', 'per_video'],
            default => [],
        };
    }

    /**
     * Active pricing models allowed for a vendor type, ordered with preferred choices first.
     *
     * @return Collection<int, PricingModel>
     */
    public static function modelsForVendorType(?VendorType $type): Collection
    {
        if (! $type) {
            return collect();
        }

        $extraSlugs = self::selectableModelSlugsFor($type->slug);

        $models = PricingModel::query()
            ->where('is_active', true)
            ->where(function ($query) use ($type, $extraSlugs): void {
                $query->where('vendor_type_id', $type->id)
                    ->orWhere('id', $type->pricing_model_id);
                if ($extraSlugs !== []) {
                    $query->orWhereIn('slug', $extraSlugs);
                }
            })
            ->with(['fields' => fn ($query) => $query->orderBy('sort_order')])
            ->orderBy('sort_order')
            ->get();

        if ($extraSlugs !== []) {
            $order = array_flip($extraSlugs);
            $models = $models->sortBy(fn (PricingModel $model): array => [
                $order[$model->slug] ?? 999,
                (int) $model->sort_order,
                (int) $model->id,
            ])->values();
        }

        return $models;
    }

    /**
     * Clear price columns that belong exclusively to other selectable models
     * when a vendor type supports choosing between multiple pricing models.
     *
     * @param  array<string, mixed>  $attributes
     */
    public static function pruneOtherModelPrices(array &$attributes, ?VendorType $type, ?int $selectedModelId): void
    {
        if (! $type || ! $selectedModelId) {
            return;
        }

        $models = self::modelsForVendorType($type);
        if ($models->count() <= 1) {
            return;
        }

        $selected = $models->firstWhere('id', $selectedModelId);
        if (! $selected) {
            return;
        }

        $keepColumns = $selected->fields
            ->map(fn (PricingModelField $field): string => $field->storageColumn())
            ->filter(fn (string $column): bool => in_array($column, PricingModelField::VENDOR_COLUMNS, true))
            ->values()
            ->all();

        $otherColumns = $models
            ->reject(fn (PricingModel $model): bool => (int) $model->id === (int) $selected->id)
            ->flatMap(fn (PricingModel $model) => $model->fields->map(fn (PricingModelField $field): string => $field->storageColumn()))
            ->filter(fn (string $column): bool => in_array($column, PricingModelField::VENDOR_COLUMNS, true)
                && ! in_array($column, $keepColumns, true))
            ->unique()
            ->values()
            ->all();

        foreach ($otherColumns as $column) {
            $attributes[$column] = null;
        }
    }
}
