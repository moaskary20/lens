<?php

namespace App\Support;

use Illuminate\Validation\Rule;

class Gender
{
    public const MALE = 'male';

    public const FEMALE = 'female';

    /**
     * @return array<string, string>
     */
    public static function options(): array
    {
        return [
            self::MALE => 'Man',
            self::FEMALE => 'Woman',
        ];
    }

    /**
     * @return list<string>
     */
    public static function values(): array
    {
        return [self::MALE, self::FEMALE];
    }

    /**
     * @return array<int, mixed>
     */
    public static function rule(bool $required = true): array
    {
        return [
            $required ? 'required' : 'nullable',
            'string',
            Rule::in(self::values()),
        ];
    }
}
