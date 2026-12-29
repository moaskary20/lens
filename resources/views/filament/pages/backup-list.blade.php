@php
    $backups = $this->getBackups();
    $summary = $this->getBackupSummary();
    $typeLabels = [
        'manual' => ['Manual', 'background: rgba(255,90,31,0.16); color: #FF875C;'],
        'auto' => ['Automatic', 'background: rgba(61,139,95,0.2); color: #6EE7A8;'],
        'pre_restore' => ['Pre-restore', 'background: rgba(247,150,70,0.2); color: #FBBF77;'],
        'uploaded' => ['Uploaded', 'background: rgba(96,165,250,0.18); color: #93C5FD;'],
    ];
@endphp

<div class="space-y-4">
    <div style="display:flex; flex-wrap:wrap; gap:12px; align-items:center; justify-content:space-between; padding:12px 16px; border-radius:12px; border:1px solid rgba(255,255,255,0.08); background:rgba(255,255,255,0.02);">
        <div style="display:flex; flex-wrap:wrap; gap:20px; font-size:13px;">
            <div>
                <span style="color:#9A9892;">Status:</span>
                <strong style="margin-left:4px; color:{{ $summary['enabled'] ? '#6EE7A8' : '#C8C4BB' }};">
                    {{ $summary['enabled'] ? 'Automatic (' . $summary['frequency_label'] . ')' : 'Manual only' }}
                </strong>
            </div>
            <div>
                <span style="color:#9A9892;">Backups stored:</span>
                <strong style="margin-left:4px;">{{ $summary['count'] }} ({{ $summary['total_size'] }})</strong>
            </div>
            <div>
                <span style="color:#9A9892;">Last automatic backup:</span>
                <strong style="margin-left:4px;">
                    {{ $summary['last_run_at'] ? \Illuminate\Support\Carbon::parse($summary['last_run_at'])->format('Y-m-d H:i') : 'Never' }}
                </strong>
            </div>
        </div>
    </div>

    @if (empty($backups))
        <div style="padding:28px 16px; text-align:center; border-radius:12px; border:1px dashed rgba(255,255,255,0.14); color:#9A9892; font-size:14px;">
            No database backups yet. Click <strong>Create backup now</strong> above to generate your first full backup.
        </div>
    @else
        <div style="overflow-x:auto; border-radius:12px; border:1px solid rgba(255,255,255,0.08);">
            <table style="width:100%; border-collapse:collapse; font-size:13.5px;">
                <thead>
                    <tr style="border-bottom:1px solid rgba(255,255,255,0.08); text-align:left; color:#9A9892; font-size:12px; text-transform:uppercase; letter-spacing:0.04em;">
                        <th style="padding:12px 14px;">Backup file</th>
                        <th style="padding:12px 14px;">Type</th>
                        <th style="padding:12px 14px;">Created at</th>
                        <th style="padding:12px 14px;">Size</th>
                        <th style="padding:12px 14px; text-align:right;">Actions</th>
                    </tr>
                </thead>
                <tbody>
                    @foreach ($backups as $backup)
                        @php
                            [$typeText, $typeStyle] = $typeLabels[$backup['type']] ?? ['Manual', 'background:rgba(255,255,255,0.1); color:#E4E0D8;'];
                        @endphp
                        <tr wire:key="backup-row-{{ $backup['filename'] }}" style="border-bottom:1px solid rgba(255,255,255,0.06);">
                            <td style="padding:12px 14px; font-family:ui-monospace,SFMono-Regular,Menlo,monospace; font-size:12.5px; word-break:break-all;">
                                {{ $backup['filename'] }}
                            </td>
                            <td style="padding:12px 14px; white-space:nowrap;">
                                <span style="display:inline-block; padding:3px 10px; border-radius:999px; font-size:11.5px; font-weight:600; {{ $typeStyle }}">
                                    {{ $typeText }}
                                </span>
                            </td>
                            <td style="padding:12px 14px; white-space:nowrap; color:#C8C4BB;">
                                {{ $backup['created_at'] }}
                            </td>
                            <td style="padding:12px 14px; white-space:nowrap; color:#C8C4BB;">
                                {{ $backup['size_human'] }}
                            </td>
                            <td style="padding:12px 14px; white-space:nowrap; text-align:right;">
                                <div style="display:inline-flex; gap:8px; align-items:center;">
                                    <a
                                        href="{{ route('admin.backups.download', ['filename' => $backup['filename']]) }}"
                                        style="display:inline-flex; align-items:center; gap:5px; padding:6px 12px; border-radius:8px; font-size:12.5px; font-weight:600; text-decoration:none; background:rgba(255,255,255,0.08); color:#F2EFE9;"
                                    >
                                        Download
                                    </a>
                                    <button
                                        type="button"
                                        wire:click="mountAction('restoreBackup', { filename: @js($backup['filename']) })"
                                        style="display:inline-flex; align-items:center; gap:5px; padding:6px 12px; border-radius:8px; font-size:12.5px; font-weight:600; cursor:pointer; border:none; background:rgba(247,150,70,0.2); color:#FBBF77;"
                                    >
                                        Restore
                                    </button>
                                    <button
                                        type="button"
                                        wire:click="mountAction('deleteBackup', { filename: @js($backup['filename']) })"
                                        style="display:inline-flex; align-items:center; gap:5px; padding:6px 12px; border-radius:8px; font-size:12.5px; font-weight:600; cursor:pointer; border:none; background:rgba(183,58,15,0.28); color:#FCA5A5;"
                                    >
                                        Delete
                                    </button>
                                </div>
                            </td>
                        </tr>
                    @endforeach
                </tbody>
            </table>
        </div>
    @endif
</div>
