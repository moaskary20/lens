<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\IssueReport;
use App\Support\AppClient;
use App\Support\Feature;
use App\Support\Roles;
use App\Support\LensNotifier;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

class IssueController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        abort_unless(Feature::enabled('issue_reports'), 404, 'Issue reports are disabled.');

        $user = AppClient::requireUser($request);
        Roles::abortUnlessCan($user, 'report_issues', 'Reporting issues is disabled for this role.');

        $issues = IssueReport::query()
            ->where('user_id', $user->id)
            ->latest('id')
            ->limit(50)
            ->get()
            ->map(fn (IssueReport $issue): array => $this->present($issue))
            ->values()
            ->all();

        return response()->json(['issues' => $issues]);
    }

    public function show(Request $request, IssueReport $issue): JsonResponse
    {
        abort_unless(Feature::enabled('issue_reports'), 404, 'Issue reports are disabled.');

        $user = AppClient::requireUser($request);
        Roles::abortUnlessCan($user, 'report_issues', 'Reporting issues is disabled for this role.');
        abort_unless((int) $issue->user_id === (int) $user->id, 404);

        return response()->json(['issue' => $this->present($issue)]);
    }

    public function store(Request $request): JsonResponse
    {
        abort_unless(Feature::enabled('issue_reports'), 422, 'Issue reports are disabled.');

        $data = $request->validate([
            'topic' => ['required', Rule::in(array_keys(IssueReport::TOPICS))],
            'subject' => ['required', 'string', 'max:120'],
            'body' => ['required', 'string', 'max:2000'],
            'name' => ['nullable', 'string', 'max:80'],
            'email' => ['nullable', 'email', 'max:120'],
            'phone' => ['nullable', 'string', 'max:20'],
            'booking_reference' => ['nullable', 'string', 'max:40'],
            'app_version' => ['nullable', 'string', 'max:20'],
            'platform' => ['nullable', 'string', 'max:20'],
            'guest' => ['nullable', 'boolean'],
        ]);

        $user = $request->boolean('guest') ? null : AppClient::user($request);
        if ($user && ! ($user->canUseClientApp() || $user->isVendor())) {
            $user = null;
        }
        if ($user) {
            Roles::abortUnlessCan($user, 'report_issues', 'Reporting issues is disabled for this role.');
        }

        $name = trim((string) ($data['name'] ?? $user?->name ?? ''));
        $email = strtolower(trim((string) ($data['email'] ?? $user?->email ?? '')));
        abort_if($name === '' || $email === '', 422, 'Name and email are required.');

        $issue = IssueReport::query()->create([
            'user_id' => $user?->id,
            'name' => $name,
            'email' => $email,
            'phone' => $data['phone'] ?? $user?->phone,
            'topic' => $data['topic'],
            'subject' => $data['subject'],
            'body' => $data['body'],
            'booking_reference' => $data['booking_reference'] ?? null,
            'app_version' => $data['app_version'] ?? null,
            'platform' => $data['platform'] ?? null,
            'status' => 'open',
        ]);

        $issue->refresh();

        $ticketLabel = 'Ticket number '.$issue->reference;

        LensNotifier::staff(
            LensNotifier::ISSUE_REPORTED,
            'New app issue',
            $ticketLabel.' · '.$issue->topicLabel().' · '.$issue->subject,
            $user?->id,
            \App\Filament\Resources\IssueReportResource::getUrl('edit', ['record' => $issue]),
        );

        if ($user) {
            LensNotifier::toUser(
                $user,
                LensNotifier::ISSUE_UPDATED,
                'We received your report',
                $ticketLabel.'. Lens support will review your report and follow up here.',
                LensNotifier::screenLink('issues', [
                    'issue_id' => $issue->id,
                    'reference' => $issue->reference,
                ]),
            );
        }

        return response()->json([
            'ok' => true,
            'id' => $issue->id,
            'reference' => $issue->reference,
            'ticket_number' => $issue->reference,
            'status' => $issue->status,
            'message' => 'Your report is with Lens support. '.$ticketLabel.'.',
            'issue' => $this->present($issue),
        ], 201);
    }

    /**
     * @return array<string, mixed>
     */
    protected function present(IssueReport $issue): array
    {
        return [
            'id' => $issue->id,
            'reference' => $issue->reference,
            'ticket_number' => $issue->reference,
            'topic' => $issue->topic,
            'topic_label' => $issue->topicLabel(),
            'subject' => $issue->subject,
            'body' => $issue->body,
            'status' => $issue->status,
            'status_label' => IssueReport::STATUSES[$issue->status] ?? ucfirst((string) $issue->status),
            'staff_reply' => filled($issue->staff_reply) ? (string) $issue->staff_reply : null,
            'booking_reference' => $issue->booking_reference,
            'created_at' => $issue->created_at?->toIso8601String(),
            'created_label' => $issue->created_at?->timezone(config('app.timezone'))->format('j M Y · g:i A'),
            'updated_at' => $issue->updated_at?->toIso8601String(),
            'resolved_at' => $issue->resolved_at?->toIso8601String(),
        ];
    }
}
