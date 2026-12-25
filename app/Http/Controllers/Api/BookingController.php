<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Booking;
use App\Models\City;
use App\Models\Coupon;
use App\Models\Deliverable;
use App\Models\Vendor;
use App\Models\VendorAvailability;
use App\Models\Dispute;
use App\Services\BookingWorkflow;
use App\Services\MoodboardService;
use App\Services\CancellationService;
use App\Services\DeliveryService;
use App\Services\DisputeService;
use App\Services\PromoService;
use App\Support\Feature;
use App\Support\AppClient;
use App\Support\BookProjectCatalog;
use App\Support\Pricing;
use App\Support\Roles;
use App\Support\Finance;
use App\Support\StorageQuota;
use App\Support\Travel;
use App\Support\VendorAppProfile;
use App\Support\VendorPhotos;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Symfony\Component\HttpFoundation\BinaryFileResponse;
use Symfony\Component\HttpFoundation\StreamedResponse;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Validation\Rule;
use LogicException;

class BookingController extends Controller
{
    public function quote(Request $request): JsonResponse
    {
        $data = $request->validate([
            'vendor_id' => ['required', 'integer', 'exists:vendors,id'],
            'package_type' => ['nullable', 'string', 'max:64'],
            'session_price' => ['nullable', 'numeric', 'min:1'],
            'duration_hours' => ['nullable', 'numeric', 'min:1'],
            'promo_code' => ['nullable', 'string', 'max:40'],
            'location_text' => ['nullable', 'string', 'max:255'],
        ]);

        $user = AppClient::requireUser();
        abort_unless($user->canUseClientApp(), 403, 'Only clients can quote a booking.');
        Roles::abortUnlessCan($user, 'book_sessions', 'Booking is disabled for this role.');

        $vendor = Vendor::query()->with(['city', 'vendorType.pricingModel.fields', 'travelRates'])->findOrFail($data['vendor_id']);
        if (! $vendor->isMarketplaceVisible()) {
            return response()->json([
                'message' => 'This vendor is not available for booking yet.',
                'errors' => ['vendor_id' => ['This vendor is pending verification and cannot receive bookings.']],
            ], 422);
        }
        $city = $this->cityFromLocation((string) ($data['location_text'] ?? '')) ?? $vendor->city;
        $travel = $this->travelFee($vendor, $city);
        $coupon = $this->couponFromCode($data['promo_code'] ?? null);

        if (filled($data['promo_code'] ?? null) && ! $coupon) {
            return response()->json(['message' => 'This promo code is not valid.', 'errors' => ['promo_code' => ['This promo code is not valid.']]], 422);
        }

        $sessionPrice = $this->resolveSessionPrice(
            $vendor,
            $data['package_type'] ?? null,
            isset($data['duration_hours']) ? (float) $data['duration_hours'] : null,
            isset($data['session_price']) ? (float) $data['session_price'] : null,
        );
        if ($sessionPrice === null) {
            return response()->json([
                'message' => 'This package is not available for this vendor.',
                'errors' => ['package_type' => ['This package is not available for this vendor.']],
            ], 422);
        }

        $quote = app(PromoService::class)->quotePrice(
            $sessionPrice,
            $travel,
            $coupon,
            $user,
            $vendor,
        );

        return response()->json([
            ...$quote,
            'session_price' => $sessionPrice,
            'currency' => Finance::currency(),
            'promo_code' => $coupon?->code,
            'travel_fee' => $travel,
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'vendor_id' => ['required', 'integer', 'exists:vendors,id'],
            'project_name' => ['required', 'string', 'max:255'],
            'project_type' => ['nullable', 'string', 'max:120'],
            'client_brief' => ['required', 'string'],
            'location_text' => ['required', 'string', 'max:255'],
            'location_lat' => ['nullable', 'numeric'],
            'location_lng' => ['nullable', 'numeric'],
            'package_type' => ['required', 'string', 'max:64'],
            'session_price' => ['required', 'numeric', 'min:1'],
            'scheduled_at' => ['nullable', 'date'],
            'availability_id' => ['nullable', 'integer', 'exists:vendor_availabilities,id'],
            'duration_hours' => ['nullable', 'numeric', 'min:1'],
            'payment_method' => ['required', Rule::in(['card', 'wallet', 'paypal'])],
            'payment_details' => ['nullable', 'array'],
            'promo_code' => ['nullable', 'string', 'max:40'],
            'project_details' => ['nullable', 'array'],
            'notes' => ['nullable', 'string'],
            'generate_moodboard' => ['nullable', 'boolean'],
        ]);

        $user = AppClient::requireUser();
        abort_unless($user->canUseClientApp(), 403, 'Only clients can create a booking.');
        Roles::abortUnlessCan($user, 'book_sessions', 'Booking is disabled for this role.');

        $vendor = Vendor::query()->with(['city', 'vendorType.pricingModel.fields', 'travelRates'])->findOrFail($data['vendor_id']);
        if (! $vendor->isMarketplaceVisible()) {
            return response()->json([
                'message' => 'This vendor is not available for booking yet.',
                'errors' => ['vendor_id' => ['This vendor is pending verification and cannot receive bookings.']],
            ], 422);
        }

        $vendorTypeSlug = (string) ($vendor->vendorType?->slug ?? '');
        if (BookProjectCatalog::showsProjectType($vendorTypeSlug) && blank($data['project_type'] ?? null)) {
            return response()->json([
                'message' => 'Please choose a project type.',
                'errors' => ['project_type' => ['Please choose a '.strtolower(BookProjectCatalog::typeLabel($vendorTypeSlug)).'.']],
            ], 422);
        }
        if (! BookProjectCatalog::showsProjectType($vendorTypeSlug)) {
            $data['project_type'] = $data['project_type'] ?? '';
        }

        $slot = null;
        if (! empty($data['availability_id'])) {
            $slot = VendorAvailability::query()->find($data['availability_id']);
            if (! $slot || (int) $slot->vendor_id !== (int) $vendor->id || $slot->status !== 'open') {
                return response()->json([
                    'message' => 'That calendar slot is no longer available.',
                    'errors' => ['availability_id' => ['That calendar slot is no longer available.']],
                ], 422);
            }
        }

        $city = $this->cityFromLocation($data['location_text']) ?? $vendor->city;
        $travel = $this->travelFee($vendor, $city);
        $coupon = $this->couponFromCode($data['promo_code'] ?? null);

        if (filled($data['promo_code'] ?? null) && ! $coupon) {
            return response()->json(['message' => 'This promo code is not valid.', 'errors' => ['promo_code' => ['This promo code is not valid.']]], 422);
        }

        $sessionPrice = $this->resolveSessionPrice(
            $vendor,
            $data['package_type'],
            isset($data['duration_hours']) ? (float) $data['duration_hours'] : null,
            (float) $data['session_price'],
        );
        if ($sessionPrice === null) {
            return response()->json([
                'message' => 'This package is not available for this vendor.',
                'errors' => ['package_type' => ['This package is not available for this vendor.']],
            ], 422);
        }

        $scheduledAt = $data['scheduled_at'] ?? $slot?->starts_at ?? now()->addDays(7);

        $booking = Booking::query()->create([
            'reference' => $this->nextReference(),
            'client_id' => $user->id,
            'vendor_id' => $vendor->id,
            'city_id' => $city?->id,
            'status' => 'pending',
            'availability_id' => $slot?->id,
            'scheduled_at' => $scheduledAt,
            'duration_hours' => $data['duration_hours'] ?? null,
            'package_type' => $data['package_type'],
            'location_text' => $data['location_text'],
            'location_lat' => $data['location_lat'] ?? null,
            'location_lng' => $data['location_lng'] ?? null,
            'session_price' => $sessionPrice,
            'travel_fee' => $travel,
            'payment_method' => $data['payment_method'],
            'payment_details' => $this->safePaymentDetails($data['payment_method'], $data['payment_details'] ?? []),
            'project_name' => $data['project_name'],
            'project_type' => $data['project_type'],
            'client_brief' => $data['client_brief'],
            'project_details' => $data['project_details'] ?? [],
            'notes' => $data['notes'] ?? null,
            'escrow_status' => 'held',
            'payout_status' => 'none',
        ]);

        app(PromoService::class)->applyToBooking($booking, $coupon, consume: true);

        $moodboard = null;
        $wantMoodboard = (bool) ($data['generate_moodboard'] ?? false)
            || app(MoodboardService::class)->shouldGenerateAfterPayment();
        if ($wantMoodboard) {
            try {
                $moodboard = app(MoodboardService::class)->generateForBooking(
                    $booking->fresh(['vendor.vendorType']),
                    $data['client_brief'] ?? null,
                );
            } catch (\Throwable) {
                // Booking must succeed even if moodboard generation fails.
            }
        }

        return response()->json([
            'id' => $booking->id,
            'reference' => $booking->reference,
            'status' => $booking->status,
            'availability_id' => $booking->availability_id,
            'project_name' => $booking->project_name,
            'package_type' => $booking->package_type,
            'session_price' => (float) $booking->session_price,
            'total_paid' => (float) $booking->total_paid,
            'payment_method' => $booking->payment_method,
            'location_text' => $booking->location_text,
            'moodboard' => $moodboard ? [
                'id' => $moodboard->id,
                'provider' => $moodboard->provider,
                'brief' => $moodboard->brief,
                'payload' => $moodboard->payload,
                'title' => $moodboard->payload['title'] ?? null,
                'style' => $moodboard->payload['style'] ?? null,
                'mood' => $moodboard->payload['mood'] ?? null,
                'visual_direction' => $moodboard->payload['visual_direction'] ?? null,
                'colors' => $moodboard->payload['colors'] ?? [],
                'shot_list' => $moodboard->payload['shot_list'] ?? [],
                'script' => $moodboard->payload['script'] ?? null,
                'music_tone' => $moodboard->payload['music_tone'] ?? null,
            ] : null,
        ], 201);
    }

    public function deliverables(Booking $booking): JsonResponse
    {
        $booking = $this->authorizedBooking($booking)->load(['deliverables', 'vendor.vendorType', 'vendor.portfolios']);
        $state = app(DeliveryService::class)->previewState($booking);
        $vendor = $booking->vendor;
        $unlocked = (bool) $state['downloads_unlocked'];
        $watermarked = (bool) $state['watermarked'];
        $files = $booking->deliverables->map(fn ($file): array => [
            'id' => $file->id,
            'name' => $file->original_name ?: basename((string) $file->path),
            'folder' => $file->folder,
            'version' => $file->version,
            'kind' => $file->mediaKind(),
            'watermarked' => $watermarked || (bool) $file->is_watermarked,
            'unlocked' => (bool) $file->is_unlocked || $unlocked,
            'url' => $this->publicFile($file->path),
        ]);

        $requiresDeliverables = $booking->requiresDeliverables();
        if ($files->isEmpty() && $requiresDeliverables) {
            $files = collect($vendor?->portfolios ?? [])
                ->filter(fn ($item): bool => filled($item->path) && $item->type !== 'link')
                ->values()
                ->map(fn ($item, int $index): array => [
                    'id' => $item->id,
                    'name' => $this->previewFileName($item->title ?: $booking->project_name, $index),
                    'folder' => null,
                    'version' => 1,
                    'kind' => in_array((string) $item->type, ['video', 'image', 'audio'], true)
                        ? (string) $item->type
                        : Deliverable::kindFromPath($item->path, $item->title),
                    'watermarked' => $watermarked,
                    'unlocked' => $unlocked,
                    'url' => $this->publicFile($item->path),
                ]);
        }

        $slug = $vendor?->vendorType?->slug ?? 'photographer';
        $vendorId = (int) ($vendor?->id ?? 1);
        $attendanceApprove = ! $requiresDeliverables;

        return response()->json([
            'project_name' => $booking->project_name ?: 'Session files',
            'vendor_name' => $vendor?->display_name,
            'vendor_type' => $vendor?->vendorType?->name_en,
            'vendor_type_slug' => $slug,
            'vendor_photo' => VendorAppProfile::publicUrl($vendor?->profile_photo)
                ?: VendorPhotos::portrait($slug, $vendorId),
            'date_label' => $booking->scheduled_at?->format('M j, Y'),
            'total' => (float) ($booking->total_paid ?: $booking->session_price ?: 0),
            'status' => $booking->status,
            'watermark_text' => $state['watermark_text'],
            'watermarked' => $watermarked,
            'requires_deliverables' => $requiresDeliverables,
            'can_request_edit' => $requiresDeliverables && in_array($booking->status, ['delivered', 'in_revision'], true),
            'can_approve' => $attendanceApprove
                ? in_array($booking->status, ['accepted', 'checked_in', 'in_progress'], true)
                : in_array($booking->status, ['delivered', 'in_revision', 'checked_in'], true),
            'can_refuse' => $requiresDeliverables && in_array($booking->status, ['delivered', 'in_revision'], true),
            'can_download' => $unlocked,
            'preview' => $state,
            'deliverables' => $files->values()->all(),
        ]);
    }

    public function downloadAllDeliverables(Booking $booking): BinaryFileResponse
    {
        $booking = $this->authorizedBooking($booking);

        return app(DeliveryService::class)->downloadZip($booking, AppClient::requireUser());
    }

    public function downloadDeliverable(Booking $booking, Deliverable $deliverable): StreamedResponse|BinaryFileResponse
    {
        $booking = $this->authorizedBooking($booking);

        return app(DeliveryService::class)->downloadOriginal($booking, $deliverable, AppClient::requireUser());
    }

    public function uploadDelivery(Request $request, Booking $booking): JsonResponse
    {
        $user = AppClient::requireUser();
        $booking = $this->ownedVendorBooking($booking, $user);
        Roles::abortUnlessCan($user, 'deliver_assets', 'Delivering files is disabled for this role.');
        $data = $request->validate([
            'files' => ['required', 'array', 'min:1', 'max:10'],
            'files.*' => ['required', 'file', 'max:51200'],
            'folder' => ['nullable', 'string', 'max:80'],
            'folders' => ['nullable', 'array'],
            'folders.*' => ['nullable', 'string', 'max:80'],
        ]);

        $delivery = app(DeliveryService::class);
        abort_unless($delivery->canUpload($booking), 422, 'Files can be uploaded only while the session is in delivery or revision.');

        try {
            $totalBytes = collect($data['files'])->sum(fn ($file): int => (int) $file->getSize());
            StorageQuota::assertBookingFits($booking->load('deliverables'), $totalBytes);
        } catch (LogicException $exception) {
            return response()->json(['message' => $exception->getMessage()], 422);
        }

        $storedPaths = [];
        $uploaded = [];
        try {
            DB::transaction(function () use ($data, $booking, $delivery, &$storedPaths, &$uploaded): void {
                foreach (array_values($data['files']) as $index => $file) {
                    $path = $file->store('deliverables/'.$booking->id, 'public');
                    $storedPaths[] = $path;
                    $folder = $data['folders'][$index] ?? $data['folder'] ?? null;
                    $uploaded[] = $delivery->upload(
                        $booking->fresh(),
                        $path,
                        $file->getClientOriginalName(),
                        is_string($folder) ? $folder : null,
                    );
                }
            });
        } catch (\Throwable $exception) {
            Storage::disk('public')->delete($storedPaths);

            if ($exception instanceof LogicException) {
                return response()->json(['message' => $exception->getMessage()], 422);
            }

            throw $exception;
        }

        return response()->json([
            'status' => $booking->fresh()->status,
            'uploaded' => collect($uploaded)->map(fn ($file): array => [
                'id' => $file->id,
                'name' => $file->original_name,
                'folder' => $file->folder,
                'version' => $file->version,
            ])->values()->all(),
            'message' => 'Project files uploaded for client review.',
        ], 201);
    }

    public function cancellationQuote(Booking $booking): JsonResponse
    {
        abort_unless(Feature::enabled('cancellation_policies'), 404);

        $user = AppClient::requireUser();
        [$booking, $actor] = $this->cancellableBooking($booking, $user);

        try {
            $quote = app(CancellationService::class)->quote($booking, $actor);
        } catch (LogicException $exception) {
            return response()->json(['message' => $exception->getMessage()], 422);
        }

        return response()->json($this->presentCancellationQuote($booking, $actor, $quote));
    }

    public function accept(Booking $booking): JsonResponse
    {
        $user = AppClient::requireUser();
        Roles::abortUnlessCan($user, 'receive_bookings', 'Booking actions are disabled for this role.');
        $booking = $this->ownedVendorBooking($booking, $user);

        try {
            $updated = app(BookingWorkflow::class)->accept($booking);
        } catch (LogicException $exception) {
            return response()->json(['message' => $exception->getMessage()], 422);
        }

        return response()->json([
            'status' => $updated->status,
            'status_label' => 'Accepted',
            'message' => 'Request accepted. Coordinate with the client and deliver when ready.',
        ]);
    }

    public function reject(Request $request, Booking $booking): JsonResponse
    {
        $user = AppClient::requireUser();
        Roles::abortUnlessCan($user, 'receive_bookings', 'Booking actions are disabled for this role.');
        $booking = $this->ownedVendorBooking($booking, $user);
        $data = $request->validate([
            'reason' => ['nullable', 'string', 'max:1000'],
        ]);

        try {
            $updated = app(BookingWorkflow::class)->reject($booking);
        } catch (LogicException $exception) {
            return response()->json(['message' => $exception->getMessage()], 422);
        }

        if (filled($data['reason'] ?? null)) {
            $updated->update([
                'notes' => trim(($updated->notes ? $updated->notes."\n" : '').'Rejected: '.$data['reason']),
            ]);
        }

        return response()->json([
            'status' => $updated->fresh()->status,
            'status_label' => 'Rejected',
            'message' => 'Request declined. The client has been notified.',
        ]);
    }

    public function cancelByVendor(Request $request, Booking $booking): JsonResponse
    {
        abort_unless(Feature::enabled('cancellation_policies'), 404);

        $user = AppClient::requireUser();
        [$booking, $actor] = $this->cancellableBooking($booking, $user);
        $data = $request->validate([
            'reason' => ['required', 'string', 'max:1000'],
        ]);

        try {
            $quote = app(CancellationService::class)->quote($booking, $actor);
            $updated = app(CancellationService::class)->cancel($booking, $actor, $data['reason']);
        } catch (LogicException $exception) {
            return response()->json(['message' => $exception->getMessage()], 422);
        }

        $settlement = $this->presentCancellationQuote($booking, $actor, $quote);
        $currency = Finance::currency();
        $message = $actor === 'client'
            ? sprintf(
                'Booking cancelled under %s. Refund %s %s.',
                $quote['policy']->name,
                number_format((float) $quote['client_refund'], 2),
                $currency,
            )
            : sprintf(
                'Booking cancelled under %s. Cancellation terms have been applied.',
                $quote['policy']->name,
            );

        return response()->json([
            'status' => $updated->status,
            'actor' => $actor,
            'message' => $message,
            'settlement' => $settlement,
        ]);
    }

    public function requestEdit(Request $request, Booking $booking): JsonResponse
    {
        $booking = $this->ownedBooking($booking);
        Roles::abortUnlessCan(AppClient::requireUser(), 'request_revisions', 'Revisions are disabled for this role.');
        $data = $request->validate([
            'note' => ['nullable', 'string', 'max:2000'],
            'change' => ['nullable', 'string', 'max:500'],
            'comment' => ['nullable', 'string', 'max:500'],
            'file_name' => ['nullable', 'string', 'max:255'],
            'quick_requests' => ['nullable', 'array', 'max:8'],
            'quick_requests.*' => ['string', 'max:40'],
            'references' => ['nullable', 'array', 'max:10'],
            'references.*' => ['file', 'max:10240'],
        ]);

        $note = $this->composeRevisionNote($data);
        abort_if($note === '', 422, 'Describe the edit you need.');

        $paths = [];
        $uploaded = $request->file('references', []);
        if (! is_array($uploaded)) {
            $uploaded = $uploaded ? [$uploaded] : [];
        }
        foreach ($uploaded as $file) {
            if ($file) {
                $paths[] = $file->store('revision-refs/'.$booking->id, 'public');
            }
        }

        try {
            $updated = app(DeliveryService::class)->requestRevision($booking, $note, $booking->client_id, $paths);
        } catch (LogicException $exception) {
            return response()->json(['message' => $exception->getMessage()], 422);
        }

        return response()->json([
            'status' => $updated->status,
            'revision_count' => $updated->revision_count,
            'message' => 'Edit requested. The creator will upload a new version.',
        ]);
    }

    public function approve(Booking $booking): JsonResponse
    {
        $booking = $this->ownedBooking($booking);
        Roles::abortUnlessCan(AppClient::requireUser(), 'approve_payouts', 'Approving delivery is disabled for this role.');

        $attendanceApprove = ! $booking->requiresDeliverables();
        $allowed = $attendanceApprove
            ? ['accepted', 'checked_in', 'in_progress', 'delivered', 'in_revision']
            : ['delivered', 'in_revision', 'checked_in'];
        if (! in_array($booking->status, $allowed, true)) {
            return response()->json([
                'message' => $attendanceApprove
                    ? 'Approve is available at attendance or when shooting starts.'
                    : 'Approve is available after delivery.',
            ], 422);
        }

        try {
            $updated = app(DeliveryService::class)->approve($booking);
        } catch (LogicException $exception) {
            return response()->json(['message' => $exception->getMessage()], 422);
        }

        $preview = app(DeliveryService::class)->previewState($updated);

        return response()->json([
            'status' => $updated->status,
            'escrow_status' => $updated->escrow_status,
            'payout_status' => $updated->payout_status,
            'watermarked' => (bool) ($preview['watermarked'] ?? false),
            'downloads_unlocked' => (bool) ($preview['downloads_unlocked'] ?? true),
            'message' => $attendanceApprove
                ? 'Session approved. Funds are released.'
                : 'Delivery approved. Files are unlocked.',
        ]);
    }

    public function refuse(Request $request, Booking $booking): JsonResponse
    {
        abort_unless(Feature::enabled('disputes'), 422, 'Disputes are disabled.');
        $booking = $this->ownedBooking($booking);
        Roles::abortUnlessCan(AppClient::requireUser(), 'open_disputes', 'Disputes are disabled for this role.');
        $data = $request->validate([
            'reason' => ['required', 'string', 'max:2000'],
        ]);

        if (! in_array($booking->status, ['delivered', 'in_revision'], true)) {
            return response()->json([
                'message' => 'You can refuse only after files are delivered.',
            ], 422);
        }

        try {
            $dispute = app(DeliveryService::class)->rejectAndDispute($booking, $booking->client_id, $data['reason']);
        } catch (LogicException $exception) {
            return response()->json(['message' => $exception->getMessage()], 422);
        }

        return response()->json([
            'status' => $booking->fresh()->status,
            'dispute_id' => $dispute->id,
            'message' => 'Delivery refused. Admin will review the complaint.',
        ]);
    }

    public function disputes(): JsonResponse
    {
        $user = AppClient::requireUser();
        $items = Dispute::query()
            ->with(['booking.vendor.vendorType', 'booking.category'])
            ->where(function ($query) use ($user): void {
                $query->where('opened_by', $user->id)
                    ->orWhereHas('booking', function ($inner) use ($user): void {
                        if ($user->isVendor() && $user->vendor) {
                            $inner->where('vendor_id', $user->vendor->id);
                        } else {
                            $inner->where('client_id', $user->id);
                        }
                    });
            })
            ->latest('id')
            ->limit(40)
            ->get()
            ->map(fn (Dispute $dispute): array => $dispute->toApp())
            ->values()
            ->all();

        return response()->json(['disputes' => $items]);
    }

    public function showDispute(Booking $booking): JsonResponse
    {
        $booking = $this->authorizedBooking($booking)->load(['dispute.booking.vendor.vendorType']);
        abort_unless($booking->dispute, 404, 'No dispute on this booking.');

        return response()->json($booking->dispute->toApp());
    }

    public function openDispute(Request $request, Booking $booking): JsonResponse
    {
        $user = AppClient::requireUser();
        $booking = $user->isVendor()
            ? $this->ownedVendorBooking($booking, $user)
            : $this->ownedBooking($booking);
        abort_unless(Feature::enabled('disputes'), 422, 'Disputes are disabled.');
        Roles::abortUnlessCan($user, 'open_disputes', 'Disputes are disabled for this role.');
        $data = $request->validate([
            'kind' => ['required', Rule::in(['dispute', 'complaint'])],
            'reason' => ['required', 'string', 'max:2000'],
        ]);

        $hadOpenCase = $booking->dispute()
            ->whereIn('status', ['open', 'reviewing'])
            ->exists();

        try {
            $dispute = app(DisputeService::class)->open(
                $booking,
                $user->id,
                $data['reason'],
                $data['kind'],
            );
        } catch (LogicException $exception) {
            return response()->json(['message' => $exception->getMessage()], 422);
        }

        return response()->json([
            ...$dispute->toApp(),
            'message' => $hadOpenCase
                ? 'A dispute is already open for this booking.'
                : 'Dispute opened. Escrow stays held until Lens support decides.',
        ], $hadOpenCase ? 200 : 201);
    }

    protected function ownedBooking(Booking $booking): Booking
    {
        $user = AppClient::requireUser();
        abort_unless($user->canUseClientApp() && (int) $booking->client_id === (int) $user->id, 403, 'This booking is not yours.');

        return $booking;
    }

    protected function ownedVendorBooking(Booking $booking, \App\Models\User $user): Booking
    {
        abort_unless($user->isVendor() && $user->vendor && (int) $booking->vendor_id === (int) $user->vendor->id, 403, 'This booking is not yours.');

        return $booking;
    }

    /**
     * @return array{0: Booking, 1: string}
     */
    protected function cancellableBooking(Booking $booking, \App\Models\User $user): array
    {
        if ($user->canUseClientApp() && (int) $booking->client_id === (int) $user->id) {
            Roles::abortUnlessCan($user, 'book_sessions', 'Booking actions are disabled for this role.');
            abort_unless($booking->isCancellable(), 422, 'This booking can no longer be cancelled.');
            abort_unless(in_array($booking->status, ['pending', 'accepted', 'checked_in', 'in_progress'], true), 422, 'This booking can no longer be cancelled.');

            return [$booking, 'client'];
        }

        if ($user->isVendor() && $user->vendor && (int) $booking->vendor_id === (int) $user->vendor->id) {
            Roles::abortUnlessCan($user, 'receive_bookings', 'Booking actions are disabled for this role.');
            abort_unless($booking->isCancellable(), 422, 'This booking can no longer be cancelled.');
            abort_unless(in_array($booking->status, ['pending', 'accepted', 'checked_in', 'in_progress'], true), 422, 'This booking can no longer be cancelled.');

            return [$booking, 'vendor'];
        }

        abort(403, 'This booking is not yours.');
    }

    /**
     * @param  array{policy: \App\Models\CancellationPolicy, hours_notice: int, client_refund: float, vendor_net: float, platform_fee: float, vendor_penalty: float}  $quote
     * @return array<string, mixed>
     */
    protected function presentCancellationQuote(Booking $booking, string $actor, array $quote): array
    {
        $policy = $quote['policy'];

        return [
            'actor' => $actor,
            'booking_id' => $booking->id,
            'reference' => $booking->reference,
            'currency' => Finance::currency(),
            'session_price' => (float) $booking->session_price,
            'hours_notice' => (int) $quote['hours_notice'],
            'policy' => [
                'id' => $policy->id,
                'name' => $policy->name,
                'description' => $policy->description,
                'min_hours' => $policy->min_hours,
                'max_hours' => $policy->max_hours,
                'client_refund_percent' => (float) $policy->client_refund_percent,
                'vendor_payout_percent' => (float) $policy->vendor_payout_percent,
                'platform_fee_percent' => (float) $policy->platform_fee_percent,
                'vendor_penalty_percent' => (float) $policy->vendor_penalty_percent,
            ],
            'client_refund' => (float) $quote['client_refund'],
            'vendor_net' => (float) $quote['vendor_net'],
            'platform_fee' => (float) $quote['platform_fee'],
            'vendor_penalty' => (float) $quote['vendor_penalty'],
        ];
    }

    protected function authorizedBooking(Booking $booking): Booking
    {
        $user = AppClient::requireUser();

        return $user->isVendor()
            ? $this->ownedVendorBooking($booking, $user)
            : $this->ownedBooking($booking);
    }

    protected function nextReference(): string
    {
        do {
            $reference = 'LN-'.now()->format('ymd').random_int(100, 999);
        } while (Booking::query()->where('reference', $reference)->exists());

        return $reference;
    }

    protected function couponFromCode(?string $code): ?Coupon
    {
        $code = strtoupper(trim((string) $code));
        if ($code === '') {
            return null;
        }

        return Coupon::query()
            ->where('is_active', true)
            ->whereRaw('upper(code) = ?', [$code])
            ->first();
    }

    protected function cityFromLocation(string $location): ?City
    {
        if ($location === '') {
            return null;
        }

        return City::query()
            ->orderByRaw('length(name_en) desc')
            ->get()
            ->first(fn (City $city): bool => stripos($location, $city->name_en) !== false);
    }

    protected function travelFee(Vendor $vendor, ?City $city): float
    {
        try {
            return Travel::fee($vendor, $city);
        } catch (LogicException) {
            return 0.0;
        }
    }

    protected function resolveSessionPrice(
        Vendor $vendor,
        ?string $packageType,
        ?float $hours = null,
        ?float $fallback = null,
    ): ?float {
        if (filled($packageType)) {
            $amount = Pricing::sessionAmount($vendor, $packageType, $hours);
            if ($amount !== null && $amount > 0) {
                return round($amount, 2);
            }

            foreach ($vendor->bookablePackages() as $package) {
                if (($package['key'] ?? null) === $packageType && (float) ($package['price'] ?? 0) > 0) {
                    return round((float) $package['price'], 2);
                }
            }

            return null;
        }

        return $fallback !== null && $fallback > 0 ? round($fallback, 2) : null;
    }

    /**
     * @param  array<string, mixed>  $details
     * @return array<string, string>
     */
    protected function safePaymentDetails(string $method, array $details): array
    {
        $value = fn (string $key): string => trim((string) ($details[$key] ?? ''));

        return match ($method) {
            'card' => array_filter([
                'method' => 'card',
                'card_holder' => $value('card_holder'),
                'card_brand' => $value('card_brand'),
                'card_last4' => substr(preg_replace('/\D+/', '', $value('card_last4')) ?: '', -4),
                'card_expiry' => $value('card_expiry'),
            ]),
            'wallet' => array_filter([
                'method' => 'wallet',
                'wallet_phone' => $value('wallet_phone'),
                'wallet_telecom' => $value('wallet_telecom'),
            ]),
            'paypal' => array_filter([
                'method' => 'paypal',
                'paypal_email' => $value('paypal_email'),
                'paypal_name' => $value('paypal_name'),
            ]),
            default => ['method' => $method],
        };
    }

    protected function composeRevisionNote(array $data): string
    {
        if (filled($data['note'] ?? null)) {
            return trim((string) $data['note']);
        }

        $parts = [];
        $quick = array_values(array_filter($data['quick_requests'] ?? []));
        if ($quick !== []) {
            $parts[] = 'Quick requests: '.implode(', ', $quick);
        }
        if (filled($data['change'] ?? null)) {
            $parts[] = trim((string) $data['change']);
        }
        if (filled($data['comment'] ?? null)) {
            $file = filled($data['file_name'] ?? null) ? $data['file_name'] : 'selected photo';
            $parts[] = 'Photo '.$file.': '.trim((string) $data['comment']);
        }

        return implode("\n", $parts);
    }

    protected function publicFile(?string $path): ?string
    {
        $path = trim((string) $path);
        if ($path === '') {
            return null;
        }
        if (str_starts_with($path, 'http://') || str_starts_with($path, 'https://')) {
            return $path;
        }

        $relative = ltrim(str_replace('\\', '/', $path), '/');
        if (str_starts_with($relative, 'storage/')) {
            $relative = substr($relative, strlen('storage/'));
        }

        return asset('storage/'.$relative);
    }

    protected function previewFileName(?string $title, int $index): string
    {
        $base = preg_replace('/[^A-Za-z0-9]+/', '_', trim((string) $title)) ?: 'Shot';
        $base = trim((string) $base, '_');

        return $base.'_'.str_pad((string) ($index + 1), 2, '0', STR_PAD_LEFT).'.jpg';
    }
}
