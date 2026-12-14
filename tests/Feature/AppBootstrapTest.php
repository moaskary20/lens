<?php

namespace Tests\Feature;

use App\Models\Setting;
use App\Support\AppUpdate;
use Database\Seeders\LensSeeder;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

class AppBootstrapTest extends TestCase
{
    use RefreshDatabase;

    public function test_mobile_bootstrap_exposes_the_current_platform_logo(): void
    {
        Storage::fake('public');
        Storage::disk('public')->put('branding/lens-logo.png', 'logo');
        Setting::setValue('platform.logo', 'branding/lens-logo.png');

        $this->getJson('/api/app/bootstrap')
            ->assertOk()
            ->assertJsonPath('logo', asset('storage/branding/lens-logo.png'));
    }

    public function test_mobile_bootstrap_exposes_force_update_policy(): void
    {
        Http::fake([
            'play.google.com/*' => Http::response('[[["10.0.1"]]]', 200),
            'itunes.apple.com/*' => Http::response(['results' => [['version' => '10.0.2']]], 200),
        ]);

        Setting::setValue('platform.force_update', true);
        Setting::setValue('platform.android_min_version', '9.9.9');
        Setting::setValue('platform.ios_min_version', '9.9.8');
        Setting::setValue('platform.android_store_url', 'https://play.google.com/store/apps/details?id=app.lens.lens');
        Setting::setValue('platform.ios_store_url', 'https://apps.apple.com/app/id123');
        Setting::setValue('platform.update_title', 'Update Lens');
        Setting::setValue('platform.update_message', 'Please update to continue.');

        $this->getJson('/api/app/bootstrap')
            ->assertOk()
            ->assertJsonPath('app_update.force_update', true)
            ->assertJsonPath('app_update.android_min_version', '10.0.1')
            ->assertJsonPath('app_update.ios_min_version', '10.0.2')
            ->assertJsonPath('app_update.android_store_version', '10.0.1')
            ->assertJsonPath('app_update.ios_store_version', '10.0.2')
            ->assertJsonPath('app_update.android_store_url', 'https://play.google.com/store/apps/details?id=app.lens.lens')
            ->assertJsonPath('app_update.ios_store_url', 'https://apps.apple.com/app/id123')
            ->assertJsonPath('app_update.title', 'Update Lens')
            ->assertJsonPath('app_update.message', 'Please update to continue.');

        $this->assertSame(1, AppUpdate::compareVersions('10.0.1', '9.9.9'));
    }

    public function test_videographer_and_reels_registration_fields_include_primary_extras(): void
    {
        $this->seed(LensSeeder::class);

        $payload = $this->getJson('/api/app/bootstrap')->assertOk();
        $videographer = collect($payload->json('vendor_register'))
            ->firstWhere('slug', 'videographer');
        $reels = collect($payload->json('vendor_register'))
            ->firstWhere('slug', 'reels');
        $specialties = collect($videographer['fields'] ?? [])
            ->firstWhere('key', 'specialties');
        $reelsSpecialties = collect($reels['fields'] ?? [])
            ->firstWhere('key', 'specialties');
        $videographerExtras = collect($videographer['fields'] ?? [])
            ->firstWhere('key', 'extras.primary_extras');
        $reelsExtras = collect($reels['fields'] ?? [])
            ->firstWhere('key', 'extras.primary_extras');

        $this->assertSame('Primary specialties', $specialties['label'] ?? null);
        $this->assertSame('multi', $specialties['type'] ?? null);
        $this->assertSame('Primary specialties', $reelsSpecialties['label'] ?? null);
        $this->assertSame('multi', $reelsSpecialties['type'] ?? null);
        $this->assertSame('Primary extras', $videographerExtras['label'] ?? null);
        $this->assertSame('multi', $videographerExtras['type'] ?? null);
        $this->assertSame('Primary extras', $reelsExtras['label'] ?? null);
        $this->assertSame('multi', $reelsExtras['type'] ?? null);
        $this->assertSame(
            [
                'Cinematic Video',
                'Drone Photography',
                'Wedding Services',
                'RAW unedited photos',
                'High-end retouching',
                'Fast delivery 24-48h',
            ],
            array_column($videographerExtras['options'] ?? [], 'label'),
        );
        $this->assertSame(
            [
                'Cinematic Video',
                'Drone Photography',
                'Wedding Services',
                'RAW unedited photos',
                'High-end retouching',
                'Fast delivery 24-48h',
            ],
            array_column($reelsExtras['options'] ?? [], 'label'),
        );
        $this->assertSame(
            'extras.primary_extras',
            collect($videographer['fields'] ?? [])->last()['key'] ?? null,
        );
        $this->assertSame(
            'extras.primary_extras',
            collect($reels['fields'] ?? [])->last()['key'] ?? null,
        );
    }

    public function test_mobile_home_payload_follows_admin_features(): void
    {
        $this->seed(LensSeeder::class);

        $payload = $this->getJson('/api/app/bootstrap')
            ->assertOk()
            ->assertJsonPath('name', 'Lens')
            ->assertJsonPath('tagline', 'Find. Book. Create.')
            ->assertJsonPath('features.ai_assistant', true)
            ->assertJsonPath('features.vendor_photographers', true)
            ->assertJsonPath('vendor_types.0.slug', 'photographer')
            ->assertJsonPath('popular.0.vendors.0.display_name', 'Fahad Studio Light');

        $this->assertNotEmpty($payload->json('popular.0.vendors.0.cover_url'));
        $this->assertGreaterThan(1, count($payload->json('vendor_types')));
        $typeSlugs = collect($payload->json('vendor_types'))->pluck('slug')->all();
        foreach (['photographer', 'videographer', 'reels', 'model', 'studio', 'ugc', 'food_stylist'] as $requiredSlug) {
            $this->assertContains($requiredSlug, $typeSlugs);
        }
        $this->assertNotEmpty($payload->json('categories'));
        $this->assertContains('wedding', collect($payload->json('categories'))->pluck('slug')->all());
        $this->assertContains('fnb', collect($payload->json('categories'))->pluck('slug')->all());
        $this->assertNotEmpty($payload->json('cities'));
        $this->assertNotEmpty($payload->json('banks'));
        $this->assertNotEmpty($payload->json('telecom_wallets'));
        $register = collect($payload->json('vendor_register'))->keyBy('slug');
        $this->assertTrue($register->has('photographer'));
        $this->assertContains('Camera type', collect($register['photographer']['fields'])->pluck('label')->all());
        $this->assertContains('Lenses available', collect($register['photographer']['fields'])->pluck('label')->all());
        $this->assertContains('Primary specialties', collect($register['photographer']['fields'])->pluck('label')->all());
        $this->assertContains('Primary specialties', collect($register['videographer']['fields'])->pluck('label')->all());
        $this->assertContains('Half-day price (6 hours)', collect($register['photographer']['pricing'])->pluck('label')->all());
        $this->assertSame('Half day / full day', $register['photographer']['pricing_model']);
        $this->assertNotEmpty($register['photographer']['pricing_models']);
        $studioFields = collect($register['studio']['fields'])->pluck('label')->all();
        $this->assertContains('Studio Type', $studioFields);
        $this->assertContains('Features & equipment', $studioFields);
        $this->assertNotContains('Studio areas', $studioFields);
        $this->assertNotContains('Studio Size (m²)', $studioFields);
        $this->assertNotContains('Studio amenities', $studioFields);
        $this->assertNotContains('Equipment included', $studioFields);
        $modelGender = collect($register['model']['fields'])->firstWhere('key', 'filter.model_identity');
        $this->assertSame('choice', $modelGender['type'] ?? null);
        $modelAge = collect($register['model']['fields'])->firstWhere('key', 'filter.model_age');
        $this->assertSame('choice', $modelAge['type'] ?? null);
        $modelSize = collect($register['model']['fields'])->firstWhere('key', 'extras.model_size');
        $this->assertSame('select', $modelSize['type'] ?? null);
        $this->assertContains('Large', collect($modelSize['options'] ?? [])->pluck('label')->all());
        $ugcLabels = collect($register['ugc']['fields'])->pluck('label')->all();
        $this->assertContains('Category / Niche', $ugcLabels);
        $this->assertNotContains('Experience', $ugcLabels, implode(', ', $ugcLabels));
        $this->assertNotContains('About', $ugcLabels, implode(', ', $ugcLabels));

        $popular = collect($payload->json('popular'))->keyBy('slug');
        $this->assertTrue($popular->has('studio'));
        $this->assertGreaterThan(1, count($popular['photographer']['vendors']));

        foreach (['photographer', 'videographer', 'reels', 'model', 'studio', 'ugc', 'food_stylist'] as $slug) {
            $this->assertTrue($popular->has($slug), 'Missing popular section for '.$slug);
            $this->assertGreaterThanOrEqual(3, count($popular[$slug]['vendors']));
            foreach ($popular[$slug]['vendors'] as $vendor) {
                $this->assertNotEmpty($vendor['cover_url']);
                $this->assertNotEmpty($vendor['profile_photo_url']);
            }
        }

        $this->assertIsNumeric($payload->json('popular.0.vendors.0.rating_avg'));
        $this->assertNotEmpty($payload->json('popular.0.vendors.0.tags'));
        $this->assertNotNull($payload->json('popular.0.vendors.0.starting_from'));

        $catalog = collect($payload->json('filter_catalog'))->keyBy('slug');
        $this->assertTrue($catalog->has('model_identity'));
        $this->assertTrue($catalog->has('model_category'));
        $this->assertTrue($catalog->has('model_age'));
        $this->assertTrue($catalog->has('model_height'));
        $this->assertFalse($catalog->has('model_tops'));
        $this->assertFalse($catalog->has('model_pants'));
        $this->assertTrue($catalog->has('model_shoes'));
        $this->assertTrue($catalog->has('search_cities'));
        $this->assertSame(['Men', 'Women', 'Kids'], collect($catalog['model_identity']['options'])->pluck('label')->all());
        $this->assertContains('Fashion', collect($catalog['model_category']['options'])->pluck('label')->all());
        $this->assertContains('Acting', collect($catalog['model_category']['options'])->pluck('label')->all());
        $this->assertContains('Social Media', collect($catalog['model_category']['options'])->pluck('label')->all());
        $this->assertContains('1 year', collect($catalog['model_age']['options'])->pluck('label')->all());
        $this->assertContains('6 years', collect($catalog['model_age']['options'])->pluck('label')->all());
        $this->assertContains('1 - 6', collect($catalog['model_age']['options'])->pluck('label')->all());
        $this->assertContains('7 - 12', collect($catalog['model_age']['options'])->pluck('label')->all());
        $this->assertContains('13 - 17', collect($catalog['model_age']['options'])->pluck('label')->all());
        $this->assertContains('70 - 90', collect($catalog['model_height']['options'])->pluck('label')->all());
        $this->assertContains('110 - 130', collect($catalog['model_height']['options'])->pluck('label')->all());
        $this->assertContains('200+', collect($catalog['model_height']['options'])->pluck('label')->all());
        $this->assertContains('9', collect($catalog['model_shoes']['options'])->pluck('label')->all());
        $this->assertContains('45+', collect($catalog['model_shoes']['options'])->pluck('label')->all());
        $this->assertContains('Cairo', collect($catalog['search_cities']['options'])->pluck('label')->all());
        $this->assertContains('6th of October', collect($catalog['search_cities']['options'])->pluck('label')->all());
        $this->assertContains('10th of Ramadan', collect($catalog['search_cities']['options'])->pluck('label')->all());
        $this->assertContains('4.0+', collect($catalog['rating']['options'])->pluck('label')->all());
        $this->assertContains('This Week', collect($catalog['availability']['options'])->pluck('label')->all());
        $this->assertTrue($catalog->has('studio_type'));
        $this->assertTrue($catalog->has('studio_areas'));
        $this->assertTrue($catalog->has('studio_hourly'));
        $this->assertTrue($catalog->has('studio_size'));
        $this->assertTrue($catalog->has('studio_features'));
        $this->assertContains('Photo Studio', collect($catalog['studio_type']['options'])->pluck('label')->all());
        $this->assertContains('Podcast Studio', collect($catalog['studio_type']['options'])->pluck('label')->all());
        $this->assertContains('Zamalek', collect($catalog['studio_areas']['options'])->pluck('label')->all());
        $this->assertContains('Sheikh Zayed', collect($catalog['studio_areas']['options'])->pluck('label')->all());
        $this->assertContains('2,000+', collect($catalog['studio_hourly']['options'])->pluck('label')->all());
        $this->assertContains('Under 50', collect($catalog['studio_size']['options'])->pluck('label')->all());
        $this->assertContains('Makeup Room', collect($catalog['studio_features']['options'])->pluck('label')->all());
        $this->assertContains('Natural Light', collect($catalog['studio_features']['options'])->pluck('label')->all());
        $this->assertContains('3.5+', collect($catalog['rating']['options'])->pluck('label')->all());
        $this->assertTrue($catalog->has('ugc_niche'));
        $this->assertTrue($catalog->has('ugc_cities'));
        $this->assertTrue($catalog->has('ugc_accent'));
        $this->assertTrue($catalog->has('ugc_followers'));
        $this->assertTrue($catalog->has('ugc_content'));
        $this->assertTrue($catalog->has('ugc_gender'));
        $this->assertTrue($catalog->has('ugc_language'));
        $this->assertContains('Beauty', collect($catalog['ugc_niche']['options'])->pluck('label')->all());
        $this->assertContains('Food & Beverages', collect($catalog['ugc_niche']['options'])->pluck('label')->all());
        $this->assertContains('Sharm El Sheikh', collect($catalog['ugc_cities']['options'])->pluck('label')->all());
        $this->assertContains('Shami (Levantine)', collect($catalog['ugc_accent']['options'])->pluck('label')->all());
        $this->assertContains('500K - 1M+', collect($catalog['ugc_followers']['options'])->pluck('label')->all());
        $this->assertContains('Product Demo', collect($catalog['ugc_content']['options'])->pluck('label')->all());
        $this->assertContains('Non-binary', collect($catalog['ugc_gender']['options'])->pluck('label')->all());
        $this->assertContains('Bilingual', collect($catalog['ugc_language']['options'])->pluck('label')->all());
        $this->assertContains('Any Time', collect($catalog['availability']['options'])->pluck('label')->all());
        $this->assertTrue($catalog->has('food_expertise'));
        $this->assertTrue($catalog->has('food_cuisine'));
        $this->assertTrue($catalog->has('food_cities'));
        $this->assertTrue($catalog->has('food_content'));
        $this->assertContains('Recipe Development', collect($catalog['food_expertise']['options'])->pluck('label')->all());
        $this->assertContains('Props Styling', collect($catalog['food_expertise']['options'])->pluck('label')->all());
        $this->assertContains('Desserts & Bakery', collect($catalog['food_cuisine']['options'])->pluck('label')->all());
        $this->assertContains('Fine Dining', collect($catalog['food_cuisine']['options'])->pluck('label')->all());
        $this->assertContains('Sharm El Sheikh', collect($catalog['food_cities']['options'])->pluck('label')->all());
        $this->assertContains('Recipe Video', collect($catalog['food_content']['options'])->pluck('label')->all());
        $this->assertContains('Social Media Content', collect($catalog['food_content']['options'])->pluck('label')->all());

        $listing = $this->getJson('/api/app/vendors?vendor_type=photographer')->assertOk();
        $this->assertGreaterThanOrEqual(3, count($listing->json('vendors')));
        $listing->assertJsonPath('title', 'Photographers');

        $profile = $this->getJson('/api/app/vendors/'.$listing->json('vendors.0.id'))->assertOk();
        $this->assertNotEmpty($profile->json('display_name'));
        $this->assertIsInt($profile->json('completed_sessions'));
        $this->assertIsInt($profile->json('assisted_sessions'));
        $this->assertIsInt($profile->json('years_experience'));
        $this->assertIsInt($profile->json('client_satisfaction'));
        $this->assertGreaterThanOrEqual(0, $profile->json('client_satisfaction'));
        $this->assertLessThanOrEqual(100, $profile->json('client_satisfaction'));
        $this->assertNotEmpty($profile->json('portfolio'));
        $this->assertNotEmpty($profile->json('portfolio_filters'));
        $this->assertNotEmpty($profile->json('tagline'));
        $this->assertNotEmpty($profile->json('packages'));
        $packageKeys = collect($profile->json('packages'))->pluck('key')->all();
        $this->assertNotEmpty(array_intersect($packageKeys, ['half_day', 'full_day', 'hourly', 'per_video']));
        foreach ($profile->json('packages') as $package) {
            $this->assertGreaterThan(0, (float) $package['price']);
        }
        $this->assertNotEmpty($profile->json('project_types'));
        foreach ($profile->json('project_types') as $type) {
            $this->assertNotEmpty($type['slug'] ?? null);
            $this->assertNotEmpty($type['label'] ?? null);
        }

        Setting::setValue('features.ai_assistant', false);

        $hiddenFeatures = $this->getJson('/api/app/bootstrap')->assertOk();
        $hiddenFeatures->assertJsonPath('features.ai_assistant', false);

        // App categories follow Admin → Vendor Types → Enabled (is_active).
        \App\Models\VendorType::query()->where('slug', 'videographer')->update(['is_active' => false]);
        $hiddenType = $this->getJson('/api/app/bootstrap')->assertOk();
        $this->assertFalse(collect($hiddenType->json('vendor_types'))->contains(fn ($type) => $type['slug'] === 'videographer'));

        \App\Models\VendorType::query()->create([
            'slug' => 'drone_pilot',
            'name_en' => 'Drone Pilots',
            'name_ar' => 'طيارون درون',
            'is_active' => true,
            'sort_order' => 99,
            'pricing_model' => 'half_full_day',
            'pricing_model_id' => \App\Models\PricingModel::query()->where('slug', 'half_full_day')->value('id'),
        ]);
        $withCustom = $this->getJson('/api/app/bootstrap')->assertOk();
        $this->assertTrue(collect($withCustom->json('vendor_types'))->contains(fn ($type) => $type['slug'] === 'drone_pilot'));
        $this->assertContains('Drone Pilots', collect($withCustom->json('vendor_types'))->pluck('label')->all());
    }
}
