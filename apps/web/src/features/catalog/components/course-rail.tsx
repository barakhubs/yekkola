import type { CourseCardResource } from "@yekkola/api-client/model";
import type { Locale } from "@yekkola/i18n";
import { ArrowRight } from "lucide-react";
import { getTranslations } from "next-intl/server";

import { Link } from "@/i18n/navigation";

import { CourseCard } from "./course-card";

interface CourseRailProps {
  /** Stable id for the heading (aria-labelledby). */
  id: string;
  title: string;
  /** One line under the heading. */
  subtitle?: string;
  courses: CourseCardResource[];
  locale: Locale;
  /** Catalogue link for "See all" (e.g. `/courses?price=free`). */
  href?: string;
  priority?: boolean;
}

/** A horizontal row of course cards; swipes on phones, wraps into a grid on wide screens. */
export async function CourseRail({
  id,
  title,
  subtitle,
  courses,
  locale,
  href,
  priority = false,
}: CourseRailProps) {
  if (courses.length === 0) {
    return null;
  }
  const t = await getTranslations("web.catalog");
  const headingId = `rail-${id}`;

  return (
    <section aria-labelledby={headingId} className="grid gap-5">
      <div className="flex items-end justify-between gap-4">
        <div className="grid gap-1">
          <h2 id={headingId} className="text-2xl font-extrabold tracking-tight sm:text-3xl">
            {title}
          </h2>
          {subtitle ? <p className="text-muted-foreground">{subtitle}</p> : null}
        </div>
        {href ? (
          <Link
            href={href}
            className="group/all inline-flex shrink-0 items-center gap-1 rounded-full px-3 py-1.5 text-sm font-bold text-primary transition-colors hover:bg-accent"
          >
            {t("seeAll")}
            <ArrowRight aria-hidden className="size-4 transition-transform group-hover/all:translate-x-0.5" />
          </Link>
        ) : null}
      </div>
      <ul className="-mx-4 scrollbar-none flex snap-x snap-mandatory gap-4 overflow-x-auto px-4 pt-1 pb-4 sm:-mx-6 sm:px-6 lg:mx-0 lg:grid lg:grid-cols-4 lg:gap-6 lg:overflow-visible lg:px-0">
        {courses.map((course, index) => (
          <li key={course.id} className="w-70 shrink-0 snap-start lg:w-auto">
            <CourseCard course={course} locale={locale} priority={priority && index < 2} />
          </li>
        ))}
      </ul>
    </section>
  );
}
