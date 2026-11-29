<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsToMany;

class Category extends Model
{
    protected $fillable = [
        'slug', 'name_ar', 'name_en', 'icon', 'vendor_type_slugs', 'is_active', 'sort_order',
    ];

    protected function casts(): array
    {
        return [
            'is_active' => 'boolean',
            'vendor_type_slugs' => 'array',
        ];
    }

    public function vendors(): BelongsToMany
    {
        return $this->belongsToMany(Vendor::class);
    }

    /**
     * Empty/null slugs = available for every vendor type.
     */
    public function scopeForVendorType(Builder $query, ?string $slug): Builder
    {
        if ($slug === null || $slug === '') {
            return $query;
        }

        return $query->where(function (Builder $inner) use ($slug): void {
            $inner->whereNull('vendor_type_slugs')
                ->orWhereJsonLength('vendor_type_slugs', 0)
                ->orWhereJsonContains('vendor_type_slugs', $slug);
        });
    }

    public function appliesToVendorType(?string $slug): bool
    {
        if ($slug === null || $slug === '') {
            return true;
        }

        $slugs = $this->vendor_type_slugs ?? [];
        if ($slugs === [] || $slugs === null) {
            return true;
        }

        return in_array($slug, $slugs, true);
    }
}
