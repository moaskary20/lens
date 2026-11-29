<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        Schema::table('vendors', function (Blueprint $table) {
            $table->json('pending_profile')->nullable()->after('extras');
            $table->timestamp('pending_submitted_at')->nullable()->after('pending_profile');
        });
    }

    public function down(): void
    {
        Schema::table('vendors', function (Blueprint $table) {
            $table->dropColumn(['pending_profile', 'pending_submitted_at']);
        });
    }
};
