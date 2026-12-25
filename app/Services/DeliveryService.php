<?php

namespace App\Services;

use App\Models\Booking;
use App\Models\Conversation;
use App\Models\Deliverable;
use App\Models\Dispute;
use App\Models\Message;
use App\Models\User;
use App\Support\DeliveryProtection;
use App\Support\Feature;
use App\Support\LensNotifier;
use App\Support\StorageQuota;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use LogicException;
use Symfony\Component\HttpFoundation\BinaryFileResponse;
use Symfony\Component\HttpFoundation\StreamedResponse;
use ZipArchive;

class DeliveryService
{
    public function __construct(
        protected EscrowService $escrow,
        protected ReputationService $reputation,
    ) {}

    public function canUpload(Booking $booking): bool
    {
        if (! $booking->requiresDeliverables()) {
            return false;
        }

        return in_array($booking->status, ['accepted', 'checked_in', 'in_progress', 'delivered', 'in_revision'], true);
    }

    public function upload(Booking $booking, string $path, ?string $originalName = null, ?string $folder = null): Deliverable
    {
        if (! $this->canUpload($booking)) {
            throw new LogicException('Files can be uploaded only while the session is in delivery or revision.');
        }

        $settings = DeliveryProtection::settings();
        $version = ((int) $booking->deliverables()->max('version')) + 1;

        $booking->loadMissing('deliverables');
        StorageQuota::assertBookingFits($booking, StorageQuota::fileBytes($path));

        $deliverable = Deliverable::query()->create([
            'booking_id' => $booking->id,
            'path' => $path,
            'original_name' => $originalName,
            'folder' => self::normalizeFolder($folder),
            'is_watermarked' => Feature::enabled('protected_delivery') && $settings['watermark_enabled'],
            'is_unlocked' => false,
            'version' => $version,
        ]);

        if (in_array($booking->status, ['accepted', 'checked_in', 'in_progress', 'in_revision'], true)) {
            $booking->update(['status' => 'delivered']);
        }

        return $deliverable->fresh();
    }

    public function requestRevision(Booking $booking, ?string $note = null, ?int $senderId = null, array $attachmentPaths = []): Booking
    {
        if (! Feature::enabled('revisions')) {
            throw new LogicException('Revision cycles are disabled.');
        }

        if (! in_array($booking->status, ['delivered', 'in_revision'], true)) {
            throw new LogicException('You can request edits after the creator delivers files.');
        }

        $updated = $this->escrow->requestRevision($booking);
        if (filled($note)) {
            $updated->update(['notes' => $note]);
        }

        $this->postRevisionThread($updated, $note, $senderId, $attachmentPaths);

        LensNotifier::staff(
            LensNotifier::BOOKING_STATUS,
            'Revision requested',
            $updated->reference.(filled($note) ? ' · '.Str::limit(trim($note), 120) : ''),
            $updated->client_id,
            \App\Filament\Resources\BookingResource::getUrl('edit', ['record' => $updated]),
        );

        return $updated->fresh();
    }

    /**
     * @param  array<int, string>  $attachmentPaths
     */
    protected function postRevisionThread(Booking $booking, ?string $note, ?int $senderId, array $attachmentPaths): void
    {
        if (! DeliveryProtection::settings()['revision_opens_chat'] || ! Feature::enabled('chat')) {
            return;
        }
        if (! filled($note) && $attachmentPaths === []) {
            return;
        }

        $conversation = Conversation::query()->firstOrCreate(
            [
                'booking_id' => $booking->id,
                'client_id' => $booking->client_id,
                'vendor_id' => $booking->vendor_id,
            ],
            ['last_message_at' => now()],
        );

        $urls = array_values(array_filter(array_map(
            fn (string $path): ?string => $path === '' ? null : asset('storage/'.$path),
            $attachmentPaths,
        )));

        Message::query()->create([
            'conversation_id' => $conversation->id,
            'sender_id' => $senderId ?? $booking->client_id,
            'body' => filled($note) ? $note : 'Reference images attached.',
            'type' => filled($note) ? 'text' : 'images',
            'attachments' => $urls === [] ? null : [
                'paths' => array_values($attachmentPaths),
                'urls' => $urls,
            ],
        ]);

        $conversation->update(['last_message_at' => now()]);
    }

    public function approve(Booking $booking): Booking
    {
        $updated = $this->escrow->approve($booking);
        $this->reputation->bump($updated->vendor, 'completed_sessions');

        return $updated;
    }

    /**
     * Opens a dispute/complaint and freezes the booking for admin review.
     * Funds stay in escrow until the admin refunds, pays the vendor, splits, or closes.
     */
    public function rejectAndDispute(Booking $booking, int $openedBy, string $reason): Dispute
    {
        return app(DisputeService::class)->open($booking, $openedBy, $reason, DisputeService::KIND_DISPUTE);
    }

    public function settle(Dispute $dispute): Dispute
    {
        return app(DisputeService::class)->split($dispute);
    }

    public function previewState(Booking $booking): array
    {
        $settings = DeliveryProtection::settings();
        $approved = in_array($booking->status, ['approved', 'completed'], true);

        return [
            'watermark_text' => $settings['watermark_text'],
            'watermarked' => $settings['watermark_enabled'] && ! $approved,
            'anti_screenshot' => $settings['anti_screenshot'] && ! $approved,
            'block_recording' => $settings['block_recording'] && ! $approved,
            'downloads_unlocked' => $approved || ! DeliveryProtection::downloadsLocked(),
        ];
    }

    public static function normalizeFolder(?string $folder): ?string
    {
        $name = trim((string) preg_replace('/\s+/u', ' ', (string) $folder));
        if ($name === '') {
            return null;
        }

        return Str::limit($name, 80, '');
    }

    public function canDownload(Booking $booking, ?User $user = null): bool
    {
        if ((bool) $this->previewState($booking)['downloads_unlocked']) {
            return true;
        }

        return $user?->isVendor() === true && $user->vendorId() === (int) $booking->vendor_id;
    }

    public function downloadOriginal(Booking $booking, Deliverable $file, ?User $user = null): StreamedResponse|BinaryFileResponse
    {
        abort_unless($this->canDownload($booking, $user), 403, 'Downloads are available after you approve delivery.');
        abort_unless((int) $file->booking_id === (int) $booking->id, 404);

        $disk = Storage::disk('public');
        abort_unless(filled($file->path) && $disk->exists($file->path), 404, 'This file is no longer available.');

        $name = $file->original_name ?: basename((string) $file->path);

        return $disk->download($file->path, $name);
    }

    public function downloadZip(Booking $booking, ?User $user = null): BinaryFileResponse
    {
        abort_unless($this->canDownload($booking, $user), 403, 'Downloads are available after you approve delivery.');
        $booking->loadMissing('deliverables');
        abort_if($booking->deliverables->isEmpty(), 404, 'No delivery files yet.');

        $zip = new ZipArchive;
        $zipPath = tempnam(sys_get_temp_dir(), 'lens-dl-').'.zip';
        abort_unless($zip->open($zipPath, ZipArchive::CREATE | ZipArchive::OVERWRITE) === true, 500, 'Could not prepare the download.');

        $disk = Storage::disk('public');
        $used = [];
        foreach ($booking->deliverables as $file) {
            if (! filled($file->path) || ! $disk->exists($file->path)) {
                continue;
            }
            $folder = self::normalizeFolder($file->folder);
            $base = str_replace(['\\', '/'], '-', $file->original_name ?: basename((string) $file->path));
            $relative = ($folder ? $folder.'/' : '').$base;
            $unique = $relative;
            $index = 1;
            while (isset($used[$unique])) {
                $ext = pathinfo($base, PATHINFO_EXTENSION);
                $stem = pathinfo($base, PATHINFO_FILENAME);
                $unique = ($folder ? $folder.'/' : '').$stem.'-'.$index.($ext !== '' ? '.'.$ext : '');
                $index++;
            }
            $used[$unique] = true;
            $zip->addFromString($unique, $disk->get($file->path));
        }
        $zip->close();

        abort_if($used === [] || ! is_file($zipPath), 404, 'No delivery files yet.');

        $downloadName = Str::slug(($booking->reference ?: 'project').'-files').'.zip';

        return response()->download($zipPath, $downloadName)->deleteFileAfterSend(true);
    }
}
