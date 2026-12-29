<?php

use Illuminate\Foundation\Inspiring;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\Schedule;

Artisan::command('inspire', function () {
    $this->comment(Inspiring::quote());
})->purpose('Display an inspiring quote');

Schedule::command('lens:purge-expired-project-files')->daily();
Schedule::command('lens:send-booking-reminders')->everyFifteenMinutes();
Schedule::command('lens:backup-database --scheduled')->everyFiveMinutes()->withoutOverlapping();
