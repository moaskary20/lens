<?php

namespace App\Services;

use App\Models\Booking;
use App\Models\CancellationPolicy;
use App\Models\EscrowTransaction;
use App\Models\Payout;
use App\Support\Feature;
use App\Support\Finance;
use Illuminate\Support\Facades\DB;
use LogicException;

class CancellationService
{
    public function __construct(
        protected ReputationService $reputation,
    ) {}

    /**
     * @return array{policy: CancellationPolicy, hours_notice: int, client_refund: float, vendor_net: float, platform_fee: float, vendor_penalty: float}
     */
    public function quote(Booking $booking, string $actor): array
    {
        $hours = $this->hoursNotice($booking);
        $policy = CancellationPolicy::match($actor, $hours);

        if (! $policy) {
            throw new LogicException('No active cancellation tier matches this notice window.');
        }

        $session = (float) $booking->session_price;
        $clientRefund = round($session * ((float) $policy->client_refund_percent / 100), 2);
        $vendorNet = round($session * ((float) $policy->vendor_payout_percent / 100), 2);
        $vendorPenalty = round($session * ((float) $policy->vendor_penalty_percent / 100), 2);

        if ($actor === 'client') {
            // Always withhold the app commission from booking money on client cancel.
            $platformFee = $this->appCommission($booking, $session);
            $overflow = round(($clientRefund + $vendorNet + $platformFee) - $session, 2);
            if ($overflow > 0) {
                $fromClient = min($clientRefund, $overflow);
                $clientRefund = round($clientRefund - $fromClient, 2);
                $overflow = round($overflow - $fromClient, 2);
                if ($overflow > 0) {
                    $vendorNet = max(0.0, round($vendorNet - $overflow, 2));
                }
            }
        } else {
            $platformFee = round($session * ((float) $policy->platform_fee_percent / 100), 2);
        }

        return [
            'policy' => $policy,
            'hours_notice' => $hours,
            'client_refund' => $clientRefund,
            'vendor_net' => $vendorNet,
            'platform_fee' => $platformFee,
            'vendor_penalty' => $vendorPenalty,
        ];
    }

    public function cancel(Booking $booking, string $actor, ?string $reason = null): Booking
    {
        if (! Feature::enabled('cancellation_policies')) {
            throw new LogicException('Cancellation policies are disabled.');
        }

        return DB::transaction(function () use ($booking, $actor, $reason): Booking {
            $booking->loadMissing('vendor');
            $settlement = $this->quote($booking, $actor);

            $escrowStatus = match (true) {
                $settlement['vendor_net'] > 0 && $settlement['client_refund'] > 0 => 'split',
                $settlement['vendor_net'] > 0 => 'released',
                default => 'refunded',
            };

            $booking->update([
                'status' => 'cancelled',
                'cancelled_at' => now(),
                'cancelled_by' => $actor,
                'cancellation_reason' => $reason,
                'escrow_status' => $escrowStatus,
            ]);

            $this->ledger($booking, 'refund', $settlement['client_refund'], $settlement['policy']->name.' — client refund');
            $this->ledger($booking, 'fee', $settlement['platform_fee'], $settlement['policy']->name.' — platform commission');

            $travel = (float) $booking->travel_fee;
            if ($travel > 0 && ! $booking->checked_in_at) {
                $this->ledger($booking, 'refund', $travel, $settlement['policy']->name.' — travel fee returned');
            }

            if ($settlement['vendor_net'] > 0) {
                $this->ledger($booking, 'release', $settlement['vendor_net'], $settlement['policy']->name.' — vendor compensation');
                if (Feature::enabled('payouts')) {
                    Payout::query()->create([
                        'vendor_id' => $booking->vendor_id,
                        'booking_id' => $booking->id,
                        'amount' => $settlement['vendor_net'],
                        'status' => 'pending',
                        'notes' => $settlement['policy']->name,
                    ]);
                }
                $booking->update(['payout_status' => 'pending']);
            }

            if ($settlement['vendor_penalty'] > 0) {
                $this->ledger($booking, 'penalty', $settlement['vendor_penalty'], $settlement['policy']->name.' — vendor penalty');
                if ($booking->vendor) {
                    $this->reputation->addPenalty($booking->vendor, $settlement['vendor_penalty']);
                }
            }

            if ($actor === 'vendor' && $booking->vendor) {
                $this->reputation->bump($booking->vendor->fresh(), 'failed_sessions');
            }

            app(WalletService::class)->onCancellation($booking->fresh(['client', 'vendor.user']), $settlement);

            return $booking->fresh();
        });
    }

    public function hoursNotice(Booking $booking): int
    {
        if (! $booking->scheduled_at) {
            return 0;
        }

        return max(0, (int) now()->diffInHours($booking->scheduled_at, false));
    }

    /**
     * Platform cut locked on the booking, else Finance vendor commission %.
     */
    protected function appCommission(Booking $booking, float $session): float
    {
        $stored = (float) ($booking->vendor_commission ?? 0);
        if ($stored > 0) {
            return min(round($stored, 2), $session);
        }

        $percent = (float) (Finance::settings()['vendor_commission_percent'] ?? 20);

        return round($session * max(0.0, $percent) / 100, 2);
    }

    protected function ledger(Booking $booking, string $type, float $amount, string $notes): void
    {
        if ($amount <= 0 || ! Feature::enabled('escrow')) {
            return;
        }

        EscrowTransaction::query()->create([
            'booking_id' => $booking->id,
            'type' => $type,
            'amount' => $amount,
            'status' => 'completed',
            'notes' => $notes,
            'processed_by' => auth()->id(),
        ]);
    }
}
