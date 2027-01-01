<?php

namespace App\Filament\Resources\VendorResource\Pages;

use App\Filament\Resources\VendorResource;
use App\Models\User;
use App\Support\VendorAppProfile;
use App\Support\VendorProfile;
use App\Support\VendorWeeklyHours;
use Filament\Notifications\Notification;
use Filament\Resources\Pages\CreateRecord;
use Illuminate\Validation\ValidationException;
use Illuminate\Support\Facades\Hash;

class CreateVendor extends CreateRecord
{
    protected static string $resource = VendorResource::class;

    /**
     * @var array<string, mixed>
     */
    protected array $profileFilters = [];

    /**
     * @var list<array<string, mixed>>
     */
    protected array $projectGroups = [];

    /**
     * @var list<array{weekday?:int,label?:string,open?:bool|string|int,start?:string,end?:string}>
     */
    protected array $weekDays = [];

    /**
     * @var User|null
     */
    protected ?User $createdUser = null;

    /**
     * @param  array<string, mixed>  $data
     * @return array<string, mixed>
     */
    protected function mutateFormDataBeforeCreate(array $data): array
    {
        // Create user account from user_* fields
        if (isset($data['user_name'], $data['user_email'], $data['user_password'], $data['user_phone'])) {
            $this->createdUser = User::create([
                'name' => $data['user_name'],
                'email' => $data['user_email'],
                'password' => Hash::make($data['user_password']),
                'phone' => $data['user_phone'],
                'role' => 'vendor',
                'email_verified_at' => now(),
            ]);
            $data['user_id'] = $this->createdUser->id;
        }

        $this->profileFilters = $data['profile_filters'] ?? [];
        $this->projectGroups = is_array($data['project_groups'] ?? null) ? $data['project_groups'] : [];
        $this->weekDays = is_array($data['weekDays'] ?? null) ? $data['weekDays'] : [];
        unset($data['profile_filters'], $data['project_groups'], $data['weekDays'],
            $data['user_name'], $data['user_email'], $data['user_password'], $data['user_phone']);

        $type = isset($data['vendor_type_id']) ? \App\Models\VendorType::query()->find($data['vendor_type_id']) : null;
        $selectedModelId = (int) data_get($data, 'extras.pricing_model_id', 0);
        \App\Support\Pricing::pruneOtherModelPrices($data, $type, $selectedModelId ?: null);

        return VendorAppProfile::scrubIdentityMedia($data);
    }

    protected function afterCreate(): void
    {
        $raw = $this->form->getRawState();
        VendorProfile::syncProfileFilters(
            $this->record,
            is_array($raw['profile_filters'] ?? null) ? $raw['profile_filters'] : $this->profileFilters,
            $this->record->filterTags()->pluck('filter_tags.id')->all(),
        );
        VendorAppProfile::syncAdminProjectGroups(
            $this->record,
            is_array($raw['project_groups'] ?? null) ? $raw['project_groups'] : $this->projectGroups,
        );

        $days = is_array($raw['weekDays'] ?? null) ? $raw['weekDays'] : $this->weekDays;
        try {
            VendorWeeklyHours::publish($this->record->fresh(['availabilities']), $days);
        } catch (ValidationException $e) {
            Notification::make()
                ->title(collect($e->errors())->flatten()->first() ?: 'Check the weekly hours.')
                ->danger()
                ->send();
        }
    }
}
