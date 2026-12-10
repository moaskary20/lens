<?php

namespace App\Support;

use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

class RegisterMedia
{
    public const TOKEN_LENGTH = 40;

    public const TTL_HOURS = 24;

    /**
     * Store a registration media file until the vendor account is created.
     *
     * @return array{token: string, kind: string, name: string}
     */
    public static function store(UploadedFile $file): array
    {
        self::prune();

        $token = Str::random(self::TOKEN_LENGTH);
        $kind = self::kind($file);
        $directory = 'register-tmp/'.$token;
        $path = $file->store($directory, 'local');

        Storage::disk('local')->put($directory.'/meta.json', json_encode([
            'path' => $path,
            'kind' => $kind,
            'name' => $file->getClientOriginalName() ?: 'media',
            'created_at' => now()->timestamp,
        ]));

        return [
            'token' => $token,
            'kind' => $kind,
            'name' => $file->getClientOriginalName() ?: 'media',
        ];
    }

    /**
     * Move a previously uploaded file onto the public disk and delete the temp copy.
     *
     * @return array{path: string, kind: string}|null
     */
    public static function consume(string $token): ?array
    {
        if (! preg_match('/^[A-Za-z0-9]{'.self::TOKEN_LENGTH.'}$/', $token)) {
            return null;
        }

        $directory = 'register-tmp/'.$token;
        $metaPath = $directory.'/meta.json';
        if (! Storage::disk('local')->exists($metaPath)) {
            return null;
        }

        $meta = json_decode((string) Storage::disk('local')->get($metaPath), true);
        $source = is_array($meta) ? ($meta['path'] ?? null) : null;
        if (! is_string($source) || ! Storage::disk('local')->exists($source)) {
            Storage::disk('local')->deleteDirectory($directory);

            return null;
        }

        $extension = pathinfo($source, PATHINFO_EXTENSION) ?: 'bin';
        $destination = 'portfolios/'.Str::uuid().'.'.$extension;
        $stream = Storage::disk('local')->readStream($source);
        if ($stream === false) {
            return null;
        }
        Storage::disk('public')->writeStream($destination, $stream);
        if (is_resource($stream)) {
            fclose($stream);
        }
        Storage::disk('local')->deleteDirectory($directory);

        $kind = is_array($meta) && in_array($meta['kind'] ?? '', ['image', 'video', 'audio'], true)
            ? $meta['kind']
            : 'video';

        return ['path' => $destination, 'kind' => $kind];
    }

    public static function kind(UploadedFile $file): string
    {
        $mime = (string) $file->getMimeType();
        if (str_starts_with($mime, 'video/')) {
            return 'video';
        }
        if (str_starts_with($mime, 'audio/')) {
            return 'audio';
        }

        return 'image';
    }

    public static function prune(): void
    {
        $cutoff = now()->subHours(self::TTL_HOURS)->timestamp;
        foreach (Storage::disk('local')->directories('register-tmp') as $directory) {
            $metaPath = $directory.'/meta.json';
            $created = Storage::disk('local')->exists($metaPath)
                ? (int) (json_decode((string) Storage::disk('local')->get($metaPath), true)['created_at'] ?? 0)
                : Storage::disk('local')->lastModified($directory);
            if ($created > 0 && $created < $cutoff) {
                Storage::disk('local')->deleteDirectory($directory);
            }
        }
    }
}
