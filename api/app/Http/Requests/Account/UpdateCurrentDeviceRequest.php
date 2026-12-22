<?php

declare(strict_types=1);

namespace App\Http\Requests\Account;

use Illuminate\Foundation\Http\FormRequest;

/** This phone's push token (null: no pushes) and, optionally, its app version. */
final class UpdateCurrentDeviceRequest extends FormRequest
{
    /**
     * @return array<string, mixed>
     */
    public function rules(): array
    {
        return [
            'push_token' => ['present', 'nullable', 'string', 'max:4096'],
            'app_version' => ['sometimes', 'nullable', 'string', 'max:32'],
        ];
    }
}
