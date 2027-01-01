<?php

namespace App\Models;

use App\Support\VendorProfile;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;

class Vendor extends Model
{
    protected $fillable = [
        'user_id', 'vendor_type_id', 'city_id', 'display_name', 'bio', 'cover_image',
        'address', 'latitude', 'longitude', 'verification_status', 'verification_notes',
        'is_active', 'is_featured', 'accepts_out_of_governorate', 'default_travel_fee',
        'profile_photo', 'national_id_image', 'date_of_birth', 'profession', 'years_experience',
        'contact_phone', 'contact_email', 'whatsapp', 'instagram',
        'instagram_followers', 'tiktok_url', 'tiktok_followers', 'facebook_url', 'facebook_followers',
        'bank_name', 'bank_account_holder', 'bank_account_number', 'bank_iban', 'instapay', 'transfer_notes',
        'payout_method', 'bank_swift', 'bank_branch', 'bank_branch_code', 'bank_account_type',
        'wallet_network_type', 'wallet_telecom', 'wallet_bank_name', 'wallet_phone',
        'paypal_email', 'paypal_name',
        'half_day_price', 'full_day_price', 'hourly_price',
        'per_video_price', 'per_minute_price', 'turnaround_hours', 'delivery_formats', 'equipment',
        'specialties', 'extras', 'pending_profile', 'pending_submitted_at',
        'booked_sessions', 'completed_sessions', 'assisted_sessions',
        'accepted_sessions', 'rejected_sessions', 'failed_sessions', 'penalty_total',
        'rating_avg', 'rating_count', 'client_satisfaction', 'response_minutes',
    ];

    protected function casts(): array
    {
        return [
            'is_active' => 'boolean',
            'is_featured' => 'boolean',
            'accepts_out_of_governorate' => 'boolean',
            'date_of_birth' => 'date',
            'default_travel_fee' => 'decimal:2',
            'delivery_formats' => 'array',
            'equipment' => 'array',
            'specialties' => 'array',
            'extras' => 'array',
            'pending_profile' => 'array',
            'pending_submitted_at' => 'datetime',
            'half_day_price' => 'decimal:2',
            'full_day_price' => 'decimal:2',
            'hourly_price' => 'decimal:2',
            'per_video_price' => 'decimal:2',
            'per_minute_price' => 'decimal:2',
            'penalty_total' => 'decimal:2',
            'rating_avg' => 'decimal:2',
            'latitude' => 'decimal:7',
            'longitude' => 'decimal:7',
            'instagram_followers' => 'integer',
            'tiktok_followers' => 'integer',
            'facebook_followers' => 'integer',
            'years_experience' => 'integer',
            'assisted_sessions' => 'integer',
            'client_satisfaction' => 'integer',
        ];
    }

    protected static function booted(): void
    {
        static::saving(function (Vendor $vendor): void {
            $vendor->syncEquipmentFromExtras();
        });

        static::created(function (Vendor $vendor): void {
            \App\Support\VendorAvailabilitySeeder::seedVendor($vendor, days: 30, onlyMissing: true);
        });

        static::deleted(function (Vendor $vendor): void {
            \App\Support\AccountPurge::afterVendorDelete($vendor);
        });

        static::updated(function (Vendor $vendor): void {
            if (! $vendor->wasChanged('verification_status')) {
                return;
            }

            $vendor->loadMissing('user');

            if ($vendor->verification_status === 'verified') {
                $wasEditReview = $vendor->getOriginal('verification_status') === 'vendor_edit';
                \App\Support\LensNotifier::vendor(
                    $vendor,
                    \App\Support\LensNotifier::ACCOUNT_APPROVED,
                    $wasEditReview ? 'Edits approved' : 'Account approved',
                    $wasEditReview
                        ? 'Your profile edits were approved and are now live on Lens.'
                        : 'Your Lens vendor account was verified. You can receive bookings.',
                );
            }

            if ($vendor->verification_status === 'vendor_edit') {
                \App\Support\LensNotifier::vendor(
                    $vendor,
                    \App\Support\LensNotifier::ACCOUNT_APPROVED,
                    'Edits under review',
                    'Your profile edits were submitted. Your live listing stays active until staff approve the changes.',
                );
            }

            if ($vendor->verification_status === 'rejected') {
                \App\Support\LensNotifier::vendor(
                    $vendor,
                    \App\Support\LensNotifier::ACCOUNT_REJECTED,
                    'Account rejected',
                    'Your Lens vendor verification was rejected'.($vendor->verification_notes ? ': '.$vendor->verification_notes : '.'),
                );
            }
        });
    }

    /**
     * Verified accounts remain publicly listed while edits are under review.
     */
    public function isPubliclyVerified(): bool
    {
        return in_array($this->verification_status, ['verified', 'vendor_edit'], true);
    }

    public function hasPendingEdits(): bool
    {
        return $this->verification_status === 'vendor_edit'
            && is_array($this->pending_profile)
            && $this->pending_profile !== [];
    }

    public function syncEquipmentFromExtras(): void
    {
        $extras = $this->extras ?? [];
        $fromExtras = [];

        foreach (VendorProfile::GEAR_EXTRA_KEYS as $key) {
            if (! empty($extras[$key]) && is_array($extras[$key])) {
                $fromExtras = array_merge($fromExtras, $extras[$key]);
            } elseif (! empty($extras[$key]) && is_string($extras[$key])) {
                $fromExtras[] = trim($extras[$key]);
            }
        }

        foreach (VendorProfile::FREE_TEXT_GEAR_FIELDS as $key => $label) {
            $raw = $extras[$key] ?? null;
            if (is_array($raw)) {
                $raw = implode(', ', array_filter(array_map('strval', $raw)));
            }
            $value = trim((string) $raw);
            if ($value !== '') {
                $fromExtras[] = $label.': '.$value;
            }
        }

        $fromExtras = array_values(array_unique(array_filter(array_map(
            fn ($item): string => trim((string) $item),
            $fromExtras,
        ))));

        if ($fromExtras !== []) {
            $this->equipment = $fromExtras;
        }
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function vendorType(): BelongsTo
    {
        return $this->belongsTo(VendorType::class);
    }

    public function coupons(): HasMany
    {
        return $this->hasMany(Coupon::class);
    }

    public function city(): BelongsTo
    {
        return $this->belongsTo(City::class);
    }

    public function categories(): BelongsToMany
    {
        return $this->belongsToMany(Category::class);
    }

    public function filterTags(): BelongsToMany
    {
        return $this->belongsToMany(FilterTag::class, 'vendor_filter_tag');
    }

    public function badges(): BelongsToMany
    {
        return $this->belongsToMany(Badge::class);
    }

    public function portfolios(): HasMany
    {
        return $this->hasMany(Portfolio::class);
    }

    public function bookings(): HasMany
    {
        return $this->hasMany(Booking::class);
    }

    public function reviews(): HasMany
    {
        return $this->hasMany(Review::class);
    }

    public function availabilities(): HasMany
    {
        return $this->hasMany(VendorAvailability::class);
    }

    public function travelRates(): HasMany
    {
        return $this->hasMany(VendorTravelRate::class);
    }

    public function favorites(): HasMany
    {
        return $this->hasMany(Favorite::class);
    }

    public function fans(): BelongsToMany
    {
        return $this->belongsToMany(User::class, 'favorites')->withTimestamps();
    }

    public function payouts(): HasMany
    {
        return $this->hasMany(Payout::class);
    }

    public function conversations(): HasMany
    {
        return $this->hasMany(Conversation::class);
    }

    public function age(): ?int
    {
        return $this->date_of_birth?->age;
    }

    /**
     * Public marketplace visibility: active + staff-verified (or vendor_edit under review).
     * Pending / rejected vendors can still log in and edit their own account.
     */
    public function isMarketplaceVisible(): bool
    {
        return (bool) $this->is_active && $this->isPubliclyVerified();
    }

    public function scopeMarketplaceVisible(Builder $query): Builder
    {
        return $query
            ->where('is_active', true)
            ->whereIn('verification_status', ['verified', 'vendor_edit']);
    }

    public function resolvedPricingModel(): ?PricingModel
    {
        $this->loadMissing('vendorType.pricingModel.fields');

        $selectedId = (int) data_get($this->extras, 'pricing_model_id', 0);
        if ($selectedId > 0 && $this->vendorType) {
            if ((int) $this->vendorType->pricing_model_id === $selectedId && $this->vendorType->pricingModel) {
                return $this->vendorType->pricingModel;
            }

            $allowed = \App\Support\Pricing::modelsForVendorType($this->vendorType)
                ->firstWhere('id', $selectedId);
            if ($allowed) {
                return $allowed;
            }
        }

        return $this->vendorType?->pricingModel;
    }

    public function pricingFieldFor(?string $packageType): ?PricingModelField
    {
        if (! $packageType) {
            return null;
        }

        return $this->resolvedPricingModel()
            ?->fields
            ->first(fn (PricingModelField $field): bool => $field->package_type === $packageType);
    }

    /**
     * @return list<array{key: string, label: string, price: float, duration_hours: int|null}>
     */
    public function bookablePackages(): array
    {
        $packages = [];
        foreach ($this->resolvedPricingModel()?->fields ?? [] as $field) {
            $amount = $field->amountFor($this);
            if ($amount === null || $amount <= 0) {
                continue;
            }

            $packages[] = [
                'key' => $field->package_type,
                'label' => $field->label,
                'price' => (float) $amount,
                'duration_hours' => $field->duration_hours ? (int) $field->duration_hours : null,
            ];
        }

        if ($packages !== []) {
            return $packages;
        }

        foreach ([
            ['hourly', 'Price per hour per location', $this->hourly_price, 1],
            ['half_day', 'Half-day price (6 hours)', $this->half_day_price, 6],
            ['full_day', 'Full-day price (12 hours)', $this->full_day_price, 12],
            ['per_video', 'Price per video', $this->per_video_price, null],
            ['per_minute', 'Price per minute', $this->per_minute_price, null],
        ] as [$key, $label, $price, $hours]) {
            if ($price === null || (float) $price <= 0) {
                continue;
            }
            $packages[] = [
                'key' => $key,
                'label' => $label,
                'price' => (float) $price,
                'duration_hours' => $hours,
            ];
        }

        return $packages;
    }
}
