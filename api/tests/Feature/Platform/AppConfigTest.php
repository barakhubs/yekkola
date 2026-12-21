<?php

declare(strict_types=1);

it('tells the app the oldest version allowed and where to update, as staff set them', function () {
    $this->getJson('/api/v1/config')->assertOk()
        ->assertJsonPath('data.app.android.min_version', '0.0.0')
        ->assertJsonPath('data.app.ios.store_url', null);

    actingAsStaff(App\Domain\Identity\Enums\Role::Admin);
    $this->putJson('/api/v1/admin/settings', ['app' => [
        'min_android_version' => '1.4.0',
        'min_ios_version' => '1.3.2',
        'android_store_url' => 'https://play.google.com/store/apps/details?id=com.yekkola.app',
        'ios_store_url' => null,
    ]])->assertOk()->assertJsonPath('data.app.min_android_version', '1.4.0');

    $this->putJson('/api/v1/admin/settings', ['app' => [
        'min_android_version' => '1.4', 'min_ios_version' => '1.3.2', 'android_store_url' => null, 'ios_store_url' => null,
    ]])->assertUnprocessable()->assertJsonValidationErrors('app.min_android_version');

    $this->getJson('/api/v1/config')->assertOk()->assertJsonPath('data.app.android.min_version', '1.4.0');
});
