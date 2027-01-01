@extends('site.layout', ['title' => 'Create account', 'active' => 'account'])

@section('content')
<section class="acc-sub wrap client-register" data-reveal>
    <header class="acc-sub-hero">
        <div class="acc-sub-hero-copy">
            <a class="acc-sub-back" href="{{ route('site.join') }}">
                <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" aria-hidden="true"><path d="M15 6l-6 6 6 6"/></svg>
                Choose role
            </a>
            <div class="acc-sub-title-row">
                <span class="acc-sub-ico" aria-hidden="true">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><circle cx="12" cy="8" r="3.2"/><path d="M5.5 19c1.8-3.4 4-5 6.5-5s4.7 1.6 6.5 5"/></svg>
                </span>
                <div>
                    <h1>Create your client account</h1>
                    <p>Book vendors across Egypt — same login on the website and the Lens app.</p>
                </div>
            </div>
            <ul class="acc-sub-tips">
                <li>Escrow-protected bookings</li>
                <li>Chat after you book</li>
                <li>One account everywhere</li>
            </ul>
        </div>
        <figure class="acc-sub-hero-art" aria-hidden="true">
            <img src="{{ asset('branding/account/join-client.svg') }}" alt="" loading="eager" decoding="async">
        </figure>
    </header>

    <div class="acc-sub-body">
        <div class="acc-sub-card">
            <header class="acc-sub-card-head">
                <span class="acc-sub-card-ico" aria-hidden="true">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><circle cx="12" cy="12" r="9"/><path d="M12 7v5l3 2"/></svg>
                </span>
                <div>
                    <h2>Coming soon</h2>
                    <p dir="rtl" lang="ar">قريبًا سوف يكون متاح</p>
                </div>
            </header>

            <div class="client-register-coming-soon" style="padding:12px 0 4px">
                <p style="margin:0 0 10px; font-size:1.05rem; line-height:1.65; color:var(--text, #f5f2eb)" dir="rtl" lang="ar">
                    تسجيل حساب العميل على الموقع الإلكتروني غير متاح حاليًا — <strong>قريبًا سوف يكون متاح</strong>.
                </p>
                <p style="margin:0 0 22px; color:var(--muted); line-height:1.6">
                    Client account registration on the website is paused for now and will be available soon.
                </p>

                <div class="client-register-actions">
                    <a class="ai-btn" href="{{ route('site.vendors.join') }}">Join as a vendor</a>
                    <a class="ghost-btn" href="{{ route('site.login') }}">Already have an account?</a>
                    <a class="ghost-btn" href="{{ route('site.home') }}">Back to home</a>
                </div>
            </div>
        </div>

        <div class="client-register-perks">
            <article class="client-register-perk">
                <span aria-hidden="true">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><rect x="3" y="7" width="18" height="12" rx="2"/><path d="M3 11h18M7 15h3"/></svg>
                </span>
                <div>
                    <strong>Pay into escrow</strong>
                    <p>Funds release when the job is done.</p>
                </div>
            </article>
            <article class="client-register-perk">
                <span aria-hidden="true">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><path d="M5 6.5A2.5 2.5 0 0 1 7.5 4h9A2.5 2.5 0 0 1 19 6.5v6A2.5 2.5 0 0 1 16.5 15H11l-4 3v-3H7.5A2.5 2.5 0 0 1 5 12.5z"/></svg>
                </span>
                <div>
                    <strong>Chat with vendors</strong>
                    <p>Message after booking is confirmed.</p>
                </div>
            </article>
            <article class="client-register-perk">
                <span aria-hidden="true">
                    <svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8"><circle cx="11" cy="11" r="6"/><path d="m16 16 4 4"/></svg>
                </span>
                <div>
                    <strong>Find the right fit</strong>
                    <p>Photographers, studios, models, and more.</p>
                </div>
            </article>
        </div>
    </div>
</section>
@endsection
