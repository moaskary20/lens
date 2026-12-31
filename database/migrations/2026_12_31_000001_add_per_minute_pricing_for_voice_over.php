<?php

use App\Models\PricingModel;
use App\Models\VendorType;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        if (Schema::hasTable('vendors') && ! Schema::hasColumn('vendors', 'per_minute_price')) {
            Schema::table('vendors', function (Blueprint $table) {
                $table->decimal('per_minute_price', 10, 2)->nullable()->after('per_video_price');
            });
        }

        if (! Schema::hasTable('pricing_models') || ! Schema::hasTable('pricing_model_fields') || ! Schema::hasTable('vendor_types')) {
            return;
        }

        $voiceType = VendorType::query()->where('slug', 'voice')->first();

        $perMinute = PricingModel::query()->updateOrCreate(
            ['slug' => 'per_minute'],
            [
                'vendor_type_id' => $voiceType?->id,
                'name_en' => 'Per minute',
                'name_ar' => 'لكل دقيقة',
                'description' => 'Vendor sets the price per minute of voice over.',
                'is_active' => true,
                'sort_order' => 3,
            ],
        );

        $perMinute->fields()->updateOrCreate(
            ['package_type' => 'per_minute'],
            [
                'key' => 'per_minute_price',
                'storage_key' => 'per_minute_price',
                'label' => 'Price per minute',
                'unit' => 'minute',
                'duration_hours' => null,
                'helper_text' => 'Your rate for one minute of voice over.',
                'sort_order' => 0,
            ],
        );

        if ($voiceType) {
            $voiceType->update([
                'pricing_model' => 'per_minute',
                'pricing_model_id' => $perMinute->id,
            ]);
        }
    }

    public function down(): void
    {
        if (Schema::hasTable('vendor_types') && Schema::hasTable('pricing_models')) {
            $halfFull = PricingModel::query()->where('slug', 'half_full_day')->first();
            if ($halfFull) {
                VendorType::query()->where('slug', 'voice')->update([
                    'pricing_model' => 'half_full_day',
                    'pricing_model_id' => $halfFull->id,
                ]);
            }
            PricingModel::query()->where('slug', 'per_minute')->delete();
        }

        if (Schema::hasTable('vendors') && Schema::hasColumn('vendors', 'per_minute_price')) {
            Schema::table('vendors', function (Blueprint $table) {
                $table->dropColumn('per_minute_price');
            });
        }
    }
};
