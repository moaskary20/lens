<?php

namespace App\Support;

use App\Models\FilterTag;
use App\Models\Portfolio;
use App\Models\Vendor;
use App\Models\VendorAvailability;
use App\Models\VendorType;
use Illuminate\Http\Request;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;
use Illuminate\Validation\ValidationException;

class VendorAppProfile
{
    /**
     * @return array<string, mixed>
     */
    public static function rules(bool $required = false): array
    {
        $req = $required ? 'required' : 'nullable';
        // Social links + followers are required only for Bloggers / Instructors.
        $socialReq = Rule::requiredIf(
            fn (): bool => $required && VendorProfile::isFollowersOnlyType(request()->input('vendor_type'))
        );

        return [
            'vendor_type' => [$req, 'string'],
            'display_name' => [$req, 'string', 'max:255'],
            'date_of_birth' => [$req, 'date'],
            'profession' => ['nullable', 'string', 'max:255'],
            'years_experience' => [$req, 'integer', 'min:0', 'max:80'],
            'bio' => [$req, 'string'],
            'contact_phone' => ['nullable', Egypt::mobileRule()],
            'contact_email' => ['nullable', 'email'],
            'whatsapp' => [$req, 'string', Egypt::mobileRule()],
            // Instagram link is collected for every vendor type (admin review); followers stay social-only.
            'instagram' => [$req, 'nullable', 'string', 'max:255'],
            'instagram_followers' => [$socialReq, 'nullable', 'integer', 'min:0'],
            'tiktok_url' => [$socialReq, 'nullable', 'string', 'max:255'],
            'tiktok_followers' => [$socialReq, 'nullable', 'integer', 'min:0'],
            'facebook_url' => [$socialReq, 'nullable', 'string', 'max:255'],
            'facebook_followers' => [$socialReq, 'nullable', 'integer', 'min:0'],
            'address' => [$req, 'string', 'max:255'],
            'latitude' => ['nullable', 'numeric', 'between:-90,90'],
            'longitude' => ['nullable', 'numeric', 'between:-180,180'],
            'city_id' => [$req, 'integer', 'exists:cities,id'],
            'profile_photo' => ['nullable', 'image', 'max:10240'],
            'national_id_image' => ['nullable', 'image', 'max:10240'],
            'cover_image' => ['nullable', 'image', 'max:10240'],
            'payout_method' => [$req, Rule::in(['bank', 'wallet', 'paypal'])],
            'bank_name' => ['nullable', 'string', 'max:255'],
            'bank_account_holder' => ['nullable', 'string', 'max:255'],
            'bank_account_number' => ['nullable', 'string', 'max:64'],
            'bank_iban' => ['nullable', 'string', 'max:64'],
            'bank_swift' => ['nullable', 'string', 'max:32'],
            'bank_branch' => ['nullable', 'string', 'max:255'],
            'bank_branch_code' => ['nullable', 'string', 'max:32'],
            'bank_account_type' => ['nullable', Rule::in(['current', 'savings'])],
            'wallet_network_type' => ['nullable', Rule::in(['telecom', 'bank'])],
            'wallet_telecom' => ['nullable', 'string', 'max:64'],
            'wallet_bank_name' => ['nullable', 'string', 'max:255'],
            'wallet_phone' => ['nullable', Egypt::mobileRule()],
            'paypal_email' => ['nullable', 'email'],
            'paypal_name' => ['nullable', 'string', 'max:255'],
            'transfer_notes' => ['nullable', 'string'],
            'specialties' => ['nullable', 'array'],
            'specialties.*' => ['string', 'max:64'],
            'filter_tags' => ['nullable', 'array'],
            'filter_tags.*' => ['string', 'max:80'],
            'delivery_formats' => ['nullable', 'array'],
            'delivery_formats.*' => ['string', 'max:64'],
            'extras' => ['nullable', 'array'],
            'half_day_price' => ['nullable', 'numeric', 'min:0'],
            'full_day_price' => ['nullable', 'numeric', 'min:0'],
            'hourly_price' => ['nullable', 'numeric', 'min:0'],
            'per_video_price' => ['nullable', 'numeric', 'min:0'],
            'per_minute_price' => ['nullable', 'numeric', 'min:0'],
            'turnaround_hours' => ['nullable', 'numeric', 'min:1'],
            'pricing_model_id' => ['nullable', 'integer', 'exists:pricing_models,id'],
            'projects' => ['nullable', 'array', 'max:20'],
            'projects.*.ids' => ['nullable', 'array'],
            'projects.*.ids.*' => ['integer'],
            'projects.*.type' => ['required_with:projects', Rule::in(['image', 'video', 'audio', 'link'])],
            'projects.*.title' => ['required_with:projects', 'string', 'max:255'],
            'projects.*.location' => ['nullable', 'string', 'max:120'],
            'projects.*.completed_on' => ['nullable', 'string', 'max:40'],
            'projects.*.external_url' => ['nullable', 'url', 'max:500'],
            'projects.*.description' => ['nullable', 'string'],
            'projects.*.is_featured' => ['nullable', 'boolean'],
            'projects.*.cover_id' => ['nullable', 'integer'],
            'projects.*.cover' => ['nullable', 'image', 'max:10240'],
            'projects.*.files' => ['nullable', 'array', 'max:20'],
            'projects.*.files.*' => ['file', 'max:51200'],
            'projects.*.uploads' => ['nullable', 'array', 'max:20'],
            'projects.*.uploads.*' => ['string', 'size:'.RegisterMedia::TOKEN_LENGTH],
            'availabilities' => ['nullable', 'array', 'max:120'],
            'availabilities.*.id' => ['nullable', 'integer'],
            'availabilities.*.starts_at' => ['required', 'date'],
            'availabilities.*.ends_at' => ['required', 'date'],
            'availabilities.*.status' => ['nullable', Rule::in(['open', 'blocked', 'booked'])],
            'availabilities.*.notes' => ['nullable', 'string', 'max:1000'],
        ];
    }

    /**
     * @return array<string, mixed>
     */
    public static function present(?Vendor $vendor, bool $forOwner = true): ?array
    {
        if (! $vendor) {
            return null;
        }

        $vendor->loadMissing(['vendorType', 'city', 'filterTags', 'portfolios', 'availabilities']);
        $pending = is_array($vendor->pending_profile) ? $vendor->pending_profile : [];
        $overlay = $forOwner && $pending !== [];
        $extras = is_array($vendor->extras) ? $vendor->extras : [];
        if ($overlay && is_array($pending['extras'] ?? null)) {
            $extras = array_replace_recursive($extras, $pending['extras']);
        }

        $photo = static function (string $field) use ($vendor, $pending, $overlay): ?string {
            $path = ($overlay && filled($pending[$field] ?? null)) ? $pending[$field] : $vendor->{$field};

            return self::publicUrl(is_string($path) ? $path : null);
        };

        $value = static function (string $key, mixed $live) use ($pending, $overlay): mixed {
            return $overlay && array_key_exists($key, $pending) ? $pending[$key] : $live;
        };

        return [
            'id' => $vendor->id,
            'vendor_type' => $value('vendor_type', $vendor->vendorType?->slug),
            'vendor_type_label' => $vendor->vendorType?->name_en,
            'display_name' => $value('display_name', $vendor->display_name),
            'date_of_birth' => $value('date_of_birth', $vendor->date_of_birth?->toDateString()),
            'profession' => $value('profession', $vendor->profession),
            'years_experience' => (int) ($value('years_experience', $vendor->years_experience ?? 0)),
            'completed_sessions' => (int) ($vendor->completed_sessions ?? 0),
            'assisted_sessions' => (int) ($vendor->assisted_sessions ?? 0),
            'client_satisfaction' => (int) ($vendor->client_satisfaction ?? 0),
            'bio' => $value('bio', $vendor->bio),
            'contact_phone' => $value('contact_phone', $vendor->contact_phone),
            'contact_email' => $value('contact_email', $vendor->contact_email),
            'whatsapp' => $value('whatsapp', $vendor->whatsapp),
            'instagram' => $value('instagram', $vendor->instagram),
            'instagram_followers' => $value('instagram_followers', $vendor->instagram_followers),
            'tiktok_url' => $value('tiktok_url', $vendor->tiktok_url),
            'tiktok_followers' => $value('tiktok_followers', $vendor->tiktok_followers),
            'facebook_url' => $value('facebook_url', $vendor->facebook_url),
            'facebook_followers' => $value('facebook_followers', $vendor->facebook_followers),
            'address' => $value('address', $vendor->address),
            'latitude' => self::number($value('latitude', $vendor->latitude)),
            'longitude' => self::number($value('longitude', $vendor->longitude)),
            'profile_photo' => $photo('profile_photo'),
            'national_id_image' => $photo('national_id_image'),
            'cover_image' => $photo('cover_image'),
            'city_id' => $value('city_id', $vendor->city_id),
            'specialties' => array_values($value('specialties', $vendor->specialties ?? []) ?: []),
            'delivery_formats' => array_values($value('delivery_formats', $vendor->delivery_formats ?? []) ?: []),
            'filter_tags' => $overlay && isset($pending['filter_tags'])
                ? array_values($pending['filter_tags'])
                : $vendor->filterTags->pluck('slug')->values()->all(),
            'extras' => $extras,
            'half_day_price' => self::number($value('half_day_price', $vendor->half_day_price)),
            'full_day_price' => self::number($value('full_day_price', $vendor->full_day_price)),
            'hourly_price' => self::number($value('hourly_price', $vendor->hourly_price)),
            'per_video_price' => self::number($value('per_video_price', $vendor->per_video_price)),
            'per_minute_price' => self::number($value('per_minute_price', $vendor->per_minute_price)),
            'turnaround_hours' => self::number($value('turnaround_hours', $vendor->turnaround_hours)),
            'pricing_model_id' => $value('pricing_model_id', $extras['pricing_model_id'] ?? $vendor->vendorType?->pricing_model_id),
            'payout_method' => $value('payout_method', $vendor->payout_method),
            'bank_name' => $value('bank_name', $vendor->bank_name),
            'bank_account_holder' => $value('bank_account_holder', $vendor->bank_account_holder),
            'bank_account_number' => $value('bank_account_number', $vendor->bank_account_number),
            'bank_iban' => $value('bank_iban', $vendor->bank_iban),
            'bank_swift' => $value('bank_swift', $vendor->bank_swift),
            'bank_branch' => $value('bank_branch', $vendor->bank_branch),
            'bank_branch_code' => $value('bank_branch_code', $vendor->bank_branch_code),
            'bank_account_type' => $value('bank_account_type', $vendor->bank_account_type),
            'wallet_network_type' => $value('wallet_network_type', $vendor->wallet_network_type),
            'wallet_telecom' => $value('wallet_telecom', $vendor->wallet_telecom),
            'wallet_bank_name' => $value('wallet_bank_name', $vendor->wallet_bank_name),
            'wallet_phone' => $value('wallet_phone', $vendor->wallet_phone),
            'paypal_email' => $value('paypal_email', $vendor->paypal_email),
            'paypal_name' => $value('paypal_name', $vendor->paypal_name),
            'transfer_notes' => $value('transfer_notes', $vendor->transfer_notes),
            'verification_status' => $vendor->verification_status,
            'has_pending_edits' => $vendor->hasPendingEdits(),
            'pending_submitted_at' => $vendor->pending_submitted_at?->toIso8601String(),
            'projects' => ($overlay && isset($pending['projects']) && is_array($pending['projects']))
                ? self::presentPendingProjects($pending['projects'])
                : self::presentProjects($vendor),
            'availabilities' => self::presentAvailabilities($vendor),
            'calendar_title' => VendorProfile::calendarTitle($vendor->vendorType?->slug),
        ];
    }

    public static function shouldStageEdits(Vendor $vendor): bool
    {
        return in_array($vendor->verification_status, ['verified', 'vendor_edit'], true);
    }

    /**
     * @param  array<string, mixed>  $data
     */
    public static function apply(Request $request, Vendor $vendor, array $data): void
    {
        if (! empty($data['vendor_type'])) {
            $typeId = VendorType::query()->where('slug', $data['vendor_type'])->value('id');
            if ($typeId) {
                $vendor->vendor_type_id = $typeId;
            }
        }

        $extras = array_replace_recursive(
            is_array($vendor->extras) ? $vendor->extras : [],
            is_array($data['extras'] ?? null) ? $data['extras'] : [],
        );
        if (! empty($data['pricing_model_id'])) {
            $extras['pricing_model_id'] = (int) $data['pricing_model_id'];
        }

        $fill = [
            'display_name' => ($data['display_name'] ?? null) ?: $vendor->display_name,
            'date_of_birth' => $data['date_of_birth'] ?? $vendor->date_of_birth,
            'profession' => $data['profession'] ?? $vendor->profession,
            'years_experience' => array_key_exists('years_experience', $data)
                ? max(0, (int) $data['years_experience'])
                : $vendor->years_experience,
            'bio' => $data['bio'] ?? $vendor->bio,
            'contact_phone' => $data['contact_phone'] ?? $vendor->contact_phone,
            'contact_email' => $vendor->user?->email ?: ($data['contact_email'] ?? $vendor->contact_email),
            'whatsapp' => $data['whatsapp'] ?? $vendor->whatsapp,
            'instagram' => array_key_exists('instagram', $data) ? $data['instagram'] : $vendor->instagram,
            'instagram_followers' => array_key_exists('instagram_followers', $data) ? $data['instagram_followers'] : $vendor->instagram_followers,
            'tiktok_url' => array_key_exists('tiktok_url', $data) ? $data['tiktok_url'] : $vendor->tiktok_url,
            'tiktok_followers' => array_key_exists('tiktok_followers', $data) ? $data['tiktok_followers'] : $vendor->tiktok_followers,
            'facebook_url' => array_key_exists('facebook_url', $data) ? $data['facebook_url'] : $vendor->facebook_url,
            'facebook_followers' => array_key_exists('facebook_followers', $data) ? $data['facebook_followers'] : $vendor->facebook_followers,
            'address' => $data['address'] ?? $vendor->address,
            'latitude' => $data['latitude'] ?? $vendor->latitude,
            'longitude' => $data['longitude'] ?? $vendor->longitude,
            'city_id' => $data['city_id'] ?? $vendor->city_id,
            'specialties' => $data['specialties'] ?? $vendor->specialties,
            'delivery_formats' => $data['delivery_formats'] ?? $vendor->delivery_formats,
            'extras' => $extras,
            'half_day_price' => $data['half_day_price'] ?? $vendor->half_day_price,
            'full_day_price' => $data['full_day_price'] ?? $vendor->full_day_price,
            'hourly_price' => $data['hourly_price'] ?? $vendor->hourly_price,
            'per_video_price' => $data['per_video_price'] ?? $vendor->per_video_price,
            'per_minute_price' => $data['per_minute_price'] ?? $vendor->per_minute_price,
            'turnaround_hours' => $data['turnaround_hours'] ?? $vendor->turnaround_hours,
            'payout_method' => $data['payout_method'] ?? $vendor->payout_method,
            'bank_name' => $data['bank_name'] ?? $vendor->bank_name,
            'bank_account_holder' => $data['bank_account_holder'] ?? $vendor->bank_account_holder,
            'bank_account_number' => $data['bank_account_number'] ?? $vendor->bank_account_number,
            'bank_iban' => $data['bank_iban'] ?? $vendor->bank_iban,
            'bank_swift' => $data['bank_swift'] ?? $vendor->bank_swift,
            'bank_branch' => $data['bank_branch'] ?? $vendor->bank_branch,
            'bank_branch_code' => $data['bank_branch_code'] ?? $vendor->bank_branch_code,
            'bank_account_type' => $data['bank_account_type'] ?? $vendor->bank_account_type,
            'wallet_network_type' => $data['wallet_network_type'] ?? $vendor->wallet_network_type,
            'wallet_telecom' => $data['wallet_telecom'] ?? $vendor->wallet_telecom,
            'wallet_bank_name' => $data['wallet_bank_name'] ?? $vendor->wallet_bank_name,
            'wallet_phone' => $data['wallet_phone'] ?? $vendor->wallet_phone,
            'paypal_email' => $data['paypal_email'] ?? $vendor->paypal_email,
            'paypal_name' => $data['paypal_name'] ?? $vendor->paypal_name,
            'transfer_notes' => $data['transfer_notes'] ?? $vendor->transfer_notes,
        ];
        $resolvedType = $vendor->vendor_type_id ? VendorType::query()->find($vendor->vendor_type_id) : $vendor->vendorType;
        Pricing::pruneOtherModelPrices($fill, $resolvedType, isset($extras['pricing_model_id']) ? (int) $extras['pricing_model_id'] : null);
        $vendor->fill($fill);
        self::storeIdentityFiles($request, $vendor);
        $vendor->save();

        if (array_key_exists('filter_tags', $data)) {
            self::syncFilterTags($vendor, $data['filter_tags'] ?? []);
        }

        if (array_key_exists('projects', $data)) {
            self::syncProjects($request, $vendor, $data['projects'] ?? []);
        }

        if (array_key_exists('availabilities', $data)) {
            self::syncAvailabilities($vendor, $data['availabilities'] ?? []);
        }
    }

    /**
     * Stage profile edits for a verified vendor without changing the live marketplace row.
     * Calendar/availabilities still apply live when present in $data.
     *
     * @param  array<string, mixed>  $data
     */
    public static function stagePendingEdit(Request $request, Vendor $vendor, array $data): void
    {
        $existing = is_array($vendor->pending_profile) ? $vendor->pending_profile : [];
        $pending = self::buildPendingPayload($request, $vendor, $data, $existing);

        $vendor->forceFill([
            'pending_profile' => $pending,
            'pending_submitted_at' => now(),
            'verification_status' => 'vendor_edit',
        ])->save();

        if (array_key_exists('availabilities', $data)) {
            self::syncAvailabilities($vendor, $data['availabilities'] ?? []);
        }
    }

    /**
     * Apply staged edits to the live vendor and clear the review queue.
     */
    public static function publishPending(Vendor $vendor): void
    {
        $pending = is_array($vendor->pending_profile) ? $vendor->pending_profile : [];
        if ($pending === []) {
            $vendor->forceFill([
                'verification_status' => 'verified',
                'pending_profile' => null,
                'pending_submitted_at' => null,
            ])->save();

            return;
        }

        if (! empty($pending['vendor_type'])) {
            $typeId = VendorType::query()->where('slug', $pending['vendor_type'])->value('id');
            if ($typeId) {
                $vendor->vendor_type_id = $typeId;
            }
        }

        $extras = is_array($vendor->extras) ? $vendor->extras : [];
        if (is_array($pending['extras'] ?? null)) {
            $extras = array_replace_recursive($extras, $pending['extras']);
        }
        if (! empty($pending['pricing_model_id'])) {
            $extras['pricing_model_id'] = (int) $pending['pricing_model_id'];
        }

        $fill = [];
        foreach ([
            'display_name', 'date_of_birth', 'profession', 'years_experience', 'bio',
            'contact_phone', 'contact_email', 'whatsapp', 'instagram', 'instagram_followers',
            'tiktok_url', 'tiktok_followers', 'facebook_url', 'facebook_followers',
            'address', 'latitude', 'longitude', 'city_id', 'specialties', 'delivery_formats',
            'half_day_price', 'full_day_price', 'hourly_price', 'per_video_price', 'per_minute_price', 'turnaround_hours',
            'payout_method', 'bank_name', 'bank_account_holder', 'bank_account_number', 'bank_iban',
            'bank_swift', 'bank_branch', 'bank_branch_code', 'bank_account_type',
            'wallet_network_type', 'wallet_telecom', 'wallet_bank_name', 'wallet_phone',
            'paypal_email', 'paypal_name', 'transfer_notes',
            'profile_photo', 'national_id_image', 'cover_image',
        ] as $key) {
            if (array_key_exists($key, $pending)) {
                $fill[$key] = $pending[$key];
            }
        }
        $fill['extras'] = $extras;
        $resolvedType = $vendor->vendor_type_id ? VendorType::query()->find($vendor->vendor_type_id) : $vendor->vendorType;
        Pricing::pruneOtherModelPrices($fill, $resolvedType, isset($extras['pricing_model_id']) ? (int) $extras['pricing_model_id'] : null);
        $vendor->fill($fill);

        if ($vendor->isDirty('profile_photo') && filled($vendor->profile_photo)) {
            $user = $vendor->user;
            if ($user) {
                $user->forceFill(['avatar' => $vendor->profile_photo])->save();
            }
        }

        $vendor->forceFill([
            'verification_status' => 'verified',
            'pending_profile' => null,
            'pending_submitted_at' => null,
        ])->save();

        if (array_key_exists('filter_tags', $pending) && is_array($pending['filter_tags'])) {
            self::syncFilterTags($vendor, $pending['filter_tags']);
        }

        if (array_key_exists('project_groups', $pending) && is_array($pending['project_groups'])) {
            self::syncAdminProjectGroups($vendor, $pending['project_groups']);
        } elseif (array_key_exists('projects', $pending) && is_array($pending['projects'])) {
            self::syncProjectsFromPending($vendor, $pending['projects']);
        }

        if (array_key_exists('category_ids', $pending) && is_array($pending['category_ids'])) {
            $vendor->categories()->sync($pending['category_ids']);
        }

        if (array_key_exists('profile_filters', $pending) && is_array($pending['profile_filters'])) {
            VendorProfile::syncProfileFilters(
                $vendor,
                $pending['profile_filters'],
                is_array($pending['filter_tag_ids'] ?? null) ? $pending['filter_tag_ids'] : [],
            );
        }
    }

    public static function discardPending(Vendor $vendor): void
    {
        Vendor::withoutEvents(function () use ($vendor): void {
            $vendor->forceFill([
                'pending_profile' => null,
                'pending_submitted_at' => null,
                'verification_status' => 'verified',
            ])->save();
        });

        \App\Support\LensNotifier::vendor(
            $vendor,
            \App\Support\LensNotifier::ACCOUNT_APPROVED,
            'Edits discarded',
            'Your pending profile edits were discarded. Your live listing is unchanged.',
        );
    }

    /**
     * @param  array<string, mixed>  $data
     * @param  array<string, mixed>  $existing
     * @return array<string, mixed>
     */
    protected static function buildPendingPayload(Request $request, Vendor $vendor, array $data, array $existing): array
    {
        $pending = $existing;

        if (! empty($data['vendor_type'])) {
            $pending['vendor_type'] = $data['vendor_type'];
        }

        foreach ([
            'display_name', 'date_of_birth', 'profession', 'bio',
            'contact_phone', 'contact_email', 'whatsapp', 'instagram', 'tiktok_url', 'facebook_url',
            'address', 'payout_method', 'bank_name', 'bank_account_holder', 'bank_account_number',
            'bank_iban', 'bank_swift', 'bank_branch', 'bank_branch_code', 'bank_account_type',
            'wallet_network_type', 'wallet_telecom', 'wallet_bank_name', 'wallet_phone',
            'paypal_email', 'paypal_name', 'transfer_notes',
        ] as $key) {
            if (array_key_exists($key, $data)) {
                $pending[$key] = $data[$key];
            }
        }

        foreach ([
            'years_experience', 'instagram_followers', 'tiktok_followers', 'facebook_followers',
            'city_id', 'latitude', 'longitude', 'half_day_price', 'full_day_price', 'hourly_price',
            'per_video_price', 'per_minute_price', 'turnaround_hours', 'pricing_model_id',
        ] as $key) {
            if (array_key_exists($key, $data)) {
                $pending[$key] = $data[$key];
            }
        }

        if (array_key_exists('specialties', $data)) {
            $pending['specialties'] = array_values($data['specialties'] ?? []);
        }
        if (array_key_exists('delivery_formats', $data)) {
            $pending['delivery_formats'] = array_values($data['delivery_formats'] ?? []);
        }
        if (array_key_exists('filter_tags', $data)) {
            $pending['filter_tags'] = array_values($data['filter_tags'] ?? []);
        }
        if (array_key_exists('extras', $data) && is_array($data['extras'])) {
            $pending['extras'] = array_replace_recursive(
                is_array($pending['extras'] ?? null) ? $pending['extras'] : [],
                $data['extras'],
            );
        }

        foreach (['profile_photo', 'national_id_image', 'cover_image'] as $field) {
            $stored = self::storePendingUpload($request, $vendor, $field, 'vendors/pending/'.$vendor->id);
            if ($stored) {
                $pending[$field] = $stored;
            }
        }

        if (array_key_exists('projects', $data)) {
            $pending['projects'] = self::stageProjects($request, $vendor, $data['projects'] ?? [], is_array($pending['projects'] ?? null) ? $pending['projects'] : []);
        }

        return $pending;
    }

    /**
     * Stage Filament vendor-panel profile state (excluding weekly hours).
     *
     * @param  array<string, mixed>  $state
     * @param  list<int>  $categoryIds
     * @param  list<int>  $filterTagIds
     * @param  array<string, mixed>  $profileFilters
     * @param  list<array<string, mixed>>  $projectGroups
     */
    public static function stageFilamentPending(
        Vendor $vendor,
        array $state,
        array $categoryIds,
        array $filterTagIds,
        array $profileFilters,
        array $projectGroups,
    ): void {
        $pending = is_array($vendor->pending_profile) ? $vendor->pending_profile : [];
        foreach ($state as $key => $value) {
            if (in_array($key, ['extras', 'pending_profile', 'pending_submitted_at', 'verification_status'], true)) {
                continue;
            }
            $pending[$key] = $value;
        }
        if (isset($state['extras']) && is_array($state['extras'])) {
            $pending['extras'] = $state['extras'];
        }
        $pending['category_ids'] = array_values($categoryIds);
        $pending['filter_tag_ids'] = array_values($filterTagIds);
        $pending['profile_filters'] = $profileFilters;
        $pending['project_groups'] = $projectGroups;

        $vendor->forceFill([
            'pending_profile' => $pending,
            'pending_submitted_at' => now(),
            'verification_status' => 'vendor_edit',
        ])->save();
    }

    /**
     * @return list<array{label: string, old: string, new: string}>
     */
    public static function pendingDiff(Vendor $vendor): array
    {
        $pending = is_array($vendor->pending_profile) ? $vendor->pending_profile : [];
        if ($pending === []) {
            return [];
        }

        $labels = [
            'display_name' => 'Display name',
            'bio' => 'About',
            'profession' => 'Profession',
            'years_experience' => 'Years experience',
            'whatsapp' => 'WhatsApp',
            'contact_phone' => 'Contact phone',
            'contact_email' => 'Contact email',
            'instagram' => 'Instagram',
            'instagram_followers' => 'Instagram followers',
            'tiktok_url' => 'TikTok',
            'tiktok_followers' => 'TikTok followers',
            'facebook_url' => 'Facebook',
            'facebook_followers' => 'Facebook followers',
            'address' => 'Address',
            'city_id' => 'Governorate',
            'half_day_price' => 'Half-day price',
            'full_day_price' => 'Full-day price',
            'hourly_price' => 'Hourly price',
            'per_video_price' => 'Per-video price',
            'per_minute_price' => 'Price per minute',
            'payout_method' => 'Payout method',
            'bank_name' => 'Bank',
            'bank_account_holder' => 'Account holder',
            'bank_account_number' => 'Account number',
            'profile_photo' => 'Personal photo',
            'national_id_image' => 'National ID',
            'cover_image' => 'Cover image',
            'vendor_type' => 'Vendor type',
        ];

        $rows = [];
        foreach ($labels as $key => $label) {
            if (! array_key_exists($key, $pending)) {
                continue;
            }
            $old = match ($key) {
                'profile_photo', 'national_id_image', 'cover_image' => (string) ($vendor->{$key} ?? ''),
                'city_id' => (string) ($vendor->city?->name_en ?? $vendor->city_id ?? ''),
                'vendor_type' => (string) ($vendor->vendorType?->slug ?? ''),
                default => is_array($vendor->{$key} ?? null)
                    ? implode(', ', $vendor->{$key})
                    : (string) ($vendor->{$key} ?? ''),
            };
            $new = $pending[$key];
            if (is_array($new)) {
                $new = implode(', ', array_map('strval', $new));
            }
            $new = (string) $new;
            if ($key === 'city_id' && is_numeric($pending[$key] ?? null)) {
                $new = (string) (\App\Models\City::query()->whereKey($pending[$key])->value('name_en') ?: $pending[$key]);
            }
            if ((string) $old === (string) $new) {
                continue;
            }
            $rows[] = ['label' => $label, 'old' => $old !== '' ? $old : '—', 'new' => $new !== '' ? $new : '—'];
        }

        if (isset($pending['extras']) && is_array($pending['extras'])) {
            $liveExtras = is_array($vendor->extras) ? $vendor->extras : [];
            foreach ($pending['extras'] as $key => $value) {
                $old = $liveExtras[$key] ?? '';
                if (is_array($old)) {
                    $old = implode(', ', array_map('strval', $old));
                }
                $new = is_array($value) ? implode(', ', array_map('strval', $value)) : (string) $value;
                if ((string) $old === $new) {
                    continue;
                }
                $rows[] = [
                    'label' => 'Extra: '.$key,
                    'old' => $old !== '' ? (string) $old : '—',
                    'new' => $new !== '' ? $new : '—',
                ];
            }
        }

        if (isset($pending['filter_tags']) && is_array($pending['filter_tags'])) {
            $old = $vendor->filterTags->pluck('slug')->implode(', ');
            $new = implode(', ', $pending['filter_tags']);
            if ($old !== $new) {
                $rows[] = ['label' => 'Filter tags', 'old' => $old !== '' ? $old : '—', 'new' => $new !== '' ? $new : '—'];
            }
        }

        if (isset($pending['projects']) || isset($pending['project_groups'])) {
            $rows[] = [
                'label' => VendorProfile::portfolioTabLabel($vendor->vendorType?->slug),
                'old' => (string) $vendor->portfolios()->count().' media item(s)',
                'new' => 'Updated project set submitted',
            ];
        }

        return $rows;
    }

    /**
     * @param  list<array<string, mixed>>  $projects
     * @param  list<array<string, mixed>>  $existing
     * @return list<array<string, mixed>>
     */
    protected static function stageProjects(Request $request, Vendor $vendor, array $projects, array $existing): array
    {
        $staged = [];
        foreach (array_values($projects) as $index => $project) {
            if (! is_array($project)) {
                continue;
            }
            $title = trim((string) ($project['title'] ?? ''));
            if ($title === '') {
                continue;
            }
            $row = [
                'ids' => array_values(array_filter(array_map('intval', $project['ids'] ?? []))),
                'type' => $project['type'] ?? 'image',
                'title' => $title,
                'location' => $project['location'] ?? null,
                'completed_on' => $project['completed_on'] ?? null,
                'external_url' => $project['external_url'] ?? null,
                'description' => $project['description'] ?? null,
                'is_featured' => (bool) ($project['is_featured'] ?? false),
                'cover_id' => (int) ($project['cover_id'] ?? 0) ?: null,
                'cover_path' => $existing[$index]['cover_path'] ?? null,
                'file_paths' => $existing[$index]['file_paths'] ?? [],
            ];

            $cover = $request->file('projects.'.$index.'.cover');
            if ($cover instanceof UploadedFile && $cover->isValid()) {
                $row['cover_path'] = $cover->store('vendors/pending/'.$vendor->id.'/projects', 'public');
                $row['cover_id'] = null;
            }

            $uploads = $request->file('projects.'.$index.'.files') ?? [];
            if ($uploads instanceof UploadedFile) {
                $uploads = [$uploads];
            }
            $paths = is_array($row['file_paths']) ? $row['file_paths'] : [];
            foreach (array_values($uploads) as $file) {
                if ($file instanceof UploadedFile && $file->isValid()) {
                    $paths[] = $file->store('vendors/pending/'.$vendor->id.'/projects', 'public');
                }
            }
            foreach (self::consumeProjectUploads($project) as $moved) {
                $paths[] = $moved['path'];
            }
            $row['file_paths'] = array_values($paths);
            $staged[] = $row;
        }

        return $staged !== [] ? $staged : $existing;
    }

    /**
     * @param  list<array<string, mixed>>  $projects
     */
    protected static function syncProjectsFromPending(Vendor $vendor, array $projects): void
    {
        $keep = [];
        foreach (array_values($projects) as $index => $project) {
            if (! is_array($project)) {
                continue;
            }
            $title = trim((string) ($project['title'] ?? ''));
            if ($title === '') {
                continue;
            }
            $meta = [
                'title' => $title,
                'location' => filled($project['location'] ?? null) ? trim((string) $project['location']) : null,
                'completed_on' => $project['completed_on'] ?? null,
                'external_url' => $project['external_url'] ?? null,
                'description' => $project['description'] ?? null,
                'is_featured' => (bool) ($project['is_featured'] ?? false),
            ];
            $projectKeep = [];
            $sort = 0;
            $coverPath = is_string($project['cover_path'] ?? null) ? $project['cover_path'] : null;
            $coverId = (int) ($project['cover_id'] ?? 0);

            if ($coverPath && Storage::disk('public')->exists($coverPath)) {
                $created = $vendor->portfolios()->create([
                    ...$meta,
                    'type' => 'image',
                    'path' => $coverPath,
                    'is_cover' => true,
                    'sort_order' => ($index * 100) + $sort++,
                ]);
                $keep[] = $created->id;
                $projectKeep[] = $created->id;
                $coverId = (int) $created->id;
            }

            foreach (array_values(array_filter(array_map('intval', $project['ids'] ?? []))) as $id) {
                $row = $vendor->portfolios()->whereKey($id)->first();
                if (! $row) {
                    continue;
                }
                $row->fill([
                    ...$meta,
                    'is_cover' => $coverId > 0 ? $row->id === $coverId : false,
                    'sort_order' => ($index * 100) + $sort++,
                ]);
                $row->save();
                $keep[] = $row->id;
                $projectKeep[] = $row->id;
            }

            foreach (array_values($project['file_paths'] ?? []) as $path) {
                if (! is_string($path) || ! Storage::disk('public')->exists($path)) {
                    continue;
                }
                $mime = Storage::disk('public')->mimeType($path) ?: '';
                $type = str_starts_with((string) $mime, 'video/')
                    ? 'video'
                    : (str_starts_with((string) $mime, 'audio/') ? 'audio' : 'image');
                $created = $vendor->portfolios()->create([
                    ...$meta,
                    'type' => $type,
                    'path' => $path,
                    'is_cover' => false,
                    'sort_order' => ($index * 100) + 50 + $sort++,
                ]);
                $keep[] = $created->id;
                $projectKeep[] = $created->id;
            }

            if ($projectKeep === [] && filled($meta['external_url'] ?? null)) {
                $created = $vendor->portfolios()->create([
                    ...$meta,
                    'type' => 'link',
                    'path' => '',
                    'is_cover' => true,
                    'sort_order' => $index * 100,
                ]);
                $keep[] = $created->id;
                $projectKeep[] = $created->id;
            }

            if ($projectKeep !== [] && $coverId > 0) {
                $vendor->portfolios()->whereIn('id', $projectKeep)->update(['is_cover' => false]);
                $vendor->portfolios()->whereKey($coverId)->update(['is_cover' => true]);
            }
        }

        $query = $vendor->portfolios();
        if ($keep !== []) {
            $query->whereNotIn('id', $keep);
        }
        $query->get()->each(function (Portfolio $item): void {
            if (filled($item->path)) {
                Storage::disk('public')->delete($item->path);
            }
            $item->delete();
        });
    }

    /**
     * @param  list<array<string, mixed>>  $projects
     * @return list<array<string, mixed>>
     */
    protected static function presentPendingProjects(array $projects): array
    {
        $out = [];
        foreach ($projects as $project) {
            if (! is_array($project)) {
                continue;
            }
            $files = [];
            if (! empty($project['cover_path'])) {
                $files[] = [
                    'id' => 0,
                    'name' => basename((string) $project['cover_path']),
                    'url' => self::publicUrl((string) $project['cover_path']),
                    'path' => $project['cover_path'],
                    'type' => 'image',
                    'kind' => 'image',
                    'is_cover' => true,
                ];
            }
            foreach ($project['file_paths'] ?? [] as $path) {
                if (! is_string($path)) {
                    continue;
                }
                $files[] = [
                    'id' => 0,
                    'name' => basename($path),
                    'url' => self::publicUrl($path),
                    'path' => $path,
                    'type' => 'image',
                    'kind' => 'image',
                    'is_cover' => false,
                ];
            }
            $out[] = [
                'id' => ($project['ids'][0] ?? 0),
                'ids' => $project['ids'] ?? [],
                'type' => $project['type'] ?? 'image',
                'title' => $project['title'] ?? 'Featured work',
                'location' => $project['location'] ?? null,
                'completed_on' => $project['completed_on'] ?? null,
                'external_url' => $project['external_url'] ?? null,
                'description' => $project['description'] ?? null,
                'is_featured' => (bool) ($project['is_featured'] ?? false),
                'cover_url' => self::publicUrl($project['cover_path'] ?? null),
                'cover_id' => $project['cover_id'] ?? null,
                'files' => $files,
                'media_count' => count($files),
                'photo_count' => count($files),
                'video_count' => 0,
            ];
        }

        return $out;
    }

    protected static function storePendingUpload(Request $request, Vendor $vendor, string $field, string $directory): ?string
    {
        $file = $request->files->get($field) ?? $request->file($field);
        if (! $file instanceof UploadedFile || ! $file->isValid()) {
            return null;
        }
        if (! Storage::disk('public')->exists($directory)) {
            Storage::disk('public')->makeDirectory($directory);
        }

        $stored = $file->store($directory, 'public');

        return is_string($stored) && $stored !== '' ? $stored : null;
    }

    /**
     * @param  list<string>  $slugs
     */
    public static function syncFilterTags(Vendor $vendor, array $slugs): void
    {
        $ids = FilterTag::query()
            ->where('is_active', true)
            ->whereIn('slug', array_values(array_filter($slugs)))
            ->pluck('id')
            ->all();

        $vendor->filterTags()->sync($ids);
    }

    /**
     * @param  array<string, mixed>  $project
     * @return list<array{path: string, kind: string}>
     */
    protected static function consumeProjectUploads(array $project): array
    {
        $moved = [];
        foreach (array_values($project['uploads'] ?? []) as $token) {
            if (! is_string($token) && ! is_numeric($token)) {
                continue;
            }
            $file = RegisterMedia::consume((string) $token);
            if ($file) {
                $moved[] = $file;
            }
        }

        return $moved;
    }

    /**
     * @param  list<array<string, mixed>>  $projects
     */
    public static function syncProjects(Request $request, Vendor $vendor, array $projects): void
    {
        $keep = [];

        foreach (array_values($projects) as $index => $project) {
            $ids = collect($project['ids'] ?? [])
                ->map(fn ($id): int => (int) $id)
                ->filter(fn (int $id): bool => $id > 0)
                ->values()
                ->all();
            $projectType = (string) ($project['type'] ?? 'image');
            $meta = [
                'title' => $project['title'],
                'location' => filled($project['location'] ?? null) ? trim((string) $project['location']) : null,
                'completed_on' => $project['completed_on'] ?? null,
                'external_url' => $project['external_url'] ?? null,
                'description' => $project['description'] ?? null,
                'is_featured' => (bool) ($project['is_featured'] ?? false),
            ];
            $coverId = (int) ($project['cover_id'] ?? 0);
            $coverUpload = $request->file('projects.'.$index.'.cover');
            $hasNewCover = $coverUpload instanceof UploadedFile;
            $projectKeep = [];
            $sort = 0;

            if ($hasNewCover) {
                $created = $vendor->portfolios()->create([
                    ...$meta,
                    'type' => 'image',
                    'path' => $coverUpload->store('portfolios', 'public'),
                    'is_cover' => true,
                    'sort_order' => ($index * 100) + $sort++,
                ]);
                $keep[] = $created->id;
                $projectKeep[] = $created->id;
                $coverId = (int) $created->id;
            }

            foreach ($ids as $id) {
                $row = $vendor->portfolios()->whereKey($id)->first();
                if (! $row) {
                    continue;
                }
                // New cover upload replaces any previous cover row not re-sent as gallery.
                if ($hasNewCover && $row->is_cover && $row->id !== $coverId) {
                    continue;
                }
                $row->fill([
                    ...$meta,
                    'type' => $row->type ?: $projectType,
                    'is_cover' => $coverId > 0 ? $row->id === $coverId : false,
                    'sort_order' => ($index * 100) + $sort++,
                ]);
                $row->save();
                $keep[] = $row->id;
                $projectKeep[] = $row->id;
            }

            $uploads = $request->file('projects.'.$index.'.files') ?? [];
            if ($uploads instanceof UploadedFile) {
                $uploads = [$uploads];
            }

            foreach (array_values($uploads) as $file) {
                if (! $file instanceof UploadedFile) {
                    continue;
                }
                $mime = (string) $file->getMimeType();
                $type = str_starts_with($mime, 'video/')
                    ? 'video'
                    : (str_starts_with($mime, 'audio/')
                        ? 'audio'
                        : 'image');
                $created = $vendor->portfolios()->create([
                    ...$meta,
                    'type' => in_array($type, ['image', 'video', 'audio', 'link'], true) ? $type : 'image',
                    'path' => $file->store('portfolios', 'public'),
                    'is_cover' => false,
                    'sort_order' => ($index * 100) + 50 + $sort++,
                ]);
                $keep[] = $created->id;
                $projectKeep[] = $created->id;
            }

            foreach (self::consumeProjectUploads($project) as $moved) {
                $created = $vendor->portfolios()->create([
                    ...$meta,
                    'type' => $moved['kind'],
                    'path' => $moved['path'],
                    'is_cover' => false,
                    'sort_order' => ($index * 100) + 50 + $sort++,
                ]);
                $keep[] = $created->id;
                $projectKeep[] = $created->id;
            }

            if ($projectKeep === [] && ($projectType === 'link' || filled($meta['external_url'] ?? null))) {
                $created = $vendor->portfolios()->create([
                    ...$meta,
                    'type' => 'link',
                    'path' => '',
                    'is_cover' => true,
                    'sort_order' => $index * 100,
                ]);
                $keep[] = $created->id;
                $projectKeep[] = $created->id;
            }

            if ($projectKeep !== []) {
                if ($coverId > 0) {
                    $vendor->portfolios()->whereIn('id', $projectKeep)->update(['is_cover' => false]);
                    $vendor->portfolios()->whereKey($coverId)->update(['is_cover' => true]);
                } else {
                    $first = $vendor->portfolios()->whereKey($projectKeep)->orderBy('sort_order')->first();
                    if ($first) {
                        $vendor->portfolios()->whereIn('id', $projectKeep)->update(['is_cover' => false]);
                        $first->forceFill(['is_cover' => true])->save();
                    }
                }
            }
        }

        $query = $vendor->portfolios();
        if ($keep !== []) {
            $query->whereNotIn('id', $keep);
        }
        $query->get()->each(function ($item): void {
            if (filled($item->path)) {
                Storage::disk('public')->delete($item->path);
            }
            $item->delete();
        });
    }

    /**
     * Sync open/blocked calendar slots. Booked slots stay locked and are never deleted here.
     *
     * @param  list<array<string, mixed>>  $slots
     */
    public static function syncAvailabilities(Vendor $vendor, array $slots): void
    {
        $keep = $vendor->availabilities()
            ->where('status', 'booked')
            ->pluck('id')
            ->all();

        foreach (array_values($slots) as $index => $slot) {
            if (! is_array($slot)) {
                continue;
            }

            $id = (int) ($slot['id'] ?? 0);
            $status = (string) ($slot['status'] ?? 'open');
            if (! in_array($status, ['open', 'blocked', 'booked'], true)) {
                $status = 'open';
            }

            if ($id > 0) {
                $row = $vendor->availabilities()->whereKey($id)->first();
                if (! $row) {
                    continue;
                }
                if ($row->status === 'booked') {
                    $keep[] = $row->id;

                    continue;
                }
                if ($status === 'booked') {
                    throw ValidationException::withMessages([
                        "availabilities.$index.status" => 'Booked slots can only be created by a booking.',
                    ]);
                }
                $row->fill([
                    'starts_at' => $slot['starts_at'],
                    'ends_at' => $slot['ends_at'],
                    'status' => $status,
                    'notes' => $slot['notes'] ?? null,
                ]);
                if ($row->ends_at <= $row->starts_at) {
                    throw ValidationException::withMessages([
                        "availabilities.$index.ends_at" => 'Ends must be after starts.',
                    ]);
                }
                $row->save();
                $keep[] = $row->id;

                continue;
            }

            if ($status === 'booked') {
                throw ValidationException::withMessages([
                    "availabilities.$index.status" => 'New slots must be open or blocked.',
                ]);
            }

            $created = $vendor->availabilities()->create([
                'starts_at' => $slot['starts_at'],
                'ends_at' => $slot['ends_at'],
                'status' => $status === 'blocked' ? 'blocked' : 'open',
                'notes' => $slot['notes'] ?? null,
            ]);
            if ($created->ends_at <= $created->starts_at) {
                $created->delete();
                throw ValidationException::withMessages([
                    "availabilities.$index.ends_at" => 'Ends must be after starts.',
                ]);
            }
            $keep[] = $created->id;
        }

        $vendor->availabilities()
            ->whereIn('status', ['open', 'blocked'])
            ->when($keep !== [], fn ($query) => $query->whereNotIn('id', $keep))
            ->delete();
    }

    /**
     * @return list<array<string, mixed>>
     */
    public static function presentAvailabilities(Vendor $vendor): array
    {
        return $vendor->availabilities
            ->sortBy('starts_at')
            ->values()
            ->map(fn (VendorAvailability $slot): array => [
                'id' => $slot->id,
                'starts_at' => $slot->starts_at?->toIso8601String(),
                'ends_at' => $slot->ends_at?->toIso8601String(),
                'status' => $slot->status,
                'notes' => $slot->notes,
                'locked' => $slot->status === 'booked',
            ])
            ->all();
    }

    /**
     * Group portfolio rows into projects (same title + completed_on + description).
     *
     * @return list<array<string, mixed>>
     */
    public static function presentProjects(Vendor $vendor): array
    {
        $vendor->loadMissing('portfolios');
        $groups = [];
        foreach ($vendor->portfolios->sortBy('sort_order') as $item) {
            $key = implode('|', [
                mb_strtolower(trim((string) $item->title)),
                (string) $item->location,
                (string) $item->completed_on,
                (string) $item->description,
                $item->is_featured ? '1' : '0',
            ]);
            if (! isset($groups[$key])) {
                $groups[$key] = [
                    'id' => $item->id,
                    'ids' => [],
                    'type' => $item->type,
                    'title' => $item->title ?: 'Featured work',
                    'location' => $item->location,
                    'completed_on' => $item->completed_on,
                    'external_url' => $item->external_url,
                    'description' => $item->description,
                    'is_featured' => (bool) $item->is_featured,
                    'cover_url' => null,
                    'cover_id' => null,
                    'files' => [],
                    'media_count' => 0,
                    'photo_count' => 0,
                    'video_count' => 0,
                    'audio_count' => 0,
                ];
            }
            $groups[$key]['ids'][] = $item->id;
            $kind = self::mediaKind($item);
            $path = filled($item->path) ? (string) $item->path : null;
            $url = $path ? self::publicUrl($path) : null;
            // Keep path-backed media even when the public URL cannot be resolved (admin FileUpload uses the path).
            if ($url || $path || $kind === 'link') {
                $file = [
                    'id' => $item->id,
                    'name' => $path ? basename($path) : ($item->title ?: 'Link'),
                    'url' => $url,
                    'path' => $path,
                    'type' => $item->type,
                    'kind' => $kind,
                    'is_cover' => (bool) $item->is_cover,
                    'external_url' => $item->external_url,
                ];
                $groups[$key]['files'][] = $file;
                $groups[$key]['media_count']++;
                if ($kind === 'image') {
                    $groups[$key]['photo_count']++;
                }
                if ($kind === 'video') {
                    $groups[$key]['video_count']++;
                }
                if ($kind === 'audio') {
                    $groups[$key]['audio_count']++;
                }
                if ($item->is_cover && $url && $kind === 'image') {
                    $groups[$key]['cover_url'] = $url;
                    $groups[$key]['cover_id'] = $item->id;
                }
            }
            if ($item->external_url && blank($groups[$key]['external_url'])) {
                $groups[$key]['external_url'] = $item->external_url;
            }
        }

        foreach ($groups as &$group) {
            if (! $group['cover_url']) {
                $cover = collect($group['files'])->firstWhere('kind', 'image');
                if ($cover) {
                    $group['cover_url'] = $cover['url'] ?? null;
                    $group['cover_id'] = $cover['id'] ?? null;
                }
            }
            $kinds = collect($group['files'])->pluck('kind')->unique()->values();
            $group['type'] = $kinds->contains('video') && $kinds->contains('image')
                ? 'gallery'
                : ($kinds->first() ?: $group['type']);
        }
        unset($group);

        return array_values($groups);
    }

    /**
     * Sync Filament admin / vendor-panel project groups (cover + many photos/videos).
     *
     * @param  list<array<string, mixed>>  $groups
     */
    public static function syncAdminProjectGroups(Vendor $vendor, array $groups): void
    {
        $keep = [];

        foreach (array_values($groups) as $index => $group) {
            if (! is_array($group)) {
                continue;
            }
            $title = trim((string) ($group['title'] ?? ''));
            if ($title === '') {
                continue;
            }

            $meta = [
                'title' => $title,
                'location' => filled($group['location'] ?? null) ? trim((string) $group['location']) : null,
                'completed_on' => $group['completed_on'] ?? null,
                'description' => $group['description'] ?? null,
                'external_url' => $group['external_url'] ?? null,
                'is_featured' => (bool) ($group['is_featured'] ?? false),
            ];

            $cover = self::normalizeUploadPath($group['cover'] ?? null);
            $images = self::normalizeUploadList($group['images'] ?? []);
            $videos = array_values(array_unique(array_merge(
                self::normalizeUploadList($group['saved_videos'] ?? []),
                self::normalizeUploadList($group['videos'] ?? []),
            )));
            $audios = self::normalizeUploadList($group['audios'] ?? []);
            if ($cover && \App\Models\Deliverable::kindFromPath($cover) !== 'image') {
                if (\App\Models\Deliverable::kindFromPath($cover) === 'video') {
                    array_unshift($videos, $cover);
                }
                $cover = null;
            }
            $order = 0;

            if ($cover) {
                $images = array_values(array_filter($images, fn (string $path): bool => $path !== $cover));
            }

            if ($cover) {
                $keep[] = self::upsertPortfolioMedia($vendor, $meta, [
                    'type' => 'image',
                    'path' => $cover,
                    'is_cover' => true,
                    'sort_order' => ($index * 100) + $order++,
                ])->id;
            }

            foreach ($audios as $path) {
                $keep[] = self::upsertPortfolioMedia($vendor, $meta, [
                    'type' => 'audio',
                    'path' => $path,
                    'is_cover' => false,
                    'sort_order' => ($index * 100) + $order++,
                ])->id;
            }

            foreach ($images as $path) {
                $keep[] = self::upsertPortfolioMedia($vendor, $meta, [
                    'type' => 'image',
                    'path' => $path,
                    'is_cover' => $cover === null && $order === 0,
                    'sort_order' => ($index * 100) + $order++,
                ])->id;
            }

            foreach ($videos as $path) {
                $keep[] = self::upsertPortfolioMedia($vendor, $meta, [
                    'type' => 'video',
                    'path' => $path,
                    'is_cover' => false,
                    'sort_order' => ($index * 100) + $order++,
                ])->id;
            }

            if ($order === 0 && filled($meta['external_url'])) {
                $keep[] = self::upsertPortfolioMedia($vendor, $meta, [
                    'type' => 'link',
                    'path' => '',
                    'is_cover' => true,
                    'sort_order' => ($index * 100),
                ])->id;
            }
        }

        $query = $vendor->portfolios();
        if ($keep !== []) {
            $query->whereNotIn('id', $keep);
        }
        $query->get()->each(function (Portfolio $item): void {
            if (filled($item->path)) {
                Storage::disk('public')->delete($item->path);
            }
            $item->delete();
        });
    }

    /**
     * @return list<array<string, mixed>>
     */
    public static function presentProjectsForAdmin(Vendor $vendor): array
    {
        return array_map(function (array $project): array {
            $files = collect($project['files'] ?? []);
            $cover = $files->first(
                fn (array $file): bool => ($file['is_cover'] ?? false) && ($file['kind'] ?? '') === 'image'
            ) ?? $files->firstWhere('kind', 'image');

            return [
                'title' => $project['title'],
                'location' => $project['location'] ?? null,
                'completed_on' => $project['completed_on'],
                'description' => $project['description'],
                'external_url' => $project['external_url'],
                'is_featured' => $project['is_featured'],
                'cover' => is_array($cover) ? ($cover['path'] ?? null) : null,
                'cover_url' => is_array($cover)
                    ? ($cover['url'] ?? self::publicUrl(is_string($cover['path'] ?? null) ? $cover['path'] : null))
                    : null,
                'images' => $files->where('kind', 'image')
                    ->when($cover, fn ($collection) => $collection->reject(fn ($file) => ($file['path'] ?? null) === ($cover['path'] ?? null)))
                    ->pluck('path')
                    ->filter()
                    ->values()
                    ->all(),
                'saved_videos' => $files->where('kind', 'video')->pluck('path')->filter()->values()->all(),
                'saved_video_options' => $files->where('kind', 'video')
                    ->filter(fn (array $file): bool => filled($file['path'] ?? null))
                    ->mapWithKeys(function (array $file): array {
                        $path = (string) $file['path'];

                        return [$path => (string) ($file['name'] ?? basename($path))];
                    })
                    ->all(),
                'saved_video_urls' => $files->where('kind', 'video')
                    ->filter(fn (array $file): bool => filled($file['path'] ?? null))
                    ->mapWithKeys(function (array $file): array {
                        $path = (string) $file['path'];

                        return [$path => (string) ($file['url'] ?? self::publicUrl($path) ?? '')];
                    })
                    ->all(),
                'videos' => [],
                'audios' => $files->where('kind', 'audio')->pluck('path')->filter()->values()->all(),
            ];
        }, self::presentProjects($vendor));
    }

    /**
     * @param  array<string, mixed>  $meta
     * @param  array<string, mixed>  $media
     */
    protected static function upsertPortfolioMedia(Vendor $vendor, array $meta, array $media): Portfolio
    {
        $existing = null;
        if (filled($media['path'] ?? null)) {
            $existing = $vendor->portfolios()
                ->where('path', $media['path'])
                ->where('title', $meta['title'])
                ->first();
        }

        $payload = [
            ...$meta,
            'type' => $media['type'],
            'path' => $media['path'] ?? '',
            'is_cover' => (bool) ($media['is_cover'] ?? false),
            'sort_order' => (int) ($media['sort_order'] ?? 0),
        ];

        if ($existing) {
            $existing->fill($payload)->save();

            return $existing;
        }

        return $vendor->portfolios()->create($payload);
    }

    /**
     * @param  mixed  $value
     * @return list<string>
     */
    protected static function normalizeUploadList(mixed $value): array
    {
        if ($value instanceof UploadedFile) {
            return [self::storeUploaded($value)];
        }
        if (! is_array($value)) {
            $one = self::normalizeUploadPath($value);

            return $one ? [$one] : [];
        }

        $paths = [];
        foreach ($value as $item) {
            if ($item instanceof UploadedFile) {
                $paths[] = self::storeUploaded($item);

                continue;
            }
            $path = self::normalizeUploadPath($item);
            if ($path) {
                $paths[] = $path;
            }
        }

        return array_values(array_unique($paths));
    }

    protected static function normalizeUploadPath(mixed $value): ?string
    {
        if ($value instanceof UploadedFile) {
            return self::storeUploaded($value);
        }
        if (! is_string($value) || trim($value) === '') {
            return null;
        }
        $path = ltrim($value, '/');
        if (str_starts_with($path, 'storage/')) {
            $path = substr($path, strlen('storage/'));
        }
        if (str_contains($path, '://')) {
            $marker = '/storage/';
            $pos = strpos($path, $marker);
            if ($pos !== false) {
                $path = substr($path, $pos + strlen($marker));
            } else {
                return null;
            }
        }

        return $path;
    }

    protected static function storeUploaded(UploadedFile $file): string
    {
        return $file->store('portfolios', 'public');
    }

    protected static function mediaKind(Portfolio $item): string
    {
        if (in_array($item->type, ['video', 'audio'], true)) {
            return $item->type;
        }
        if ($item->type === 'link' || (blank($item->path) && filled($item->external_url))) {
            return 'link';
        }
        $path = strtolower((string) $item->path);
        if (str_ends_with($path, '.mp4') || str_ends_with($path, '.mov') || str_ends_with($path, '.webm')) {
            return 'video';
        }
        if (preg_match('/\\.(aac|flac|m4a|mp3|ogg|opus|wav|wma)$/', $path) === 1) {
            return 'audio';
        }

        return 'image';
    }

    public static function assertIdentityImages(Request $request, ?Vendor $vendor = null): void
    {
        self::assertUploadSucceeded($request, [
            'profile_photo' => 'Personal photo',
            'national_id_image' => 'National ID card',
            'cover_image' => 'Cover image',
        ]);

        $messages = [];
        foreach ([
            'profile_photo' => 'Add a personal photo.',
            'national_id_image' => 'Upload your national ID card.',
            'cover_image' => 'Add a cover image.',
        ] as $field => $message) {
            if (! $request->hasFile($field) && ! self::hasStoredMedia($vendor?->{$field})) {
                $messages[$field] = $message;
            }
        }

        if ($messages !== []) {
            throw ValidationException::withMessages($messages);
        }
    }

    /**
     * Surface PHP ini upload failures (file too large) instead of silently skipping
     * the file and leaving admin with empty National ID / Cover fields.
     *
     * @param  array<string, string>  $labels
     */
    public static function assertUploadSucceeded(Request $request, array $labels): void
    {
        $messages = [];
        foreach ($labels as $field => $label) {
            // hasFile() is false for UPLOAD_ERR_INI_SIZE — read the bag directly.
            $file = $request->files->get($field);
            if (! $file instanceof UploadedFile) {
                continue;
            }
            if ($file->isValid()) {
                continue;
            }
            $messages[$field] = in_array($file->getError(), [UPLOAD_ERR_INI_SIZE, UPLOAD_ERR_FORM_SIZE], true)
                ? $label.' is too large. Use a smaller photo (under 10 MB) and try again.'
                : $label.' upload failed. Please try again.';
        }

        if ($messages !== []) {
            throw ValidationException::withMessages($messages);
        }
    }

    public static function storeIdentityFiles(Request $request, Vendor $vendor): void
    {
        self::assertUploadSucceeded($request, [
            'profile_photo' => 'Personal photo',
            'national_id_image' => 'National ID card',
            'cover_image' => 'Cover image',
        ]);
        self::storeImage($request, $vendor, 'profile_photo', 'vendors/photos');
        self::storeImage($request, $vendor, 'national_id_image', 'vendors/ids');
        self::storeImage($request, $vendor, 'cover_image', 'vendors/covers');

        // Filament empty uploads historically wrote the string "0" — never keep that.
        foreach (['profile_photo', 'national_id_image', 'cover_image'] as $field) {
            if (! self::hasStoredMedia($vendor->{$field})) {
                $vendor->{$field} = null;
            }
        }
    }

    protected static function storeImage(Request $request, Vendor $vendor, string $field, string $directory): void
    {
        $file = $request->files->get($field);
        if (! $file instanceof UploadedFile) {
            $file = $request->file($field);
        }
        if (! $file instanceof UploadedFile) {
            return;
        }
        if (! $file->isValid()) {
            throw ValidationException::withMessages([
                $field => in_array($file->getError(), [UPLOAD_ERR_INI_SIZE, UPLOAD_ERR_FORM_SIZE], true)
                    ? 'Photo is too large. Use a smaller image (under 10 MB) and try again.'
                    : 'Photo upload failed. Please try again.',
            ]);
        }

        $current = $vendor->{$field};
        if (self::hasStoredMedia($current) && is_string($current)
            && ! str_starts_with($current, 'http://')
            && ! str_starts_with($current, 'https://')) {
            Storage::disk('public')->delete($current);
        }

        try {
            if (! Storage::disk('public')->exists($directory)) {
                Storage::disk('public')->makeDirectory($directory);
            }
            $stored = $file->store($directory, 'public');
        } catch (\Throwable $e) {
            report($e);
            throw ValidationException::withMessages([
                $field => 'Could not store the photo on the server. Please try again.',
            ]);
        }
        if (! is_string($stored) || $stored === '' || $stored === '0' || ! Storage::disk('public')->exists($stored)) {
            throw ValidationException::withMessages([
                $field => 'Could not store the photo on the server. Please try again.',
            ]);
        }
        $vendor->{$field} = $stored;

        if ($field === 'profile_photo') {
            $user = $vendor->user;
            if ($user) {
                if (self::hasStoredMedia($user->avatar) && is_string($user->avatar)
                    && ! str_starts_with($user->avatar, 'http://')
                    && ! str_starts_with($user->avatar, 'https://')
                    && $user->avatar !== $stored) {
                    Storage::disk('public')->delete($user->avatar);
                }
                $user->forceFill(['avatar' => $stored])->save();
            }
        }
    }

    /**
     * True when the DB value points at a real public-disk file or an absolute URL.
     */
    public static function hasStoredMedia(mixed $path): bool
    {
        if (! is_string($path)) {
            return false;
        }
        $path = trim($path);
        if ($path === '' || $path === '0') {
            return false;
        }
        if (str_starts_with($path, 'http://') || str_starts_with($path, 'https://')) {
            return true;
        }

        $relative = ltrim(str_replace('\\', '/', $path), '/');
        if (str_starts_with($relative, 'storage/')) {
            $relative = substr($relative, strlen('storage/'));
        }

        return $relative !== '' && $relative !== '0' && Storage::disk('public')->exists($relative);
    }

    /**
     * Normalize bad Filament/app leftovers ("0", missing files) before admin fill/save.
     *
     * @param  array<string, mixed>  $data
     * @param  Vendor|null  $existing  When set, empty FileUpload fields keep the stored path
     *                                 so admin Save does not wipe app-uploaded National ID / Cover.
     * @return array<string, mixed>
     */
    public static function scrubIdentityMedia(array $data, ?Vendor $existing = null): array
    {
        foreach (['profile_photo', 'national_id_image', 'cover_image'] as $field) {
            if (! array_key_exists($field, $data)) {
                continue;
            }
            $value = $data[$field];
            if (is_array($value)) {
                $value = $value[0] ?? null;
                $data[$field] = $value;
            }
            if ($value instanceof UploadedFile) {
                continue;
            }
            if (self::hasStoredMedia($value)) {
                continue;
            }
            if ($existing && self::hasStoredMedia($existing->{$field})) {
                // Keep the DB file — Filament sent empty/false/"0".
                unset($data[$field]);
                continue;
            }
            $data[$field] = null;
        }

        return $data;
    }

    /**
     * Identity FileUpload state for admin / vendor panel — same media clients see.
     * Falls back to user avatar + portfolio cover when dedicated columns are empty.
     *
     * @return array{profile_photo: ?string, national_id_image: ?string, cover_image: ?string}
     */
    public static function identityMediaForAdminForm(Vendor $vendor): array
    {
        $vendor->loadMissing(['portfolios', 'user']);

        $data = self::scrubIdentityMedia([
            'profile_photo' => $vendor->profile_photo,
            'national_id_image' => $vendor->national_id_image,
            'cover_image' => $vendor->cover_image,
        ]);

        if (! self::hasStoredMedia($data['profile_photo'] ?? null)) {
            $avatar = $vendor->user?->avatar;
            if (self::hasStoredMedia($avatar)) {
                $data['profile_photo'] = is_string($avatar) ? $avatar : null;
            }
        }

        if (! self::hasStoredMedia($data['cover_image'] ?? null)) {
            $cover = $vendor->portfolios->firstWhere('is_cover', true)?->path
                ?? $vendor->portfolios->firstWhere('is_featured', true)?->path
                ?? $vendor->portfolios->sortBy('sort_order')->first()?->path;
            if (self::hasStoredMedia($cover)) {
                $data['cover_image'] = is_string($cover) ? $cover : null;
            }
        }

        return [
            'profile_photo' => is_string($data['profile_photo'] ?? null) ? $data['profile_photo'] : null,
            'national_id_image' => is_string($data['national_id_image'] ?? null) ? $data['national_id_image'] : null,
            'cover_image' => is_string($data['cover_image'] ?? null) ? $data['cover_image'] : null,
        ];
    }

    public static function publicUrl(?string $path): ?string
    {
        if (! self::hasStoredMedia($path)) {
            return null;
        }

        if (str_starts_with((string) $path, 'http://') || str_starts_with((string) $path, 'https://')) {
            return $path;
        }

        $relative = ltrim(str_replace('\\', '/', (string) $path), '/');
        if (str_starts_with($relative, 'storage/')) {
            $relative = substr($relative, strlen('storage/'));
        }

        return asset('storage/'.$relative);
    }

    protected static function number(mixed $value): ?float
    {
        if ($value === null || $value === '') {
            return null;
        }

        return (float) $value;
    }
}
