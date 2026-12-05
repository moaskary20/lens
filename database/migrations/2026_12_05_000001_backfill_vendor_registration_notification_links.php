<?php

use App\Models\User;
use App\Models\Vendor;
use App\Notifications\LensAlert;
use App\Support\LensNotifier;
use Filament\Actions\Action;
use Filament\Notifications\Notification;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    public function up(): void
    {
        if (! DB::getSchemaBuilder()->hasTable('notifications')) {
            return;
        }

        $staffIds = DB::table('users')->whereIn('role', ['admin', 'supervisor'])->pluck('id');

        foreach (
            DB::table('notifications')
                ->where('type', LensAlert::class)
                ->where('notifiable_type', User::class)
                ->whereIn('notifiable_id', $staffIds)
                ->where('data->event', LensNotifier::ACCOUNT_REGISTERED)
                ->orderBy('created_at')
                ->cursor() as $row
        ) {
            $data = json_decode($row->data, true);
            if (! is_array($data) || filled($data['vendor_id'] ?? null)) {
                continue;
            }

            $body = $data['body'] ?? '';
            if (! is_string($body) || preg_match('/^(.+) registered as vendor\.$/u', $body, $matches) !== 1) {
                continue;
            }

            $name = trim($matches[1]);
            $registeredAt = Carbon::parse($row->created_at);
            $window = [
                $registeredAt->copy()->subMinutes(2),
                $registeredAt->copy()->addMinutes(10),
            ];
            $vendors = Vendor::query()
                ->whereBetween('created_at', $window)
                ->whereHas('user', fn ($query) => $query
                    ->where('role', 'vendor')
                    ->where('name', $name)
                    ->whereBetween('created_at', $window))
                ->get();

            if ($vendors->count() !== 1) {
                continue;
            }

            $vendor = $vendors->first();
            $url = \App\Filament\Resources\VendorResource::getUrl('edit', ['record' => $vendor]);
            $data['vendor_id'] = $vendor->id;
            $data['admin_url'] = $url;
            $data['title'] = sprintf('<a href="%s">%s</a>', e($url), e('New account'));
            $data['actions'] = Notification::make()
                ->actions([Action::make('open')->label('Open')->button()->url($url)])
                ->getDatabaseMessage()['actions'] ?? [];

            DB::table('notifications')->where('id', $row->id)->update([
                'data' => json_encode($data, JSON_THROW_ON_ERROR | JSON_UNESCAPED_SLASHES | JSON_UNESCAPED_UNICODE),
            ]);
        }
    }

    public function down(): void {}
};
