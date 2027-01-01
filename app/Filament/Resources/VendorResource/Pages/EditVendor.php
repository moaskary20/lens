<?php

namespace App\Filament\Resources\VendorResource\Pages;

use App\Filament\Resources\VendorResource;
use App\Models\Vendor;
use App\Support\EmailIdentity;
use App\Support\Roles;
use App\Support\VendorAppProfile;
use App\Support\VendorProfile;
use App\Support\VendorWeeklyHours;
use Filament\Actions\Action;
use Filament\Actions\DeleteAction;
use Filament\Notifications\Notification;
use Filament\Resources\Pages\EditRecord;
use Filament\Support\Icons\Heroicon;
use Illuminate\Validation\ValidationException;

class EditVendor extends EditRecord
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
     * @var array<string, mixed>
     */
    protected array $accountFields = [];

    protected function getHeaderActions(): array
    {
        return [
            Action::make('approveEdits')
                ->label('Approve edits')
                ->icon(Heroicon::OutlinedCheckCircle)
                ->color('success')
                ->visible(fn (): bool => $this->record instanceof Vendor
                    && $this->record->verification_status === 'vendor_edit'
                    && Roles::staffCan(auth()->user(), 'verify_vendors'))
                ->requiresConfirmation()
                ->modalHeading('Approve pending profile edits')
                ->modalDescription(fn (): string => collect(VendorAppProfile::pendingDiff($this->record))
                    ->map(fn (array $row): string => $row['label'].': '.$row['old'].' → '.$row['new'])
                    ->implode("\n") ?: 'Publish the submitted edits to the live marketplace profile.')
                ->action(function (): void {
                    VendorAppProfile::publishPending($this->record);
                    $this->refreshFormData(['verification_status', 'pending_profile', 'pending_submitted_at']);
                    Notification::make()->title('Edits approved and published')->success()->send();
                }),
            Action::make('discardEdits')
                ->label('Discard edits')
                ->icon(Heroicon::OutlinedXCircle)
                ->color('danger')
                ->visible(fn (): bool => $this->record instanceof Vendor
                    && $this->record->verification_status === 'vendor_edit'
                    && Roles::staffCan(auth()->user(), 'verify_vendors'))
                ->requiresConfirmation()
                ->modalHeading('Discard pending edits')
                ->modalDescription('The live marketplace profile stays as it is. Pending changes are cleared and status returns to Verified.')
                ->action(function (): void {
                    VendorAppProfile::discardPending($this->record);
                    $this->refreshFormData(['verification_status', 'pending_profile', 'pending_submitted_at']);
                    Notification::make()->title('Pending edits discarded')->success()->send();
                }),
            DeleteAction::make(),
        ];
    }

    /**
     * @param  array<string, mixed>  $data
     * @return array<string, mixed>
     */
    protected function mutateFormDataBeforeFill(array $data): array
    {
        $this->record->loadMissing('user');
        $user = $this->record->user;
        $data['user_name'] = $user?->name ?: ($this->record->display_name ?: '');
        $data['user_email'] = $user?->email ?: ($this->record->contact_email ?: '');
        $data['user_phone'] = $user?->phone ?: ($this->record->contact_phone ?: '');
        $data = array_merge($data, VendorAppProfile::identityMediaForAdminForm($this->record));
        $data['profile_filters'] = VendorProfile::hydrateProfileFilters($this->record);
        $data['project_groups'] = VendorAppProfile::presentProjectsForAdmin($this->record);
        $data['weekDays'] = VendorWeeklyHours::hydrate($this->record->loadMissing('availabilities'));

        return $data;
    }

    /**
     * @param  array<string, mixed>  $data
     * @return array<string, mixed>
     */
    protected function mutateFormDataBeforeSave(array $data): array
    {
        $this->profileFilters = $data['profile_filters'] ?? [];
        $this->projectGroups = is_array($data['project_groups'] ?? null) ? $data['project_groups'] : [];
        $this->weekDays = is_array($data['weekDays'] ?? null) ? $data['weekDays'] : [];
        $this->accountFields = [
            'user_name' => $data['user_name'] ?? null,
            'user_email' => $data['user_email'] ?? null,
            'user_phone' => $data['user_phone'] ?? null,
            'user_password' => $data['user_password'] ?? null,
        ];
        unset(
            $data['profile_filters'],
            $data['project_groups'],
            $data['weekDays'],
            $data['user_name'],
            $data['user_email'],
            $data['user_password'],
            $data['user_phone'],
        );

        $typeId = $data['vendor_type_id'] ?? $this->record->vendor_type_id;
        $type = $typeId ? \App\Models\VendorType::query()->find($typeId) : $this->record->vendorType;
        $selectedModelId = (int) data_get($data, 'extras.pricing_model_id', 0);
        \App\Support\Pricing::pruneOtherModelPrices($data, $type, $selectedModelId ?: null);

        return VendorAppProfile::scrubIdentityMedia($data, $this->record);
    }

    protected function afterSave(): void
    {
        $this->syncLinkedUserAccount();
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

    protected function syncLinkedUserAccount(): void
    {
        $user = $this->record->user;
        if (! $user) {
            return;
        }

        $name = trim((string) ($this->accountFields['user_name'] ?? ''));
        $email = EmailIdentity::normalize((string) ($this->accountFields['user_email'] ?? ''));
        $phone = trim((string) ($this->accountFields['user_phone'] ?? ''));
        $password = (string) ($this->accountFields['user_password'] ?? '');

        if ($email !== '') {
            EmailIdentity::assertAvailable($email, 'vendor', $user->id);
        }

        $updates = [];
        if ($name !== '') {
            $updates['name'] = $name;
        }
        if ($email !== '') {
            $updates['email'] = $email;
        }
        if ($phone !== '') {
            $updates['phone'] = $phone;
        }
        if ($password !== '') {
            $updates['password'] = $password;
        }
        if ($updates !== []) {
            $user->forceFill($updates)->save();
        }

        $vendorUpdates = [];
        if ($email !== '' && blank($this->record->contact_email)) {
            $vendorUpdates['contact_email'] = $email;
        }
        if ($phone !== '' && blank($this->record->contact_phone)) {
            $vendorUpdates['contact_phone'] = $phone;
        }
        if ($vendorUpdates !== []) {
            $this->record->forceFill($vendorUpdates)->saveQuietly();
        }
    }
}
