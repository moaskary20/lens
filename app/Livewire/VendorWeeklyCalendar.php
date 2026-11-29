<?php

namespace App\Livewire;

use App\Models\Vendor;
use App\Support\VendorWeeklyHours;
use Filament\Notifications\Notification;
use Livewire\Component;

class VendorWeeklyCalendar extends Component
{
    public int $vendorId;

    public ?Vendor $vendor = null;

    /** @var list<array{weekday:int,label:string,open:bool,windows:list<array{start:string,end:string}>}> */
    public array $weekDays = [];

    public int $weeksAhead = VendorWeeklyHours::WEEKS_AHEAD;

    public function mount(int $vendorId = 0, ?Vendor $vendor = null, mixed $record = null): void
    {
        $resolved = $vendor instanceof Vendor
            ? $vendor
            : Vendor::query()->with('availabilities')->findOrFail($vendorId > 0 ? $vendorId : 0);
        $this->vendor = $resolved;
        $this->vendorId = (int) $resolved->id;
        $this->weekDays = VendorWeeklyHours::hydrate($resolved);
    }

    public function toggleDay(int $index): void
    {
        if (! isset($this->weekDays[$index])) {
            return;
        }
        $open = ! (bool) ($this->weekDays[$index]['open'] ?? false);
        $this->weekDays[$index]['open'] = $open;
        if ($open) {
            $windows = $this->weekDays[$index]['windows'] ?? [];
            if (! is_array($windows) || $windows === []) {
                $this->weekDays[$index]['windows'] = [['start' => '10:00', 'end' => '18:00']];
            }
        }
    }

    public function addWindow(int $dayIndex): void
    {
        if (! isset($this->weekDays[$dayIndex])) {
            return;
        }
        $this->weekDays[$dayIndex]['windows'][] = ['start' => '14:00', 'end' => '18:00'];
    }

    public function removeWindow(int $dayIndex, int $windowIndex): void
    {
        if (! isset($this->weekDays[$dayIndex]['windows'][$windowIndex])) {
            return;
        }
        $windows = $this->weekDays[$dayIndex]['windows'];
        if (count($windows) <= 1) {
            return;
        }
        unset($windows[$windowIndex]);
        $this->weekDays[$dayIndex]['windows'] = array_values($windows);
    }

    public function publish(): void
    {
        $vendor = Vendor::query()->with('availabilities')->findOrFail($this->vendorId);
        try {
            VendorWeeklyHours::publish($vendor, $this->weekDays, $this->weeksAhead);
        } catch (\Illuminate\Validation\ValidationException $e) {
            $message = collect($e->errors())->flatten()->first() ?: 'Check the weekly hours.';
            Notification::make()->title($message)->danger()->send();

            return;
        }

        $this->vendor = $vendor->fresh(['availabilities']);
        $this->weekDays = VendorWeeklyHours::hydrate($this->vendor);

        Notification::make()
            ->title('Calendar updated')
            ->body('Weekly hours published for the next '.$this->weeksAhead.' weeks. Booked slots stayed locked.')
            ->success()
            ->send();

        $this->dispatch('vendor-weekly-calendar-saved');
    }

    public function getOpenCountProperty(): int
    {
        return collect($this->weekDays)->where('open', true)->count();
    }

    /**
     * @return array<string, string>
     */
    public function getTimeOptionsProperty(): array
    {
        return VendorWeeklyHours::timeOptions();
    }

    public function render()
    {
        return view('livewire.vendor-weekly-calendar');
    }
}
