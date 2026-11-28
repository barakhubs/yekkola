<?php

declare(strict_types=1);

namespace App\Http\Resources\Catalog;

use App\Domain\Authoring\Models\Course;
use App\Domain\Authoring\Models\Lesson;
use App\Domain\Authoring\Models\Section;
use App\Domain\Catalog\DownloadEstimate;
use App\Domain\Commerce\Models\Bundle;
use App\Domain\Platform\Settings\CommerceSettings;
use App\Http\Resources\PublicProfessorResource;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * The public course page (PRD-04 FR-05): live version, curriculum outline (no lesson content, no quiz
 * answers), professor block, and the estimated download size at the lowest tier.
 *
 * @mixin Course
 */
final class CourseDetailResource extends JsonResource
{
    public function __construct(Course $course, private readonly DownloadEstimate $estimate)
    {
        parent::__construct($course);
    }

    /**
     * @return array<string, mixed>
     */
    public function toArray(Request $request): array
    {
        $live = $this->liveVersion;
        $estimate = $this->estimate;

        $sections = $live->sections->map(function (Section $section) use ($estimate): array {
            return [
                'id' => $section->id,
                'title' => $section->title,
                'lessons' => $section->lessons->map(function (Lesson $lesson) use ($estimate): array {
                    $bytes = $estimate->bytes($lesson);

                    return [
                        'uid' => $lesson->uid,
                        'type' => $lesson->type->value,
                        'title' => $lesson->title,
                        'duration_seconds' => $lesson->duration_seconds,
                        'is_preview' => $lesson->is_preview,
                        'download_bytes' => $bytes,
                    ];
                })->all(),
            ];
        })->all();

        $category = $this->category;

        return [
            ...(new CourseCardResource($this->resource))->toArray($request),
            'description' => $live->description,
            'outcomes' => $live->outcomes,
            'requirements' => $live->requirements,
            'category' => $category ? [
                'slug' => $category->slug,
                'name' => $category->name,
                'parent' => $category->parent ? ['slug' => $category->parent->slug, 'name' => $category->parent->name] : null,
            ] : null,
            'professor' => new PublicProfessorResource($this->professor),
            'sections' => $sections,
            'lesson_count' => (int) $live->sections->sum(fn (Section $s) => $s->lessons->count()),
            'download_bytes' => (int) $live->sections->sum(
                fn (Section $s) => $s->lessons->sum(fn (Lesson $l) => $estimate->bytes($l)),
            ),
            'updated_at' => $live->reviewed_at?->toIso8601String(),
            /** Someone (a parent, signed in or not) may pay for a student's access (setting "separate payer", PRD-05 FR-14). */
            'can_buy_for_others' => $this->canBuyForOthers(),
            'bundles' => $this->bundleOffers(),
        ];
    }

    /**
     * Bundles on sale that include this course, for the "save with a bundle" offers (PRD-05 FR-13).
     *
     * @return list<array{slug: string, title: string, price: array{amount_minor: int, currency: string}, course_count: int}>
     */
    private function bundleOffers(): array
    {
        if (! $this->relationLoaded('bundles')) {
            return [];
        }

        return $this->bundles->map(fn (Bundle $b) => [
            'slug' => $b->slug,
            'title' => $b->title,
            'price' => $b->price()->toArray(),
            'course_count' => (int) $b->getAttribute('courses_count'),
        ])->values()->all();
    }

    private function canBuyForOthers(): bool
    {
        return app(CommerceSettings::class)->separate_payer_enabled && $this->price_minor > 0;
    }
}
