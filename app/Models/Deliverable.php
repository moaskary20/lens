<?php

namespace App\Models;

use App\Support\DeliveryProtection;
use App\Support\VendorAppProfile;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Collection;

class Deliverable extends Model
{
    protected $fillable = [
        'booking_id', 'path', 'original_name', 'folder', 'is_watermarked', 'is_unlocked', 'version',
    ];

    protected function casts(): array
    {
        return [
            'is_watermarked' => 'boolean',
            'is_unlocked' => 'boolean',
        ];
    }

    public function booking(): BelongsTo
    {
        return $this->belongsTo(Booking::class);
    }

    public function publicUrl(): ?string
    {
        return VendorAppProfile::publicUrl($this->path);
    }

    public function previewUrl(): ?string
    {
        $url = $this->publicUrl();
        if ($url) {
            return $url;
        }

        $path = trim(str_replace('\\', '/', (string) $this->path));
        if ($path === '' || $path === '0') {
            return null;
        }
        if (str_starts_with($path, 'http://') || str_starts_with($path, 'https://')) {
            return $path;
        }
        $relative = ltrim($path, '/');
        if (str_starts_with($relative, 'storage/')) {
            $relative = substr($relative, strlen('storage/'));
        }

        return $relative === '' ? null : asset('storage/'.$relative);
    }

    public function isImage(): bool
    {
        return self::kindFromPath($this->path, $this->original_name) === 'image';
    }

    public function isVideo(): bool
    {
        return self::kindFromPath($this->path, $this->original_name) === 'video';
    }

    public function mediaKind(): string
    {
        return self::kindFromPath($this->path, $this->original_name);
    }

    public static function kindFromPath(?string $path, ?string $name = null): string
    {
        $extension = strtolower(pathinfo((string) ($name ?: $path), PATHINFO_EXTENSION));
        if (in_array($extension, ['mp4', 'mov', 'm4v', 'webm', 'avi', 'mkv'], true)) {
            return 'video';
        }
        if (in_array($extension, ['jpg', 'jpeg', 'png', 'webp', 'gif', 'heic', 'bmp'], true)) {
            return 'image';
        }

        return 'file';
    }

    /**
     * @return Collection<string, Collection<int, self>>
     */
    public static function folderGroups(?Booking $booking): Collection
    {
        if (! $booking) {
            return collect();
        }

        $booking->loadMissing('deliverables');

        return $booking->deliverables
            ->sortBy('id')
            ->groupBy(fn (self $file): string => filled($file->folder) ? (string) $file->folder : 'Ungrouped');
    }

    protected static function booted(): void
    {
        static::saving(function (Deliverable $deliverable): void {
            if (! DeliveryProtection::downloadsLocked()) {
                return;
            }

            $booking = $deliverable->booking;
            $approved = $booking && in_array($booking->status, ['approved', 'completed'], true);

            if (! $approved) {
                $deliverable->is_unlocked = false;
            }
        });
    }
}
