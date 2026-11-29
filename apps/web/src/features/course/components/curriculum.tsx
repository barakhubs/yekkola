import type { CourseDetailResourceSectionsItem } from "@yekkola/api-client/model";
import { formatBytes, formatDuration, type Locale } from "@yekkola/i18n";
import { ChevronDown, FileText, Headphones, ListChecks, PlayCircle } from "lucide-react";
import { getTranslations } from "next-intl/server";

import { PreviewButton } from "./preview-button";

const ICONS = { video: PlayCircle, audio: Headphones, document: FileText, quiz: ListChecks } as const;
type LessonType = keyof typeof ICONS;

/**
 * Sections and lessons with type, duration, download size and preview (PRD-04 FR-05). Audio and documents
 * are flagged as the low-data option (project-context: data cost is the real constraint).
 */
export async function Curriculum({
  sections,
  locale,
}: {
  sections: CourseDetailResourceSectionsItem[];
  locale: Locale;
}) {
  const t = await getTranslations("web.catalog");

  return (
    <ol className="grid gap-3">
      {sections.map((section, index) => (
        <li key={section.id} className="overflow-hidden rounded-2xl border bg-card">
          <details open={index === 0} className="group">
            <summary className="flex cursor-pointer list-none items-center gap-3 px-4 py-4 font-bold transition-colors hover:bg-surface focus-visible:ring-2 focus-visible:ring-ring focus-visible:outline-none focus-visible:ring-inset sm:px-5 [&::-webkit-details-marker]:hidden">
              <span
                aria-hidden
                className="grid size-8 shrink-0 place-items-center rounded-lg bg-indigo-100 text-sm font-black text-indigo-800 dark:bg-indigo-900 dark:text-indigo-100"
              >
                {index + 1}
              </span>
              <span className="min-w-0 flex-1">{section.title}</span>
              <span className="shrink-0 text-sm font-semibold text-muted-foreground">
                {t("lessons", { count: section.lessons.length })}
              </span>
              <ChevronDown
                aria-hidden
                className="size-4 shrink-0 text-muted-foreground transition-transform group-open:rotate-180"
              />
            </summary>
            <ul className="divide-y border-t">
              {section.lessons.map((lesson) => {
                const type = (lesson.type in ICONS ? lesson.type : "document") as LessonType;
                const Icon = ICONS[type];
                const playable = (type === "video" || type === "audio") && lesson.is_preview;

                return (
                  <li
                    key={lesson.uid}
                    className="flex flex-wrap items-center gap-x-3 gap-y-1 px-4 py-3 text-sm sm:px-5"
                  >
                    <Icon
                      aria-label={t(`lessonTypes.${type}`)}
                      className="size-4 shrink-0 text-muted-foreground"
                    />
                    <span className="min-w-0 flex-1">{lesson.title}</span>
                    {type === "audio" || type === "document" ? (
                      <span className="rounded-full bg-teal-50 px-2 py-0.5 text-xs font-bold text-teal-800 dark:bg-teal-950 dark:text-teal-200">
                        {t("lowData")}
                      </span>
                    ) : null}
                    {playable ? (
                      <PreviewButton lessonUid={lesson.uid} title={lesson.title} kind={type} compact />
                    ) : null}
                    {lesson.duration_seconds ? (
                      <span className="text-muted-foreground tabular-nums">
                        {formatDuration(lesson.duration_seconds, locale)}
                      </span>
                    ) : null}
                    {lesson.download_bytes > 0 ? (
                      <span className="text-xs text-muted-foreground tabular-nums">
                        {formatBytes(lesson.download_bytes, locale)}
                      </span>
                    ) : null}
                  </li>
                );
              })}
            </ul>
          </details>
        </li>
      ))}
    </ol>
  );
}
