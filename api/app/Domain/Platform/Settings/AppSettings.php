<?php

declare(strict_types=1);

namespace App\Domain\Platform\Settings;

use Spatie\LaravelSettings\Settings;

/**
 * The mobile app (architecture §9 "Min app version"): the oldest version still allowed per platform — older apps
 * show a forced-update screen — and where to update it. Store links are null until the store listings exist.
 */
final class AppSettings extends Settings
{
    /** Semantic version, e.g. "1.4.0"; "0.0.0" lets every version in. */
    public string $min_android_version;

    public string $min_ios_version;

    public ?string $android_store_url;

    public ?string $ios_store_url;

    public static function group(): string
    {
        return 'app';
    }
}
