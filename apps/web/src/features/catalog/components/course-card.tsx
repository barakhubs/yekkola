import type { CourseCardResource } from "@yekkola/api-client/model";
import { formatDuration, type Locale } from "@yekkola/i18n";
import { BadgeCheck, BookOpen, Clock, UserRound, Users } from "lucide-react";
import Image from "next/image";
import { getTranslations } from "next-intl/server";

import { Link } from "@/i18n/navigation";

import { PriceTag } from "./price-tag";
import { RatingStars } from "./rating-stars";

interface CourseCardProps {
  course: CourseCardResource;
  locale: Locale;
  /** Above the fold (first row): load the cover eagerly for LCP. */
  priority?: boolean;
}

/**
 * PRD-04 FR-04: cover, title, professor, rating, students, price or "Gratuit", duration, language. The whole card
 * is one link (the title's ::after covers it); the teacher's face and badge sit up front — Yekkola sells teachers.
 */
export async function CourseCard({ course, locale, priority = false }: CourseCardProps) {
  const t = await getTranslations("web");
  const common = await getTranslations("common");

  return (
    <article className="group relative flex h-full flex-col overflow-hidden rounded-2xl border bg-card shadow-sm transition-all duration-300 focus-within:ring-2 focus-within:ring-ring focus-within:ring-offset-2 focus-within:ring-offset-background hover:-translate-y-1 hover:shadow-xl hover:shadow-indigo-950/10 motion-reduce:transition-none motion-reduce:hover:translate-y-0">
      <div className="relative aspect-video overflow-hidden bg-indigo-100 dark:bg-indigo-950">
        {course.cover_url ? (
          <Image
            src={course.cover_url}
            alt=""
            fill
            priority={priority}
            sizes="(min-width: 1280px) 20rem, (min-width: 1024px) 25vw, (min-width: 640px) 50vw, 100vw"
            className="object-cover transition-transform duration-500 group-hover:scale-105 motion-reduce:transition-none motion-reduce:group-hover:scale-100"
          />
        ) : (
          <div aria-hidden className="absolute inset-0 text-indigo-800 dark:text-indigo-300">
            <div className="absolute inset-0 pattern-lattice opacity-10" />
            <BookOpen className="absolute inset-0 m-auto size-10 opacity-60" />
          </div>
        )}
        <div className="absolute inset-x-0 top-0 flex items-start justify-between gap-2 p-2.5">
          {course.is_free ? (
            <span className="rounded-full bg-brand-accent px-2.5 py-0.5 text-xs font-extrabold text-brand-accent-foreground shadow-sm">
              {common("free")}
            </span>
          ) : (
            <span />
          )}
          <span className="rounded-full bg-background/90 px-2 py-0.5 text-[0.6875rem] font-bold tracking-wide uppercase shadow-sm backdrop-blur">
            {course.language}
          </span>
        </div>
      </div>

      <div className="flex flex-1 flex-col gap-2.5 p-4">
        {course.category ? (
          <p className="text-xs font-bold tracking-wide text-amber-700 uppercase dark:text-amber-300">
            {course.category.name}
          </p>
        ) : null}
        <h3 className="line-clamp-2 text-base leading-snug font-bold">
          <Link
            href={`/courses/${course.slug}`}
            className="group-hover:text-primary after:absolute after:inset-0 focus-visible:outline-none"
          >
            {course.title}
          </Link>
        </h3>
        <p className="flex min-w-0 items-center gap-2 text-sm text-muted-foreground">
          <span className="relative size-6 shrink-0 overflow-hidden rounded-full bg-indigo-100 dark:bg-indigo-900">
            {course.professor.avatar_url ? (
              <Image src={course.professor.avatar_url} alt="" fill sizes="24px" className="object-cover" />
            ) : (
              <UserRound aria-hidden className="absolute inset-0 m-auto size-3.5 text-indigo-500" />
            )}
          </span>
          <span className="truncate font-semibold">{course.professor.display_name}</span>
          {course.professor.is_verified ? (
            <BadgeCheck aria-label={t("catalog.verified")} className="size-4 shrink-0 text-primary" />
          ) : null}
        </p>
        <div className="flex flex-wrap items-center gap-x-3 gap-y-1 text-sm">
          <RatingStars rating={course.rating} count={course.rating_count} />
          {course.enrollment_count > 0 ? (
            <span className="inline-flex items-center gap-1 text-muted-foreground">
              <Users aria-hidden className="size-3.5" />
              {t("catalog.students", { count: course.enrollment_count })}
            </span>
          ) : null}
        </div>
        <div className="mt-auto flex items-center justify-between gap-3 border-t pt-3">
          {course.is_free ? (
            <span className="text-sm font-bold text-muted-foreground">
              {t(`catalog.levels.${course.level as "beginner" | "intermediate" | "advanced" | "all"}`)}
            </span>
          ) : (
            <PriceTag
              isFree={false}
              price={course.price}
              locale={locale}
              className="text-lg font-extrabold"
            />
          )}
          {course.total_duration_seconds > 0 ? (
            <span className="inline-flex items-center gap-1 text-xs font-semibold text-muted-foreground tabular-nums">
              <Clock aria-hidden className="size-3.5" />
              {formatDuration(course.total_duration_seconds, locale)}
            </span>
          ) : null}
        </div>
      </div>
    </article>
  );
}
