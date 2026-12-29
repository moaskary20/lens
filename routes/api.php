<?php

use App\Http\Controllers\Api\AccountController;
use App\Http\Controllers\Api\AppController;
use App\Http\Controllers\Api\AuthController;
use App\Http\Controllers\Api\BookingController;
use App\Http\Controllers\Api\ChatController;
use App\Http\Controllers\Api\ClientInboxController;
use App\Http\Controllers\Api\IssueController;
use App\Http\Controllers\Api\SearchController;
use Illuminate\Support\Facades\Route;

Route::get('app/bootstrap', [AppController::class, 'bootstrap']);
Route::get('app/vendors', [AppController::class, 'vendors']);
Route::get('app/vendors/{vendor}', [AppController::class, 'show']);

Route::post('app/auth/login', [AuthController::class, 'login']);
Route::post('app/auth/google', [AuthController::class, 'google']);
Route::post('app/auth/facebook', [AuthController::class, 'facebook']);
Route::post('app/auth/register-media', [AuthController::class, 'uploadRegisterMedia'])
    ->middleware('throttle:30,60');
Route::post('app/auth/register-email', [AuthController::class, 'sendRegisterEmail'])
    ->middleware('throttle:30,1');
Route::post('app/auth/register-email/verify', [AuthController::class, 'verifyRegisterEmail'])
    ->middleware('throttle:60,1');
Route::post('app/auth/register-phone', [AuthController::class, 'checkRegisterPhone'])
    ->middleware('throttle:60,1');
Route::post('app/auth/register', [AuthController::class, 'register']);
Route::post('app/auth/forgot-password', [AuthController::class, 'forgotPassword']);
Route::post('app/auth/reset-password', [AuthController::class, 'resetPassword']);
Route::get('app/auth/me', [AuthController::class, 'me']);
Route::get('app/bookings', [AuthController::class, 'bookings']);
Route::get('app/account/payment-methods', [AccountController::class, 'paymentMethods']);
Route::post('app/account/payment-methods', [AccountController::class, 'storePaymentMethod']);
Route::delete('app/account/payment-methods/{paymentMethod}', [AccountController::class, 'destroyPaymentMethod']);
Route::get('app/account/addresses', [AccountController::class, 'addresses']);
Route::post('app/account/addresses', [AccountController::class, 'storeAddress']);
Route::delete('app/account/addresses/{address}', [AccountController::class, 'destroyAddress']);
Route::get('app/account/settings', [AccountController::class, 'settings']);
Route::post('app/account/settings', [AccountController::class, 'updateSettings']);
Route::get('app/account/profile', [AccountController::class, 'profile']);
Route::delete('app/account', [AccountController::class, 'destroy']);
Route::get('app/account/wallet', [AccountController::class, 'wallet']);
Route::get('app/account/wallet/withdrawals', [AccountController::class, 'withdrawals']);
Route::post('app/account/wallet/withdraw', [AccountController::class, 'requestWithdrawal']);
Route::post('app/account/profile', [AccountController::class, 'updateProfile']);
Route::get('app/issues', [IssueController::class, 'index']);
Route::get('app/issues/{issue}', [IssueController::class, 'show']);
Route::post('app/issues', [IssueController::class, 'store']);
Route::get('app/account/projects', [AccountController::class, 'projects']);
Route::get('app/account/availability', [AccountController::class, 'availabilities']);
Route::post('app/account/availability', [AccountController::class, 'storeAvailability']);
Route::post('app/account/availability/{availability}', [AccountController::class, 'updateAvailability']);
Route::delete('app/account/availability/{availability}', [AccountController::class, 'destroyAvailability']);
Route::get('app/vendors/{vendor}/availability', [AppController::class, 'vendorAvailability']);
Route::post('app/bookings/quote', [BookingController::class, 'quote']);
Route::post('app/bookings', [BookingController::class, 'store']);
Route::get('app/bookings/{booking}/deliverables', [BookingController::class, 'deliverables']);
Route::get('app/bookings/{booking}/deliverables/download-all', [BookingController::class, 'downloadAllDeliverables']);
Route::get('app/bookings/{booking}/deliverables/{deliverable}/download', [BookingController::class, 'downloadDeliverable']);
Route::post('app/bookings/{booking}/deliverables', [BookingController::class, 'uploadDelivery']);
Route::get('app/bookings/{booking}/cancellation-quote', [BookingController::class, 'cancellationQuote']);
Route::post('app/bookings/{booking}/cancel', [BookingController::class, 'cancelByVendor']);
Route::post('app/bookings/{booking}/accept', [BookingController::class, 'accept']);
Route::post('app/bookings/{booking}/reject', [BookingController::class, 'reject']);
Route::post('app/bookings/{booking}/request-edit', [BookingController::class, 'requestEdit']);
Route::post('app/bookings/{booking}/approve', [BookingController::class, 'approve']);
Route::post('app/bookings/{booking}/refuse', [BookingController::class, 'refuse']);
Route::get('app/disputes', [BookingController::class, 'disputes']);
Route::get('app/bookings/{booking}/dispute', [BookingController::class, 'showDispute']);
Route::post('app/bookings/{booking}/dispute', [BookingController::class, 'openDispute']);

Route::post('app/conversations', [ChatController::class, 'open']);
Route::get('app/conversations/{conversation}', [ChatController::class, 'show']);
Route::post('app/conversations/{conversation}/messages', [ChatController::class, 'store']);

Route::get('app/favorites', [ClientInboxController::class, 'favorites']);
Route::post('app/favorites/{vendor}', [ClientInboxController::class, 'save']);
Route::delete('app/favorites/{vendor}', [ClientInboxController::class, 'forget']);

Route::get('app/notifications', [ClientInboxController::class, 'notifications']);
Route::post('app/notifications/read-all', [ClientInboxController::class, 'readAll']);
Route::post('app/notifications/clear-all', [ClientInboxController::class, 'clearAll']);
Route::post('app/notifications/{notification}/read', [ClientInboxController::class, 'read']);
Route::post('app/device-token', [ClientInboxController::class, 'registerDevice']);
Route::delete('app/device-token', [ClientInboxController::class, 'forgetDevice']);

Route::prefix('search')->group(function (): void {
    Route::get('catalog', [SearchController::class, 'catalog']);
    Route::post('/', [SearchController::class, 'search']);
    Route::post('assistant/chat', [SearchController::class, 'chat']);
    Route::post('assistant', [SearchController::class, 'assistant']);
    Route::get('recommendations', [SearchController::class, 'recommendations']);
    Route::post('moodboard', [SearchController::class, 'moodboardPreview']);
});

Route::post('bookings/{booking}/moodboard', [SearchController::class, 'moodboard']);
