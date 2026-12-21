<?php

declare(strict_types=1);

use Spatie\LaravelSettings\Migrations\SettingsMigration;

/** Mobile app versions (architecture §9): every version allowed until staff raise the minimum. */
return new class extends SettingsMigration
{
    public function up(): void
    {
        $this->migrator->add('app.min_android_version', '0.0.0');
        $this->migrator->add('app.min_ios_version', '0.0.0');
        $this->migrator->add('app.android_store_url', null);
        $this->migrator->add('app.ios_store_url', null);
    }
};
