<?php

namespace App\Support;

class HomeSlides
{
    /**
     * Hero carousel shared by the website home and the mobile app bootstrap.
     *
     * @return list<array{image: string, kicker: string, title: string, body: string}>
     */
    public static function all(bool $absolute = false): array
    {
        $copy = [
            [
                'kicker' => 'Turn Moments Into Stories',
                'title' => 'Find the Perfect Photographer or Videographer',
                'body' => 'Discover talented creators, book in minutes, and bring your vision to life.',
            ],
            [
                'kicker' => 'Studios ready when you are',
                'title' => 'Book a space that matches the brief',
                'body' => 'From daylight lofts to cyclorama stages, find the right studio in a few taps.',
            ],
            [
                'kicker' => 'Creators for every format',
                'title' => 'Reels, UGC, and motion that convert',
                'body' => 'Pair your idea with specialists who already shoot the look you want.',
            ],
            [
                'kicker' => 'Protected from idea to delivery',
                'title' => 'Escrow keeps every booking honest',
                'body' => 'Pay securely, review the work, and release funds when the job is done.',
            ],
        ];

        $images = [
            'branding/hero-pyramids.jpg',
            'branding/hero-egypt-studio.jpg',
            'branding/hero-egypt-creators.jpg',
            'branding/categories/videographer.jpg',
        ];

        return collect($copy)->values()->map(function (array $slide, int $index) use ($images, $absolute): array {
            $path = $images[$index] ?? $images[0];
            $slide['image'] = $absolute ? asset($path) : '/'.$path;

            return $slide;
        })->all();
    }
}
