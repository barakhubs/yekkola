<?php

declare(strict_types=1);

use App\Domain\Identity\Models\Device;

beforeEach(function () {
    $token = signInMobile('+243812345678', 'install-android-0001')->json('data.token');
    $this->headers = [...bearer($token), 'X-Device-Id' => 'install-android-0001'];
    freshAuth();
});

it('stores the push token and app version of the phone making the request (PRD-10 FR-04)', function () {
    $this->putJson('/api/v1/me/devices/current', ['push_token' => 'fcm-token-1', 'app_version' => '1.2.0'], $this->headers)
        ->assertOk()->assertJsonPath('data.app_version', '1.2.0')->assertJsonPath('data.is_current', true)
        ->assertJsonMissingPath('data.push_token');

    expect(Device::query()->sole())->push_token->toBe('fcm-token-1')->app_version->toBe('1.2.0');

    freshAuth();
    $this->putJson('/api/v1/me/devices/current', ['push_token' => null], $this->headers)->assertOk();
    expect(Device::query()->sole())->push_token->toBeNull()->app_version->toBe('1.2.0');
});

it('moves a push token to the account now signed in on that phone', function () {
    $this->putJson('/api/v1/me/devices/current', ['push_token' => 'shared-token'], $this->headers)->assertOk();

    $other = signInMobile('+243812345679', 'install-android-0002')->json('data.token');
    freshAuth();
    $this->putJson('/api/v1/me/devices/current', ['push_token' => 'shared-token'], [...bearer($other), 'X-Device-Id' => 'install-android-0002'])->assertOk();

    expect(Device::query()->where('push_token', 'shared-token')->count())->toBe(1)
        ->and(Device::query()->where('install_id', 'install-android-0001')->value('push_token'))->toBeNull();
});

it('refuses a token used from another install, and web sessions', function () {
    $this->putJson('/api/v1/me/devices/current', ['push_token' => 'stolen'], [...$this->headers, 'X-Device-Id' => 'install-other'])
        ->assertStatus(403);

    freshAuth();
    signInWeb('+243812345670')->assertOk();
    $this->putJson('/api/v1/me/devices/current', ['push_token' => 'web'], WEB_APP)->assertStatus(403);

    expect(Device::query()->whereNotNull('push_token')->count())->toBe(0);
});
