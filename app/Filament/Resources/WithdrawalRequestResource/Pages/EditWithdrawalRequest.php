<?php

namespace App\Filament\Resources\WithdrawalRequestResource\Pages;

use App\Filament\Resources\WithdrawalRequestResource;
use App\Models\WithdrawalRequest;
use App\Services\WalletService;
use Filament\Actions\Action;
use Filament\Forms\Components\Textarea;
use Filament\Notifications\Notification;
use Filament\Resources\Pages\EditRecord;
use Filament\Support\Icons\Heroicon;
use LogicException;

class EditWithdrawalRequest extends EditRecord
{
    protected static string $resource = WithdrawalRequestResource::class;

    protected function getHeaderActions(): array
    {
        return [
            Action::make('approve')
                ->label('Approve & mark paid')
                ->icon(Heroicon::OutlinedCheck)
                ->color('success')
                ->visible(fn (): bool => $this->record instanceof WithdrawalRequest && $this->record->isPending())
                ->requiresConfirmation()
                ->action(function (): void {
                    try {
                        app(WalletService::class)->approveWithdrawal($this->record, auth()->user());
                        Notification::make()->title('Withdrawal marked as paid')->success()->send();
                        $this->refreshFormData(['status', 'admin_notes', 'reviewed_at', 'paid_at']);
                    } catch (LogicException $exception) {
                        Notification::make()->title($exception->getMessage())->danger()->send();
                    }
                }),
            Action::make('reject')
                ->label('Reject')
                ->icon(Heroicon::OutlinedXMark)
                ->color('danger')
                ->visible(fn (): bool => $this->record instanceof WithdrawalRequest && $this->record->isPending())
                ->form([
                    Textarea::make('admin_notes')->label('Rejection reason')->required()->rows(3),
                ])
                ->action(function (array $data): void {
                    try {
                        app(WalletService::class)->rejectWithdrawal(
                            $this->record,
                            (string) $data['admin_notes'],
                            auth()->user(),
                        );
                        Notification::make()->title('Withdrawal rejected — funds restored')->success()->send();
                        $this->refreshFormData(['status', 'admin_notes', 'reviewed_at']);
                    } catch (LogicException $exception) {
                        Notification::make()->title($exception->getMessage())->danger()->send();
                    }
                }),
        ];
    }
}
