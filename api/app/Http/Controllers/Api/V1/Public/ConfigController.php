<?php

declare(strict_types=1);

namespace App\Http\Controllers\Api\V1\Public;

use App\Domain\Platform\Settings\AppSettings;
use App\Http\Controllers\Controller;

/** What the mobile app checks at launch (architecture §9): below `min_version` it shows a forced-update screen. */
final class ConfigController extends Controller
{
    /**
     * @return array{data: array{app: array{android: array{min_version: string, store_url: string|null}, ios: array{min_version: string, store_url: string|null}}}}
     */
    public function show(AppSettings $app): array
    {
        return ['data' => ['app' => [
            'android' => ['min_version' => $app->min_android_version, 'store_url' => $app->android_store_url],
            'ios' => ['min_version' => $app->min_ios_version, 'store_url' => $app->ios_store_url],
        ]]];
    }
}
