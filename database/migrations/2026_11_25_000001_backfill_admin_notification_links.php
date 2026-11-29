<?php

use App\Support\LensNotifier;
use Filament\Actions\Action;
use Filament\Notifications\Notification;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

/**
 * Older staff notifications were stored without an Open button.
 * Give every one a link so the whole admin bell is clickable.
 */
return new class extends Migration
{
    public function up(): void
    {
        if (! DB::getSchemaBuilder()->hasTable('notifications')) {
            return;
        }

        $staffIds = DB::table('users')->whereIn('role', ['admin', 'supervisor'])->pluck('id');

        DB::table('notifications')
            ->where('notifiable_type', \App\Models\User::class)
            ->whereIn('notifiable_id', $staffIds)
            ->orderBy('created_at')
            ->each(function ($row): void {
                $data = json_decode($row->data, true);
                if (! is_array($data) || ! empty($data['actions'])) {
                    return;
                }

                try {
                    $url = LensNotifier::adminUrl((string) ($data['event'] ?? ''), $data);
                    $actions = Notification::make()
                        ->actions([Action::make('open')->label('Open')->button()->url($url)])
                        ->getDatabaseMessage()['actions'] ?? [];
                } catch (\Throwable) {
                    return;
                }

                $data['actions'] = $actions;
                $data['admin_url'] = $url;

                DB::table('notifications')->where('id', $row->id)->update(['data' => json_encode($data)]);
            });
    }

    public function down(): void {}
};
