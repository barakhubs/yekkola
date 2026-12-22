<?php

declare(strict_types=1);

namespace App\Domain\Identity\Actions;

use App\Domain\Identity\Models\Device;
use App\Domain\Identity\Models\User;
use App\Domain\Protection\RegisteredDevice;
use Illuminate\Support\Facades\DB;

/**
 * The phone making the request reports its push token (PRD-10 FR-04) and app version: FCM rotates tokens, and the
 * student may allow notifications after signing in. Only that phone's own device record changes (token + same
 * install, as for offline licenses). A null token stops pushes to it. As at sign-in, the token belongs to the app
 * install: any other account that held it stops receiving pushes on this phone.
 */
final class UpdateCurrentDevice
{
    public function __construct(private readonly RegisteredDevice $devices) {}

    public function handle(User $user, ?string $installId, ?string $pushToken, ?string $appVersion): Device
    {
        $device = $this->devices->resolve($user, $installId);
        $pushToken = $pushToken === '' ? null : $pushToken;

        return DB::transaction(function () use ($device, $pushToken, $appVersion): Device {
            $device->forceFill([
                'push_token' => $pushToken,
                'app_version' => $appVersion ?? $device->app_version,
                'last_active_at' => now(),
            ])->save();

            if ($pushToken !== null) {
                Device::query()->where('push_token', $pushToken)->whereKeyNot($device->id)->update(['push_token' => null]);
            }

            return $device;
        });
    }
}
