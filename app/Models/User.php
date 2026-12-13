<?php

namespace App\Models;

use App\Services\WalletService;
use App\Support\Egypt;
use App\Support\LensNotifier;
use App\Support\Roles;
use Database\Factories\UserFactory;
use Filament\Models\Contracts\FilamentUser;
use Filament\Panel;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Foundation\Auth\User as Authenticatable;
use Illuminate\Notifications\Notifiable;

class User extends Authenticatable implements FilamentUser
{
    /** @use HasFactory<UserFactory> */
    use HasFactory, Notifiable;

    protected $fillable = [
        'name',
        'email',
        'google_id',
        'facebook_id',
        'phone',
        'gender',
        'password',
        'role',
        'avatar',
        'is_active',
        'locale',
        'city_id',
        'app_settings',
    ];

    protected $hidden = [
        'password',
        'remember_token',
    ];

    protected function casts(): array
    {
        return [
            'email_verified_at' => 'datetime',
            'password' => 'hashed',
            'is_active' => 'boolean',
            'app_settings' => 'array',
        ];
    }

    public function canAccessPanel(Panel $panel): bool
    {
        if (! $this->is_active) {
            return false;
        }

        return match ($panel->getId()) {
            'admin' => $this->isStaff() || $this->isSupport(),
            'vendor' => $this->isVendor() && $this->vendor()->exists(),
            default => false,
        };
    }

    public function setPhoneAttribute(?string $value): void
    {
        $this->attributes['phone'] = Egypt::normalizeMobile($value);
    }

    public function isAdmin(): bool
    {
        return $this->role === Roles::ADMIN;
    }

    public function isSupervisor(): bool
    {
        return $this->role === Roles::SUPERVISOR;
    }

    public function isSupport(): bool
    {
        return $this->role === Roles::SUPPORT;
    }

    public function isStaff(): bool
    {
        return $this->isAdmin() || $this->isSupervisor();
    }

    public function isClient(): bool
    {
        return $this->role === Roles::CLIENT;
    }

    public function canUseClientApp(): bool
    {
        return $this->isClient() || $this->isStaff();
    }

    public function isVendor(): bool
    {
        return $this->role === Roles::VENDOR;
    }

    public function vendorId(): int
    {
        return (int) ($this->vendor?->id ?: 0);
    }

    public function ownsVendor(?Vendor $vendor): bool
    {
        return $this->isVendor() && $vendor !== null && $this->vendorId() === (int) $vendor->id;
    }

    public function staffCan(string $capability): bool
    {
        return Roles::staffCan($this, $capability);
    }

    public function roleCan(string $capability): bool
    {
        return Roles::roleCan($this, $capability);
    }

    public function city(): BelongsTo
    {
        return $this->belongsTo(City::class);
    }

    public function vendor(): HasOne
    {
        return $this->hasOne(Vendor::class);
    }

    public function bookings(): HasMany
    {
        return $this->hasMany(Booking::class, 'client_id');
    }

    public function wallet(): HasOne
    {
        return $this->hasOne(Wallet::class);
    }

    public function withdrawalRequests(): HasMany
    {
        return $this->hasMany(WithdrawalRequest::class);
    }

    public function coupons(): HasMany
    {
        return $this->hasMany(Coupon::class);
    }

    public function assignedCoupons(): BelongsToMany
    {
        return $this->belongsToMany(Coupon::class, 'coupon_user');
    }

    public function recommendationSignals(): HasMany
    {
        return $this->hasMany(RecommendationSignal::class);
    }

    public function favorites(): HasMany
    {
        return $this->hasMany(Favorite::class);
    }

    public function paymentMethods(): HasMany
    {
        return $this->hasMany(UserPaymentMethod::class);
    }

    public function addresses(): HasMany
    {
        return $this->hasMany(UserAddress::class);
    }

    public function issueReports(): HasMany
    {
        return $this->hasMany(IssueReport::class);
    }

    public function favoriteVendors(): BelongsToMany
    {
        return $this->belongsToMany(Vendor::class, 'favorites')->withTimestamps();
    }

    public function deviceTokens(): HasMany
    {
        return $this->hasMany(DeviceToken::class);
    }

    public function avatarUrl(): ?string
    {
        $path = $this->avatar;
        if (! filled($path) && $this->isVendor()) {
            $this->loadMissing('vendor');
            $path = $this->vendor?->profile_photo;
        }

        return \App\Support\VendorAppProfile::publicUrl(is_string($path) ? $path : null);
    }

    protected static function booted(): void
    {
        static::deleting(function (User $user): void {
            \App\Support\AccountPurge::beforeUserDelete($user);
        });

        static::created(function (User $user): void {
            app(WalletService::class)->ensure($user);

            if ($user->role === 'client') {
                LensNotifier::staff(
                    LensNotifier::ACCOUNT_REGISTERED,
                    'New account',
                    $user->name.' registered as client.',
                    $user->id,
                    \App\Filament\Resources\ClientResource::getUrl('edit', ['record' => $user]),
                );
            }

            if (in_array($user->role, ['client', 'vendor'], true)) {
                LensNotifier::toUser(
                    $user,
                    LensNotifier::ACCOUNT_REGISTERED,
                    'Welcome to Lens',
                    'Your '.$user->role.' account is ready.',
                );
            }
        });
    }
}
