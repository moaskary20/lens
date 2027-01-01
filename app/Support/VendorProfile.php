<?php

namespace App\Support;

use App\Models\City;
use App\Models\FilterGroup;
use App\Models\PricingModel;
use App\Models\PricingModelField;
use App\Models\Vendor;
use App\Models\VendorType;
use App\Support\BookProjectCatalog;
use Carbon\Carbon;
use Filament\Actions\Action;
use Filament\Forms\Components\BaseFileUpload;
use Filament\Forms\Components\CheckboxList;
use Filament\Forms\Components\DatePicker;
use Filament\Forms\Components\FileUpload;
use Filament\Forms\Components\Hidden;
use Filament\Forms\Components\Placeholder;
use Filament\Forms\Components\Radio;
use Filament\Forms\Components\Repeater;
use Filament\Forms\Components\Select;
use Filament\Forms\Components\Textarea;
use Filament\Forms\Components\TextInput;
use Filament\Forms\Components\Toggle;
use Filament\Forms\Components\ToggleButtons;
use Filament\Schemas\Components\Section;
use Filament\Schemas\Components\Utilities\Get;
use Illuminate\Support\HtmlString;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

class VendorProfile
{
    public static function firstMediaPath(mixed $state): ?string
    {
        if (is_string($state)) {
            $path = trim($state);

            return $path !== '' ? $path : null;
        }
        if (is_array($state)) {
            foreach (['path', 'url', 0] as $key) {
                if (! array_key_exists($key, $state)) {
                    continue;
                }
                $nested = self::firstMediaPath($state[$key]);
                if ($nested) {
                    return $nested;
                }
            }
            foreach ($state as $value) {
                $nested = self::firstMediaPath($value);
                if ($nested) {
                    return $nested;
                }
            }
        }

        return null;
    }

    /**
     * App / API vendor media lives on the public disk. Keep http(s) seed URLs previewable in Filament too.
     */
    public static function publicMediaUpload(string $name): FileUpload
    {
        $resolveUrl = static function (string $file): ?string {
            $url = VendorAppProfile::publicUrl($file);
            if ($url) {
                return $url;
            }

            $relative = ltrim(str_replace('\\', '/', $file), '/');
            if (str_starts_with($relative, 'storage/')) {
                $relative = substr($relative, strlen('storage/'));
            }

            $disk = Storage::disk('public');
            if ($relative === '' || ! $disk->exists($relative)) {
                return null;
            }

            return Str::of($disk->url($relative))->toString();
        };

        return FileUpload::make($name)
            ->disk('public')
            ->visibility('public')
            ->fetchFileInformation(false)
            ->openable()
            ->downloadable()
            ->getOpenableFileUrlUsing(fn (string $file): ?string => $resolveUrl($file))
            ->getDownloadableFileUrlUsing(fn (string $file): ?string => $resolveUrl($file))
            ->getUploadedFileUsing(function (BaseFileUpload $component, string $file, string|array|null $storedFileNames) use ($resolveUrl): ?array {
                $url = $resolveUrl($file);
                $pathName = parse_url((string) ($url ?: $file), PHP_URL_PATH) ?: $file;
                $relative = ltrim(str_replace('\\', '/', $file), '/');
                if (str_starts_with($relative, 'storage/')) {
                    $relative = substr($relative, strlen('storage/'));
                }
                $extension = strtolower(pathinfo($relative !== '' ? $relative : (string) $pathName, PATHINFO_EXTENSION));
                $isHeavy = in_array($extension, ['mp4', 'mov', 'm4v', 'webm', 'avi', 'mkv', 'mp3', 'wav', 'aac', 'flac', 'ogg', 'm4a'], true);
                $name = (is_array($storedFileNames) ? ($storedFileNames[$file] ?? null) : $storedFileNames)
                    ?? basename((string) $pathName)
                    ?: 'file';

                if ($isHeavy) {
                    return [
                        'name' => $name,
                        'size' => 0,
                        'type' => 'application/octet-stream',
                        'url' => $url,
                    ];
                }
                if (! $url) {
                    return null;
                }

                $disk = Storage::disk($component->getDiskName());
                $existsLocally = $relative !== '' && $disk->exists($relative);

                return [
                    'name' => $name,
                    'size' => $existsLocally ? $disk->size($relative) : 0,
                    'type' => $existsLocally ? ($disk->mimeType($relative) ?: 'image/jpeg') : 'image/jpeg',
                    'url' => $url,
                ];
            });
    }

    /**
     * @var list<string>
     */
    public const GEAR_EXTRA_KEYS = [
        'cameras',
        'lenses',
        'lighting',
        'camera_kit',
        'stabilization',
        'devices',
    ];

    /**
     * Free-text gear / equipment fields by vendor type (shown as title + text on the vendor profile).
     *
     * @var array<string, array<string, string>> vendor type slug => [extras key => label]
     */
    public const FREE_TEXT_GEAR_BY_TYPE = [
        'photographer' => [
            'camera_type' => 'Camera type',
            'lenses_available' => 'Lenses available',
            'lighting_gear' => 'Lighting gear',
            'photo_extras' => 'Equipments extras',
        ],
        'videographer' => [
            'video_quality' => 'Camera type',
            'video_gear' => 'Lights',
            'delivery_formats_notes' => 'Lenses',
            'other_equipments' => 'Other equipments',
        ],
        'reels' => [
            'mobile_type' => 'Mobile type',
            'light_type' => 'Light type',
            'other_equipments' => 'Other equipments',
        ],
        'studio' => [
            'studio_features' => 'Features & equipment',
        ],
        'model' => [
            'model_experience_notes' => 'Work experience',
        ],
        'ugc' => [
        ],
        'food_stylist' => [
            'food_expertise_notes' => 'Expertise & styling',
            'food_content_notes' => 'Content type',
            'addon_notes' => 'Add-on notes',
        ],
    ];

    /**
     * Flat map of every free-text gear key => label (all vendor types).
     *
     * @var array<string, string>
     */
    public const FREE_TEXT_GEAR_FIELDS = [
        'camera_type' => 'Camera type',
        'lenses_available' => 'Lenses available',
        'lighting_gear' => 'Lighting gear',
        'photo_extras' => 'Equipments extras',
        'video_quality' => 'Camera type',
        'video_gear' => 'Lights',
        'delivery_formats_notes' => 'Lenses',
        'mobile_type' => 'Mobile type',
        'light_type' => 'Light type',
        'other_equipments' => 'Other equipments',
        'studio_features' => 'Features & equipment',
        'model_experience_notes' => 'Work experience',
        'food_expertise_notes' => 'Expertise & styling',
        'food_content_notes' => 'Content type',
        'addon_notes' => 'Add-on notes',
    ];

    /**
     * Filter-group slugs replaced by free-text fields on create/edit (still usable in client search).
     *
     * @var list<string>
     */
    public const FREE_TEXT_FILTER_SLUGS = [
        'camera',
        'lenses',
        'lighting',
        'photo_extras',
        'video_quality',
        'video_gear',
        'reels',
        'studio_features',
        'studio_sets',
        'studio_amenities',
        'studio_equipment',
        'model_tops',
        'model_pants',
        'ugc_content',
        'food_expertise',
        'food_content',
        'food_stylist',
    ];

    public static function slug(Get $get, ?Vendor $record = null): ?string
    {
        $id = $get('vendor_type_id')
            ?? $get('../../vendor_type_id')
            ?? $record?->vendor_type_id;

        return self::slugFromId($id);
    }

    public static function slugFromId(int|string|null $id): ?string
    {
        if (! $id) {
            return null;
        }

        return VendorType::query()->whereKey($id)->value('slug');
    }

    public static function is(Get $get, ?Vendor $record, string ...$slugs): bool
    {
        $slug = self::slug($get, $record);

        return $slug !== null && in_array($slug, $slugs, true);
    }

    /**
     * Bloggers / instructors only collect social follower counts (no gear Type profile).
     */
    public static function isFollowersOnlyType(?string $slug): bool
    {
        return in_array($slug, [
            'bloggers',
            'blogger',
            'instructor',
            'instructors',
            'influencer',
            'influencers',
        ], true);
    }

    public static function usesLocationPortfolio(?string $slug): bool
    {
        return in_array($slug, ['studio', 'model'], true);
    }

    public static function portfolioTabLabel(?string $slug): string
    {
        return self::usesLocationPortfolio($slug) ? 'Previous locations' : 'Previous projects';
    }

    public static function projectTitleLabel(?string $slug): string
    {
        return self::usesLocationPortfolio($slug) ? 'Location name' : 'Project title';
    }

    public static function calendarTitle(?string $slug = null): string
    {
        return 'Calendar';
    }

    /**
     * Weekly open/close + one or more From/To windows — same model as the mobile app.
     */
    public static function weeklyHoursRepeater(): Repeater
    {
        return Repeater::make('weekDays')
            ->label('Weekly hours')
            ->helperText('Open each weekday and add one or more From → To windows. Saving publishes them for the next '.VendorWeeklyHours::WEEKS_AHEAD.' weeks. Booked slots stay locked.')
            ->schema([
                Hidden::make('weekday'),
                Hidden::make('label'),
                Toggle::make('open')
                    ->label(fn (Get $get): string => (string) ($get('label') ?: 'Day'))
                    ->helperText(fn (Get $get): string => $get('open') ? 'Open for booking' : 'Closed')
                    ->inline(false)
                    ->live(),
                Repeater::make('windows')
                    ->label('Available times')
                    ->schema([
                        Select::make('start')
                            ->label('From')
                            ->options(VendorWeeklyHours::timeOptions())
                            ->native(false)
                            ->required(),
                        Select::make('end')
                            ->label('To')
                            ->options(VendorWeeklyHours::timeOptions())
                            ->native(false)
                            ->required(),
                    ])
                    ->columns(2)
                    ->defaultItems(1)
                    ->minItems(1)
                    ->addActionLabel('Add From → To')
                    ->deleteAction(fn (Action $action): Action => $action->requiresConfirmation())
                    ->reorderable(false)
                    ->visible(fn (Get $get): bool => (bool) $get('open'))
                    ->columnSpanFull(),
            ])
            ->columns(1)
            ->addable(false)
            ->deletable(false)
            ->reorderable(false)
            ->collapsible(false)
            ->itemLabel(function (array $state): ?string {
                $label = (string) ($state['label'] ?? 'Day');
                if (! ($state['open'] ?? false)) {
                    return $label.' · Closed';
                }
                $windows = is_array($state['windows'] ?? null) ? $state['windows'] : [];
                $count = count($windows);

                return $label.' · Open · '.$count.' window'.($count === 1 ? '' : 's');
            })
            ->default(VendorWeeklyHours::defaults())
            ->columnSpanFull();
    }

    /**
     * @return \Closure(Get, Vendor|null): bool
     */
    public static function visibleFor(string ...$slugs): \Closure
    {
        return fn (Get $get, ?Vendor $record = null): bool => self::is($get, $record, ...$slugs);
    }

    /**
     * @return array<string, string>
     */
    public static function specialtyOptions(): array
    {
        return [
            'wedding' => 'Wedding',
            'product' => 'Product',
            'editorial' => 'Editorial',
            'corporate' => 'Corporate',
            'fnb' => 'Food & drinks',
            'events' => 'Events',
            'photosession' => 'Personal photoshoot',
        ];
    }

    /**
     * @return array<string, string>
     */
    public static function studioRooms(): array
    {
        return [
            'bedroom' => 'Bedroom set',
            'kitchen' => 'Full working kitchen',
            'cyclorama' => 'Cyclorama wall',
            'green_screen' => 'Chroma green screen',
            'brick' => 'Industrial brick wall',
            'podcast' => 'Podcast room',
        ];
    }

    /**
     * @return array<string, string>
     */
    public static function foodAddons(): array
    {
        return [
            'recipe_development' => 'Recipe development',
            'prop_sourcing' => 'Prop sourcing',
            'food_staging' => 'Food styling & staging',
        ];
    }

    /**
     * @return array<string, string>
     */
    public static function modelExperience(): array
    {
        return [
            'commercial' => 'Commercial & TV ads',
            'fashion' => 'Fashion & lookbooks',
            'editorial' => 'Editorial & magazine',
            'ecommerce' => 'E-commerce',
            'actor' => 'Actor',
        ];
    }

    /**
     * @return array<string, string>
     */
    public static function deliveryFormatOptions(): array
    {
        return [
            '4K' => '4K',
            'ProRes' => 'ProRes',
            'MP4' => 'MP4',
            'Log' => 'Log / Rec.709',
        ];
    }

    /**
     * Filter groups shown on mobile filter screens that a vendor should answer.
     *
     * @return list<string>
     */
    public static function profileSkipSlugs(): array
    {
        return [
            'project_type',
            'location',
            'availability',
            'budget',
            'rating',
            'search_cities',
            'studio_hourly',
            'studio_areas',
            'studio_size',
            'ugc_price',
            'ugc_cities',
            'ugc_accent',
            'ugc_followers',
            'food_price',
            'model_sizes',
            'model_experience',
            'ugc',
            'food_stylist',
            ...self::FREE_TEXT_FILTER_SLUGS,
        ];
    }

    /**
     * @return array<string, string>
     */
    public static function freeTextGearFieldsFor(?string $slug): array
    {
        if ($slug === null) {
            return [];
        }

        return self::FREE_TEXT_GEAR_BY_TYPE[$slug] ?? [];
    }

    /**
     * Clothing size options for model registration / profile.
     *
     * @return array<string, string>
     */
    public static function modelSizeOptions(): array
    {
        return [
            'XS' => 'XS',
            'S' => 'S',
            'M' => 'M',
            'Large' => 'Large',
            'XL' => 'XL',
            'XXL' => 'XXL',
            'XXXL' => 'XXXL',
        ];
    }

    /**
     * @return list<\Filament\Schemas\Components\Component>
     */
    public static function freeTextGearFields(?string $slug = null): array
    {
        $map = $slug ? self::freeTextGearFieldsFor($slug) : self::FREE_TEXT_GEAR_FIELDS;
        $fields = [];
        foreach ($map as $key => $label) {
            $fields[] = Textarea::make('extras.'.$key)
                ->label($label)
                ->rows(3)
                ->placeholder('Write freely — brands, models, kits, features, or notes')
                ->columnSpanFull();
        }

        return $fields;
    }

    /**
     * @return list<array{label: string, value: string}>
     */
    public static function presentFreeTextGear(?Vendor $vendor): array
    {
        if (! $vendor) {
            return [];
        }

        $extras = is_array($vendor->extras) ? $vendor->extras : [];
        $slug = $vendor->vendorType?->slug;
        $map = self::freeTextGearFieldsFor($slug);
        if ($map === [] && ! array_key_exists((string) $slug, self::FREE_TEXT_GEAR_BY_TYPE)) {
            $map = self::FREE_TEXT_GEAR_FIELDS;
        }

        $items = [];
        if ($slug === 'studio') {
            $locations = $extras['studio_locations'] ?? null;
            if (is_array($locations)) {
                $joined = implode(', ', array_values(array_filter(array_map('strval', $locations))));
                if ($joined !== '') {
                    $items[] = ['label' => 'Locations', 'value' => $joined];
                }
            }
        }
        if ($slug === 'model') {
            $size = $extras['model_size'] ?? $extras['model_sizes_notes'] ?? null;
            if (is_array($size)) {
                $size = implode(', ', array_filter(array_map('strval', $size)));
            }
            $size = trim((string) $size);
            if ($size !== '') {
                $items[] = ['label' => 'Size', 'value' => $size];
            }
            foreach (['hair_color' => 'Hair color', 'eye_color' => 'Eye color'] as $key => $label) {
                $value = trim((string) ($extras[$key] ?? ''));
                if ($value !== '') {
                    $items[] = ['label' => $label, 'value' => $value];
                }
            }
        }
        if ($slug === 'reels') {
            foreach ([
                'instagram_url' => 'Instagram / Reels sample link',
            ] as $key => $label) {
                $value = trim((string) ($extras[$key] ?? ''));
                if ($value !== '') {
                    $items[] = ['label' => $label, 'value' => $value];
                }
            }
        }
        foreach ($map as $key => $label) {
            $raw = $extras[$key] ?? null;
            if (is_array($raw)) {
                $raw = implode(', ', array_filter(array_map('strval', $raw)));
            }
            $value = trim((string) $raw);
            if ($value === '') {
                continue;
            }
            $items[] = ['label' => $label, 'value' => $value];
        }

        return $items;
    }

    /**
     * Type-profile filter groups filled at registration — public vendor profile (not Identity Instagram).
     *
     * @return list<array{label: string, value: string}>
     */
    public static function presentFilterProfile(?Vendor $vendor): array
    {
        if (! $vendor) {
            return [];
        }

        $slug = $vendor->vendorType?->slug;
        if (self::isFollowersOnlyType($slug)) {
            return [];
        }

        $vendor->loadMissing('filterTags.group');
        $byGroup = [];
        foreach ($vendor->filterTags as $tag) {
            $groupSlug = $tag->group?->slug ?: $tag->group_key;
            if (! $groupSlug || in_array($groupSlug, self::FREE_TEXT_FILTER_SLUGS, true)) {
                continue;
            }
            $label = $tag->group?->name ?: str_replace('_', ' ', (string) $groupSlug);
            $name = trim((string) ($tag->name_en ?: $tag->name_ar));
            if ($name === '') {
                continue;
            }
            $byGroup[$groupSlug]['label'] = $label;
            $byGroup[$groupSlug]['values'][] = $name;
        }

        $items = [];
        foreach (self::filterProfileGroups($slug) as $group) {
            $row = $byGroup[$group->slug] ?? null;
            if (! $row) {
                continue;
            }
            $values = array_values(array_unique($row['values'] ?? []));
            if ($values === []) {
                continue;
            }
            $items[] = [
                'label' => $group->name ?: $row['label'],
                'value' => implode(', ', $values),
            ];
        }

        return $items;
    }

    /**
     * Registration type-profile fields for the public app vendor page (Instagram identity link excluded).
     *
     * @return list<array{label: string, value: string}>
     */
    public static function presentPublicTypeProfile(?Vendor $vendor): array
    {
        if (! $vendor) {
            return [];
        }

        $items = array_merge(
            self::presentFilterProfile($vendor),
            self::presentFreeTextGear($vendor),
        );

        if (is_array($vendor->specialties) && $vendor->specialties !== []) {
            $joined = implode(', ', array_values(array_filter(array_map(
                fn ($item): string => trim((string) $item),
                $vendor->specialties,
            ))));
            if ($joined !== '') {
                $items[] = ['label' => 'Primary specialties', 'value' => $joined];
            }
        }

        return $items;
    }

    /**
     * @return \Illuminate\Support\Collection<int, FilterGroup>
     */
    public static function filterProfileGroups(?string $slug = null)
    {
        return FilterGroup::query()
            ->where('is_active', true)
            ->whereNotIn('slug', self::profileSkipSlugs())
            ->when(
                $slug,
                fn ($query) => $query->whereJsonContains('vendor_type_slugs', $slug),
                fn ($query) => $query->whereJsonLength('vendor_type_slugs', '>', 0),
            )
            ->with(['options' => fn ($query) => $query->where('is_active', true)->orderBy('sort_order')])
            ->orderBy('sort_order')
            ->get()
            ->filter(fn (FilterGroup $group): bool => $group->options->isNotEmpty())
            ->values();
    }

    /**
     * @return list<\Filament\Schemas\Components\Component>
     */
    public static function filterProfileFields(): array
    {
        $fields = [];

        foreach (self::filterProfileGroups() as $group) {
            $typeSlugs = array_values(array_filter($group->vendor_type_slugs ?? []));
            if ($typeSlugs === []) {
                continue;
            }

            $fields[] = CheckboxList::make('profile_filters.'.$group->slug)
                ->label($group->name)
                ->helperText($group->description ?: 'Same options clients use on the mobile filter screen.')
                ->options($group->options->pluck('name_en', 'id'))
                ->columns(2)
                ->columnSpanFull()
                ->visible(self::visibleFor(...$typeSlugs));
        }

        return $fields;
    }

    /**
     * @param  array<string, mixed>  $profileFilters
     * @return list<int>
     */
    public static function flattenProfileFilters(array $profileFilters): array
    {
        return collect($profileFilters)
            ->flatten()
            ->filter(fn ($id): bool => is_numeric($id))
            ->map(fn ($id): int => (int) $id)
            ->unique()
            ->values()
            ->all();
    }

    /**
     * @return array<string, list<int>>
     */
    public static function hydrateProfileFilters(?Vendor $vendor): array
    {
        if (! $vendor) {
            return [];
        }

        $grouped = [];
        foreach ($vendor->filterTags()->with('group')->get() as $tag) {
            $slug = $tag->group?->slug ?: $tag->group_key;
            if (! $slug) {
                continue;
            }
            $grouped[$slug][] = $tag->id;
        }

        return $grouped;
    }

    /**
     * @param  array<string, mixed>  $profileFilters
     */
    public static function syncProfileFilters(Vendor $vendor, array $profileFilters, array $extraIds = []): void
    {
        $ids = array_values(array_unique(array_merge(
            self::flattenProfileFilters($profileFilters),
            array_map('intval', $extraIds),
        )));

        $vendor->filterTags()->sync($ids);
    }

    /**
     * @return list<\Filament\Schemas\Components\Component>
     */
    public static function typeSections(): array
    {
        return [
            Placeholder::make('pick_vendor_type')
                ->hiddenLabel()
                ->content('Choose a vendor type on the Identity tab. Matching filter-screen fields will appear here.')
                ->visible(fn (Get $get, ?Vendor $record = null): bool => self::slug($get, $record) === null),

            Section::make('Filter profile')
                ->description('Marketplace discovery tags clients use on mobile filter screens (gender, city, studio type, etc.). Equipment and gear are written freely in the type extras below.')
                ->schema(self::filterProfileFields())
                ->visible(fn (Get $get, ?Vendor $record = null): bool => self::slug($get, $record) !== null
                    && ! self::isFollowersOnlyType(self::slug($get, $record))
                    && self::filterProfileGroups(self::slug($get, $record))->isNotEmpty()),

            Section::make('Photographer extras')
                ->description('Write camera, lenses, lighting, and extras freely. Clients see the title and your text on the vendor profile.')
                ->visible(self::visibleFor('photographer'))
                ->schema([
                    ...self::freeTextGearFields('photographer'),
                    CheckboxList::make('specialties')->label('Primary specialties')
                        ->options(self::specialtyOptions())
                        ->columns(2)
                        ->columnSpanFull(),
                    Placeholder::make('photographer_projects_hint')
                        ->hiddenLabel()
                        ->content('Add a photo portfolio grid under Previous projects (images of completed shoots).')
                        ->columnSpanFull(),
                ]),

            Section::make('Videographer extras')
                ->description('Write camera type, lights, lenses, and other equipments freely — same style as photographer Camera type.')
                ->visible(self::visibleFor('videographer'))
                ->schema([
                    ...self::freeTextGearFields('videographer'),
                    Placeholder::make('videographer_projects_hint')
                        ->hiddenLabel()
                        ->content('Add video reel highlights under Previous projects (upload clips or paste a reel URL).')
                        ->columnSpanFull(),
                ]),

            Section::make('Mobile Reels extras')
                ->description('Write mobile type, light type, and other equipments freely. Add samples under Previous projects.')
                ->visible(self::visibleFor('reels'))
                ->schema([
                    ...self::freeTextGearFields('reels'),
                    TextInput::make('extras.instagram_url')->label('Instagram / Reels sample link')->url()->columnSpanFull(),
                    Placeholder::make('reels_projects_hint')
                        ->hiddenLabel()
                        ->content('Add more social samples as Previous projects of type Link.')
                        ->columnSpanFull(),
                ]),

            Section::make('Studio extras')
                ->description('Choose studio locations and write features, amenities, and included equipment.')
                ->visible(self::visibleFor('studio'))
                ->schema([
                    CheckboxList::make('extras.studio_locations')
                        ->label('Locations')
                        ->options(fn (): array => collect(BookProjectCatalog::studioLocationOptions())->mapWithKeys(fn (string $label): array => [$label => $label])->all())
                        ->columns(2)
                        ->bulkToggleable()
                        ->columnSpanFull()
                        ->helperText('Same Locations list used when clients book this studio.'),
                    ...self::freeTextGearFields('studio'),
                    Placeholder::make('studio_calendar_hint')
                        ->hiddenLabel()
                        ->content('Add the studio gallery under Previous locations. After saving, set weekly open hours on the Calendar tab (multiple From → To windows per day).')
                        ->columnSpanFull(),
                ]),

            Section::make('Model extras')
                ->description('Choose size, write experience freely. Gender, category, age, height, and shoe size stay in Filter profile for Men · Women · Kids search.')
                ->visible(self::visibleFor('model'))
                ->schema([
                    Select::make('extras.model_size')
                        ->label('Size')
                        ->options(self::modelSizeOptions())
                        ->native(false)
                        ->searchable(),
                    ...self::freeTextGearFields('model'),
                    TextInput::make('extras.hair_color')->label('Hair color'),
                    TextInput::make('extras.eye_color')->label('Eye color'),
                    Placeholder::make('model_projects_hint')
                        ->hiddenLabel()
                        ->content('Upload a polished photo portfolio under Previous locations. After saving, set weekly open hours on the Calendar tab.')
                        ->columnSpanFull(),
                ]),

            Section::make('UGC extras')
                ->description('Years of experience and About are on Identity. Add UGC samples under Previous projects.')
                ->visible(self::visibleFor('ugc'))
                ->schema([
                    Placeholder::make('ugc_projects_hint')
                        ->hiddenLabel()
                        ->content('Add short-form UGC video samples under Previous projects (vertical video files or social links).')
                        ->columnSpanFull(),
                ]),

            Section::make('Food Stylist extras')
                ->description('Write expertise, content type, and add-ons freely.')
                ->visible(self::visibleFor('food_stylist'))
                ->schema([
                    ...self::freeTextGearFields('food_stylist'),
                    Placeholder::make('food_projects_hint')
                        ->hiddenLabel()
                        ->content('Add a food styling & staging portfolio under Previous projects.')
                        ->columnSpanFull(),
                ]),
        ];
    }

    /**
     * @return array<string, string>
     */
    public static function pricingModelOptions(Get $get, ?Vendor $record = null): array
    {
        $typeId = $get('vendor_type_id') ?: $record?->vendor_type_id;
        $type = $typeId ? VendorType::query()->find($typeId) : $record?->vendorType;

        return Pricing::modelsForVendorType($type)
            ->mapWithKeys(fn (PricingModel $model): array => [(string) $model->id => $model->name_en])
            ->all();
    }

    public static function pricingModelId(Get $get, ?Vendor $record = null): ?int
    {
        $typeId = $get('vendor_type_id') ?: $record?->vendor_type_id;
        $type = $typeId ? VendorType::query()->find($typeId) : $record?->vendorType;

        if (! $type) {
            return $record?->vendorType?->pricing_model_id;
        }

        $allowed = Pricing::modelsForVendorType($type);
        $selected = (int) ($get('extras.pricing_model_id') ?: data_get($record?->extras, 'pricing_model_id', 0));
        if ($selected > 0 && $allowed->contains('id', $selected)) {
            return $selected;
        }

        return $type->pricing_model_id ?: $allowed->first()?->id;
    }

    /**
     * @return list<\Filament\Schemas\Components\Component>
     */
    public static function pricingFields(): array
    {
        $fields = [
            Placeholder::make('pick_type_for_pricing')
                ->hiddenLabel()
                ->content('Choose a vendor type first. The admin-defined price fields for that type will appear here. You set the amounts; admin sets the logic.')
                ->visible(fn (Get $get, ?Vendor $record = null): bool => ! self::pricingModelId($get, $record)),
            Select::make('extras.pricing_model_id')
                ->label('Pricing model')
                ->options(fn (Get $get, ?Vendor $record = null): array => self::pricingModelOptions($get, $record))
                ->default(fn (Get $get, ?Vendor $record = null): ?string => ($id = self::pricingModelId($get, $record)) ? (string) $id : null)
                ->formatStateUsing(fn ($state, Get $get, ?Vendor $record = null): ?string => ($id = self::pricingModelId($get, $record)) ? (string) $id : (filled($state) ? (string) $state : null))
                ->dehydrateStateUsing(fn ($state): ?int => filled($state) ? (int) $state : null)
                ->live()
                ->native(false)
                ->required(fn (Get $get, ?Vendor $record = null): bool => count(self::pricingModelOptions($get, $record)) > 1)
                ->visible(fn (Get $get, ?Vendor $record = null): bool => count(self::pricingModelOptions($get, $record)) > 1)
                ->helperText('Choose how this vendor is priced (for example Per minute or Per video). Matching price fields appear below.')
                ->columnSpanFull(),
        ];

        foreach (PricingModelField::query()->orderBy('pricing_model_id')->orderBy('sort_order')->get() as $field) {
            $modelId = $field->pricing_model_id;
            $fields[] = TextInput::make($field->statePath())
                ->label($field->label)
                ->helperText($field->helper_text)
                ->numeric()
                ->prefix(Finance::currency())
                ->minValue(0)
                ->visible(fn (Get $get, ?Vendor $record = null): bool => (int) self::pricingModelId($get, $record) === (int) $modelId);
        }

        return $fields;
    }

    public static function projectsRepeater(): Repeater
    {
        $quotaMb = fn ($record = null): int => \App\Support\StorageQuota::portfolioQuotaMb(
            $record instanceof Vendor
                ? $record->vendorType?->slug
                : auth()->user()?->vendor?->vendorType?->slug
        );
        $maxKb = fn ($record = null): int => \App\Support\StorageQuota::portfolioMaxSizeKb(
            $record instanceof Vendor
                ? $record->vendorType?->slug
                : auth()->user()?->vendor?->vendorType?->slug
        );

        return Repeater::make('project_groups')
            ->label(fn (Get $get, ?Vendor $record = null): string => self::usesLocationPortfolio(self::slug($get, $record))
                ? 'Previous locations'
                : 'Completed projects')
            ->addActionLabel(fn (Get $get, ?Vendor $record = null): string => self::usesLocationPortfolio(self::slug($get, $record))
                ? 'Add previous location'
                : 'Add previous project')
            ->deleteAction(fn (Action $action): Action => $action->requiresConfirmation())
            ->itemLabel(function (array $state, Get $get, ?Vendor $record = null): HtmlString {
                $fallback = self::usesLocationPortfolio(self::slug($get, $record)) ? 'New location' : 'New project';
                $title = trim((string) ($state['title'] ?? '')) ?: $fallback;
                $coverUrl = is_string($state['cover_url'] ?? null) ? trim((string) $state['cover_url']) : '';
                if ($coverUrl === '') {
                    $cover = self::firstMediaPath($state['cover'] ?? null)
                        ?? self::firstMediaPath($state['images'] ?? null);
                    $coverUrl = $cover ? (string) VendorAppProfile::publicUrl($cover) : '';
                }

                $thumbnail = $coverUrl !== ''
                    ? '<img src="'.e($coverUrl).'" alt="" width="112" height="84" style="width:112px;height:84px;object-fit:cover;border-radius:10px;background:#1a1c20;flex-shrink:0;display:block">'
                    : '<span aria-hidden="true" style="display:block;width:112px;height:84px;border-radius:10px;background:#2a2d34;flex-shrink:0"></span>';

                return new HtmlString(
                    '<span style="display:inline-flex;align-items:center;gap:12px">'.$thumbnail.'<span>'.e($title).'</span></span>',
                );
            })
            ->defaultItems(0)
            ->collapsed()
            ->cloneable()
            ->reorderable()
            ->schema([
                TextInput::make('title')
                    ->label(fn (Get $get, ?Vendor $record = null): string => self::projectTitleLabel(self::slug($get, $record)))
                    ->required()
                    ->live(),
                Select::make('location')
                    ->label('Location')
                    ->options(fn (): array => collect(BookProjectCatalog::studioLocationOptions())->mapWithKeys(fn (string $label): array => [$label => $label])->all())
                    ->searchable()
                    ->native(false)
                    ->visible(self::visibleFor('studio')),
                Hidden::make('completed_on'),
                Hidden::make('cover_url'),
                self::publicMediaUpload('cover')
                    ->label('Photo cover')
                    ->image()
                    ->acceptedFileTypes(['image/jpeg', 'image/png', 'image/webp', 'image/gif', 'image/heic'])
                    ->live()
                    ->directory('portfolios')
                    ->imageEditor()
                    ->imagePreviewHeight('160')
                    ->helperText('Image only (JPG, PNG, or WebP). This is the thumbnail shown on the project list and the vendor profile.'),
                self::publicMediaUpload('images')
                    ->label('Project photos')
                    ->image()
                    ->live()
                    ->directory('portfolios')
                    ->multiple()
                    ->reorderable()
                    ->panelLayout('grid')
                    ->imagePreviewHeight('140')
                    ->maxSize($maxKb)
                    ->helperText(fn ($record = null): string => 'Add multiple photos inside this project. Quota up to '.$quotaMb($record).' MB.'),
                Hidden::make('saved_video_options'),
                Hidden::make('saved_video_urls'),
                Placeholder::make('saved_video_players')
                    ->label('Project videos')
                    ->content(function (Get $get): HtmlString {
                        $paths = $get('saved_videos');
                        $urls = $get('saved_video_urls');
                        $names = $get('saved_video_options');
                        $paths = is_array($paths) ? array_values(array_filter($paths, fn ($path): bool => is_string($path) && $path !== '')) : [];
                        $urls = is_array($urls) ? $urls : [];
                        $names = is_array($names) ? $names : [];
                        if ($paths === []) {
                            return new HtmlString('<p class="text-sm text-gray-500 dark:text-gray-400">No project videos yet.</p>');
                        }

                        $cards = '';
                        foreach ($paths as $path) {
                            $url = is_string($urls[$path] ?? null) && $urls[$path] !== ''
                                ? (string) $urls[$path]
                                : (string) (VendorAppProfile::publicUrl($path) ?? '');
                            $name = e((string) ($names[$path] ?? basename($path)));
                            if ($url === '') {
                                $cards .= '<div style="background:#111;border-radius:12px;padding:16px;color:#bbb">'.$name.'</div>';
                                continue;
                            }
                            $src = e($url).'#t=0.1';
                            $cards .= '<figure style="margin:0">'.
                                '<video src="'.$src.'" controls preload="metadata" playsinline '.
                                'style="display:block;width:100%;max-height:240px;background:#000;border-radius:12px"></video>'.
                                '<figcaption class="text-sm text-gray-500 dark:text-gray-400" style="margin-top:6px">'.$name.'</figcaption>'.
                                '</figure>';
                        }

                        return new HtmlString(
                            '<div style="display:grid;grid-template-columns:repeat(auto-fill,minmax(240px,1fr));gap:12px">'.$cards.'</div>'
                        );
                    })
                    ->columnSpanFull(),
                CheckboxList::make('saved_videos')
                    ->label('Keep these videos')
                    ->options(function (Get $get): array {
                        $options = $get('saved_video_options');

                        return is_array($options) ? $options : [];
                    })
                    ->columns(1)
                    ->helperText('Uncheck a video to remove it when you save.'),
                self::publicMediaUpload('videos')
                    ->label('Add project videos')
                    ->directory('portfolios')
                    ->multiple()
                    ->reorderable()
                    ->previewable(false)
                    ->acceptedFileTypes(['video/mp4', 'video/quicktime', 'video/webm'])
                    ->maxSize($maxKb)
                    ->helperText('Upload additional clips. Existing videos play in the gallery above.'),
                self::publicMediaUpload('audios')
                    ->label('Project voice samples')
                    ->directory('portfolios')
                    ->multiple()
                    ->reorderable()
                    ->acceptedFileTypes(['audio/aac', 'audio/flac', 'audio/mp4', 'audio/mpeg', 'audio/ogg', 'audio/wav', 'audio/webm'])
                    ->maxSize($maxKb),
                TextInput::make('external_url')->label('Sample / social URL')->url(),
                Textarea::make('description')->label('What was delivered')->rows(3)->columnSpanFull(),
                Toggle::make('is_featured')->label('Feature this project'),
            ])
            ->columns(2)
            ->columnSpanFull()
            ->helperText('Each project can have a cover plus photos, videos, and voice samples. The cover is the first image clients see in the portfolio grid.');
    }

    /**
     * @return list<\Filament\Schemas\Components\Component>
     */
    public static function personalFields(): array
    {
        return [
            self::publicMediaUpload('profile_photo')->label('Personal photo')->image()
                ->directory('vendors/photos')
                ->imagePreviewHeight('160')
                ->helperText('Click the open icon on the image to preview full size.'),
            self::publicMediaUpload('national_id_image')->label('National ID card')->image()
                ->directory('vendors/ids')
                ->imagePreviewHeight('160')
                ->helperText('Front of the Egyptian national ID for verification. Click the open icon to preview full size.'),
            self::publicMediaUpload('cover_image')->label('Cover image')->image()
                ->directory('vendors/covers')->columnSpanFull()
                ->imagePreviewHeight('200')
                ->helperText('Marketplace cover from vendor registration — shown on Home cards and the public profile. Click the open icon to preview full size.'),
            DatePicker::make('date_of_birth')->label('Date of birth')->native(false)->maxDate(now()->subYears(16))->live(),
            Placeholder::make('age_years')->label('Age')
                ->content(function (Get $get, ?Vendor $record = null): string {
                    $dob = $get('date_of_birth') ?: $record?->date_of_birth;
                    if (! $dob) {
                        return 'Set date of birth';
                    }

                    return Carbon::parse($dob)->age.' years';
                }),
            TextInput::make('profession')->label('Profession / job title')
                ->helperText('Collected at vendor registration — shown on the public profile.'),
            TextInput::make('years_experience')->label('Years of experience')->numeric()->integer()->minValue(0)->maxValue(80)
                ->helperText('Shown on the public vendor profile in the app and website.'),
            Textarea::make('bio')->label('About')->rows(3)->columnSpanFull(),
        ];
    }

    /**
     * @return list<\Filament\Schemas\Components\Component>
     */
    public static function contactFields(): array
    {
        $socialReach = fn (Get $get, ?Vendor $record = null): bool => self::isFollowersOnlyType(self::slug($get, $record));

        return [
            TextInput::make('contact_phone')->label('Phone')->tel()
                ->rule(Egypt::mobileRule())
                ->validationMessages(['regex' => Egypt::mobileMessage()])
                ->helperText(Egypt::mobileMessage()),
            Placeholder::make('account_email')
                ->label('Email')
                ->content(fn (?Vendor $record = null): string => $record?->user?->email
                    ?: $record?->contact_email
                    ?: 'Uses the account email from signup.'),
            TextInput::make('whatsapp')->label('WhatsApp')->tel()
                ->rule(Egypt::mobileRule())
                ->validationMessages(['regex' => Egypt::mobileMessage()]),
            TextInput::make('instagram')
                ->label('Instagram link')
                ->placeholder('https://instagram.com/studio')
                ->url()
                ->columnSpanFull()
                ->helperText('Admin review only. Other registration fields appear on the public app vendor profile; this Instagram link does not.'),
            Section::make('Instagram followers')
                ->description('Follower count — Bloggers & Instructors only.')
                ->visible($socialReach)
                ->schema([
                    TextInput::make('instagram_followers')->label('Followers')->numeric()->minValue(0)->integer()
                        ->required(),
                ])
                ->columnSpanFull(),
            Section::make('TikTok')
                ->description('Link and followers — shown for Bloggers & Instructors.')
                ->visible($socialReach)
                ->schema([
                    TextInput::make('tiktok_url')->label('Link')->placeholder('https://tiktok.com/@studio')
                        ->required()
                        ->url(),
                    TextInput::make('tiktok_followers')->label('Followers')->numeric()->minValue(0)->integer()
                        ->required(),
                ])
                ->columns(2)
                ->columnSpanFull(),
            Section::make('Facebook')
                ->description('Link and followers — shown for Bloggers & Instructors.')
                ->visible($socialReach)
                ->schema([
                    TextInput::make('facebook_url')->label('Link')->placeholder('https://facebook.com/studio')
                        ->required()
                        ->url(),
                    TextInput::make('facebook_followers')->label('Followers')->numeric()->minValue(0)->integer()
                        ->required(),
                ])
                ->columns(2)
                ->columnSpanFull(),
        ];
    }

    /**
     * @return list<\Filament\Schemas\Components\Component>
     */
    public static function bankFields(): array
    {
        return [
            ToggleButtons::make('payout_method')
                ->label('Payout method')
                ->options([
                    'bank' => 'Bank account',
                    'wallet' => 'Mobile wallet',
                    'paypal' => 'PayPal',
                ])
                ->icons([
                    'bank' => 'heroicon-o-building-library',
                    'wallet' => 'heroicon-o-device-phone-mobile',
                    'paypal' => 'heroicon-o-globe-alt',
                ])
                ->colors([
                    'bank' => 'primary',
                    'wallet' => 'warning',
                    'paypal' => 'info',
                ])
                ->inline()
                ->grouped()
                ->live()
                ->columnSpanFull(),
            Section::make('Bank account')
                ->description('Full bank details used to send payouts to this vendor.')
                ->visible(fn (Get $get): bool => $get('payout_method') === 'bank')
                ->schema([
                    Select::make('bank_name')
                        ->label('Bank')
                        ->options(Egypt::banks())
                        ->searchable()
                        ->required(fn (Get $get): bool => $get('payout_method') === 'bank'),
                    Select::make('bank_account_type')
                        ->label('Account type')
                        ->options([
                            'current' => 'Current',
                            'savings' => 'Savings',
                        ])
                        ->native(false),
                    TextInput::make('bank_account_holder')
                        ->label('Account holder name')
                        ->required(fn (Get $get): bool => $get('payout_method') === 'bank'),
                    TextInput::make('bank_account_number')
                        ->label('Account number')
                        ->required(fn (Get $get): bool => $get('payout_method') === 'bank'),
                    TextInput::make('bank_iban')
                        ->label('IBAN')
                        ->placeholder('EG00 ACCT-000003 0000 000'),
                    TextInput::make('bank_swift')
                        ->label('SWIFT / BIC')
                        ->placeholder('BMISEGCXXXX'),
                    TextInput::make('bank_branch')
                        ->label('Branch name'),
                    TextInput::make('bank_branch_code')
                        ->label('Branch code'),
                ])
                ->columns(2)
                ->columnSpanFull(),
            Section::make('Mobile wallet')
                ->description('Add the phone number linked to the wallet, then choose an Egyptian telecom company or a bank.')
                ->visible(fn (Get $get): bool => $get('payout_method') === 'wallet')
                ->schema([
                    TextInput::make('wallet_phone')
                        ->label('Wallet phone number')
                        ->tel()
                        ->placeholder('010xxxxxxxx')
                        ->helperText('Egyptian mobile number linked to this wallet.')
                        ->rule(Egypt::mobileRule())
                        ->validationMessages([
                            'regex' => Egypt::mobileMessage(),
                        ])
                        ->required(fn (Get $get): bool => $get('payout_method') === 'wallet')
                        ->columnSpanFull(),
                    Radio::make('wallet_network_type')
                        ->label('Wallet issued by')
                        ->options([
                            'telecom' => 'Egyptian telecom company',
                            'bank' => 'Bank',
                        ])
                        ->inline()
                        ->live()
                        ->required(fn (Get $get): bool => $get('payout_method') === 'wallet')
                        ->columnSpanFull(),
                    Select::make('wallet_telecom')
                        ->label('Telecom company')
                        ->options(Egypt::telecomWallets())
                        ->native(false)
                        ->required(fn (Get $get): bool => $get('payout_method') === 'wallet' && $get('wallet_network_type') === 'telecom')
                        ->visible(fn (Get $get): bool => $get('wallet_network_type') === 'telecom'),
                    Select::make('wallet_bank_name')
                        ->label('Bank')
                        ->options(Egypt::banks())
                        ->searchable()
                        ->required(fn (Get $get): bool => $get('payout_method') === 'wallet' && $get('wallet_network_type') === 'bank')
                        ->visible(fn (Get $get): bool => $get('wallet_network_type') === 'bank'),
                ])
                ->columns(2)
                ->columnSpanFull(),
            Section::make('PayPal')
                ->description('Send payouts to the vendor PayPal account.')
                ->visible(fn (Get $get): bool => $get('payout_method') === 'paypal')
                ->schema([
                    TextInput::make('paypal_email')
                        ->label('PayPal email')
                        ->email()
                        ->required(fn (Get $get): bool => $get('payout_method') === 'paypal'),
                    TextInput::make('paypal_name')
                        ->label('PayPal account name'),
                ])
                ->columns(2)
                ->columnSpanFull(),
            Textarea::make('transfer_notes')
                ->label('Other transfer details')
                ->rows(3)
                ->visible(fn (Get $get): bool => filled($get('payout_method')))
                ->columnSpanFull(),
        ];
    }

    /**
     * @return list<\Filament\Schemas\Components\Component>
     */
    public static function workAreaFields(): array
    {
        return [
            Select::make('city_id')->label('Home governorate')
                ->options(fn (): array => City::query()->orderBy('name_en')->pluck('name_en', 'id')->all())
                ->searchable()
                ->preload(),
            Toggle::make('accepts_out_of_governorate')->label('Works outside home governorate')->live(),
            TextInput::make('default_travel_fee')->label('Default transportation fee')->numeric()->prefix(Finance::currency())
                ->visible(fn (Get $get): bool => (bool) $get('accepts_out_of_governorate')),
        ];
    }
}
