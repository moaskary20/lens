<?php

namespace App\Console\Commands;

use App\Models\Badge;
use App\Models\Category;
use App\Models\City;
use App\Models\Portfolio;
use App\Models\User;
use App\Models\Vendor;
use App\Models\VendorType;
use App\Support\VendorPhotos;
use App\Support\VendorProfile;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Str;

class SeedSectionVendors extends Command
{
    protected $signature = 'lens:seed-section-vendors
        {--per-type=5 : Marketplace vendors with photos required in each section}';

    protected $description = 'Ensure every marketplace vendor type has photo-ready vendors';

    public function handle(): int
    {
        $needed = max(1, (int) $this->option('per-type'));
        $cairo = City::query()->where('name_en', 'Cairo')->first()
            ?? City::query()->orderBy('id')->first();
        $alexandria = City::query()->where('name_en', 'Alexandria')->first()
            ?? $cairo;
        $verifiedBadgeId = Badge::query()->where('slug', 'verified')->value('id');
        $types = VendorType::query()->marketplace()->orderBy('sort_order')->orderBy('name_en')->get();

        if ($types->isEmpty()) {
            $this->error('No marketplace vendor types found.');

            return self::FAILURE;
        }

        foreach ($types as $type) {
            $this->fillMissingPhotos($type);
            $have = $this->photoReadyCount($type);
            $created = 0;
            while ($have < $needed) {
                $this->createVendor($type, $have, $cairo?->id, $alexandria?->id, $verifiedBadgeId);
                $have++;
                $created++;
            }
            $this->line(sprintf(
                '%s (%s): %d photo vendors (%d new)',
                $type->name_en ?: $type->slug,
                $type->slug,
                $have,
                $created,
            ));
        }

        $this->info('Done.');

        return self::SUCCESS;
    }

    protected function photoReadyQuery(VendorType $type)
    {
        return Vendor::query()
            ->marketplaceVisible()
            ->where('vendor_type_id', $type->id)
            ->whereNotNull('profile_photo')
            ->where('profile_photo', '!=', '')
            ->whereNotNull('cover_image')
            ->where('cover_image', '!=', '');
    }

    protected function photoReadyCount(VendorType $type): int
    {
        return $this->photoReadyQuery($type)->count();
    }

    protected function fillMissingPhotos(VendorType $type): void
    {
        $vendors = Vendor::query()
            ->marketplaceVisible()
            ->where('vendor_type_id', $type->id)
            ->orderBy('id')
            ->get();

        foreach ($vendors as $index => $vendor) {
            $updates = [];
            if (! filled($vendor->profile_photo)) {
                $updates['profile_photo'] = VendorPhotos::portrait($type->slug, (int) $vendor->id + $index);
            }
            if (! filled($vendor->cover_image)) {
                $updates['cover_image'] = VendorPhotos::cover($type->slug, (int) $vendor->id + $index);
            }
            if ($updates !== []) {
                $vendor->forceFill($updates)->save();
            }
            $this->ensurePortfolio($vendor, $type->slug);
        }
    }

    protected function createVendor(
        VendorType $type,
        int $index,
        ?int $cairoId,
        ?int $alexandriaId,
        mixed $verifiedBadgeId,
    ): Vendor {
        $slug = $type->slug;
        $n = $index + 1;
        $person = $this->person($slug, $index);
        $email = 'section.'.$slug.'.'.$n.'@lens.app';
        $phone = sprintf('0107%02d%05d', $type->id % 100, ($index + 1) * 17 + (crc32($slug) % 800));
        $cityId = $index % 2 === 0 ? ($alexandriaId ?: $cairoId) : ($cairoId ?: $alexandriaId);
        $seed = crc32($slug.$n);

        $user = User::query()->updateOrCreate(
            ['email' => $email],
            [
                'name' => $person['name'],
                'phone' => $this->uniquePhone($phone, $email),
                'password' => Hash::make('password'),
                'role' => 'vendor',
                'city_id' => $cityId,
                'is_active' => true,
                'locale' => 'en',
                'avatar' => VendorPhotos::portrait($slug, $seed),
            ],
        );

        $prices = $this->prices($slug, $index);
        $vendor = Vendor::query()->updateOrCreate(
            ['user_id' => $user->id],
            array_merge($prices, [
                'vendor_type_id' => $type->id,
                'city_id' => $cityId,
                'display_name' => $person['display'],
                'bio' => $person['display'].' is a '.$type->name_en.' on Lens, booking campaigns across Egypt.',
                'verification_status' => 'verified',
                'is_active' => true,
                'is_featured' => $index === 0,
                'profile_photo' => VendorPhotos::portrait($slug, $seed),
                'cover_image' => VendorPhotos::cover($slug, $seed),
                'years_experience' => 3 + ($index % 8),
                'completed_sessions' => 10 + $index * 3,
                'assisted_sessions' => 2 + $index,
                'booked_sessions' => 14 + $index * 3,
                'accepted_sessions' => 12 + $index * 3,
                'rejected_sessions' => 1,
                'failed_sessions' => 0,
                'rating_avg' => 4.5 + (($index % 5) * 0.1),
                'rating_count' => 12 + $index * 4,
                'client_satisfaction' => 90 + $index,
                'response_minutes' => 15 + $index * 5,
                'contact_phone' => $user->phone,
                'contact_email' => $email,
            ]),
        );

        if (VendorProfile::isFollowersOnlyType($slug)) {
            $id = (int) $vendor->id;
            $vendor->forceFill([
                'instagram_followers' => 8000 + (($id * 17359) % 92000),
                'tiktok_followers' => 5000 + (($id * 24691) % 65000),
                'facebook_followers' => 7000 + (($id * 31469) % 88000),
                'instagram' => 'https://instagram.com/lens'.$id,
                'tiktok_url' => 'https://tiktok.com/@lens'.$id,
                'facebook_url' => 'https://facebook.com/lens'.$id,
            ])->save();
        }

        if ($verifiedBadgeId) {
            $vendor->badges()->syncWithoutDetaching([$verifiedBadgeId]);
        }

        $categorySlugs = match ($slug) {
            'food_stylist' => ['fnb', 'product'],
            'studio' => ['product', 'photosession'],
            'model' => ['photosession', 'product'],
            default => ['events', 'product'],
        };
        $categoryIds = Category::query()->whereIn('slug', $categorySlugs)->pluck('id');
        if ($categoryIds->isNotEmpty()) {
            $vendor->categories()->sync($categoryIds);
        }

        $this->ensurePortfolio($vendor, $slug);

        return $vendor;
    }

    protected function ensurePortfolio(Vendor $vendor, string $slug): void
    {
        $vendor->loadMissing('portfolios');
        $hasMedia = $vendor->portfolios->contains(
            fn (Portfolio $item): bool => filled($item->path) || filled($item->external_url)
        );
        if ($hasMedia) {
            return;
        }

        $groups = VendorPhotos::projectGroups($slug, (int) $vendor->id, 3, 3);
        $sort = 1;
        foreach ($groups as $group) {
            foreach ($group['images'] as $imageIndex => $url) {
                Portfolio::query()->create([
                    'vendor_id' => $vendor->id,
                    'type' => 'image',
                    'path' => $url,
                    'title' => $group['title'],
                    'description' => $group['description'],
                    'completed_on' => $group['completed_on'],
                    'is_featured' => (bool) $group['is_featured'],
                    'is_cover' => $imageIndex === 0,
                    'sort_order' => $sort++,
                ]);
            }
        }
    }

    /**
     * @return array{name: string, display: string}
     */
    protected function person(string $slug, int $index): array
    {
        $first = ['Amira', 'Karim', 'Nour', 'Youssef', 'Layla', 'Omar', 'Hana', 'Tarek', 'Mariam', 'Ziad'];
        $last = ['Hassan', 'Farouk', 'Said', 'Nabil', 'Adel', 'Kamal', 'Fouad', 'Rashid', 'Samir', 'Lotfy'];
        $name = $first[$index % count($first)].' '.$last[($index + 3) % count($last)];
        $label = Str::headline(str_replace('_', ' ', $slug));

        return [
            'name' => $name,
            'display' => $name.' '.$label,
        ];
    }

    /**
     * @return array<string, mixed>
     */
    protected function prices(string $slug, int $index): array
    {
        $bump = $index * 80;

        return match ($slug) {
            'studio' => [
                'hourly_price' => 220 + $bump,
                'half_day_price' => null,
                'full_day_price' => null,
                'per_video_price' => null,
                'per_minute_price' => null,
            ],
            'ugc', 'reels', 'ai_motion', 'ai_video' => [
                'hourly_price' => null,
                'half_day_price' => null,
                'full_day_price' => null,
                'per_video_price' => 750 + $bump,
                'per_minute_price' => null,
            ],
            'voice' => [
                'hourly_price' => null,
                'half_day_price' => null,
                'full_day_price' => null,
                'per_video_price' => null,
                'per_minute_price' => 300 + $bump,
            ],
            default => [
                'hourly_price' => null,
                'half_day_price' => 1400 + $bump,
                'full_day_price' => 2500 + $bump,
                'per_video_price' => null,
                'per_minute_price' => null,
            ],
        };
    }

    protected function uniquePhone(string $phone, string $email): string
    {
        $owner = User::query()->where('phone', $phone)->first();
        if (! $owner || $owner->email === $email) {
            return $phone;
        }

        return '010'.str_pad((string) (abs(crc32($email)) % 100000000), 8, '0', STR_PAD_LEFT);
    }
}
