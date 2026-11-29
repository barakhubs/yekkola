import { formatBytes, formatDate, formatDuration, type Locale } from "@yekkola/i18n";
import { MoneyText } from "@yekkola/ui/blocks/money-text";
import {
  Award,
  BadgeCheck,
  Check,
  ChevronRight,
  Clock,
  Download,
  Globe,
  ListVideo,
  Smartphone,
  Users,
} from "lucide-react";
import type { Metadata } from "next";
import Image from "next/image";
import { notFound } from "next/navigation";
import { getTranslations, setRequestLocale } from "next-intl/server";

import { WishlistButton } from "@/features/account/wishlist";
import { PriceTag } from "@/features/catalog/components/price-tag";
import { RatingStars } from "@/features/catalog/components/rating-stars";
import { Curriculum } from "@/features/course/components/curriculum";
import { EnrollButton } from "@/features/course/components/enroll-button";
import { PreviewButton } from "@/features/course/components/preview-button";
import { ReviewList } from "@/features/course/components/review-list";
import { ShareButtons } from "@/features/course/components/share-buttons";
import { ReportButton } from "@/features/moderation/report-button";
import { ProfessorSummary } from "@/features/professor/components/professor-summary";
import { getPathname, Link } from "@/i18n/navigation";
import { breadcrumbJsonLd, courseJsonLd, JsonLd } from "@/lib/json-ld";
import { getCourse, getCourseReviews } from "@/lib/public-api";
import { localeAlternates } from "@/lib/seo";

interface Props {
  params: Promise<{ locale: string; slug: string }>;
}

/** Rendered on first visit, then cached and refreshed every 5 minutes (ISR); publishing revalidates by tag. */
export const revalidate = 300;

export function generateStaticParams() {
  return [];
}

export async function generateMetadata({ params }: Props): Promise<Metadata> {
  const { locale, slug } = await params;
  const course = await getCourse(slug);
  if (!course) {
    return {};
  }

  return {
    title: course.title ?? undefined,
    description: course.subtitle ?? course.description?.slice(0, 160) ?? undefined,
    alternates: localeAlternates(`/courses/${slug}`, locale as Locale),
    openGraph: {
      type: "website",
      title: course.title ?? undefined,
      description: course.subtitle ?? undefined,
      images: course.cover_url ? [{ url: course.cover_url, width: 1280, height: 720 }] : undefined,
    },
  };
}

const chip = "rounded-full bg-white/10 px-3 py-1 font-semibold ring-1 ring-white/15";

/** Course page (PRD-04 FR-05): unlisted courses are a 404 for visitors (FR-12). */
export default async function CoursePage({ params }: Props) {
  const { locale: rawLocale, slug } = await params;
  const locale = rawLocale as Locale;
  setRequestLocale(locale);
  const [course, reviews] = await Promise.all([getCourse(slug), getCourseReviews(slug)]);
  if (!course) {
    notFound();
  }
  const t = await getTranslations("web");
  const lessons = course.sections.flatMap((s) => s.lessons);
  const preview = lessons.find((l) => l.is_preview && (l.type === "video" || l.type === "audio"));
  const siteUrl = (process.env.NEXT_PUBLIC_SITE_URL || "http://localhost:3000").replace(/\/$/, "");
  const pageUrl = `${siteUrl}${getPathname({ href: `/courses/${slug}`, locale })}`;
  const crumbs = [
    { name: t("nav.courses"), href: "/courses" },
    ...(course.category ? [{ name: course.category.name, href: `/categories/${course.category.slug}` }] : []),
    { name: course.title ?? slug, href: `/courses/${slug}` },
  ];
  const languageName = t(`catalog.languages.${course.language === "en" ? "en" : "fr"}`);
  const includes = [
    ...(course.total_duration_seconds > 0
      ? [
          {
            Icon: Clock,
            text: t("course.includes.content", {
              duration: formatDuration(course.total_duration_seconds, locale),
            }),
          },
        ]
      : []),
    { Icon: ListVideo, text: t("course.includes.lessons", { count: course.lesson_count }) },
    ...(course.download_bytes > 0
      ? [
          {
            Icon: Download,
            text: t("course.includes.download", { size: formatBytes(course.download_bytes, locale) }),
          },
        ]
      : []),
    { Icon: Smartphone, text: t("course.includes.offline") },
    { Icon: Award, text: t("course.includes.certificate") },
    { Icon: Globe, text: t("course.includes.language", { language: languageName }) },
  ];

  return (
    <article>
      <JsonLd data={courseJsonLd(course, locale)} />
      <JsonLd data={breadcrumbJsonLd(crumbs, locale)} />

      <div className="mx-auto grid max-w-7xl gap-x-10 px-4 sm:px-6 lg:grid-cols-[1fr_24rem] lg:grid-rows-[auto_1fr]">
        {/* Hero: a dark band painted full width by a spread shadow; clip-path keeps it to the band's height and,
            unlike a wide pseudo-element, it adds no horizontal overflow. The purchase card overlaps it. */}
        <header className="relative grid content-start gap-5 bg-indigo-950 py-10 text-white shadow-[0_0_0_100vmax_var(--color-indigo-950)] [clip-path:inset(0_-100vmax)] sm:py-14 lg:col-start-1 lg:row-start-1 lg:min-h-88">
          <nav aria-label={t("catalog.breadcrumb")} className="text-sm text-indigo-200">
            <ol className="flex flex-wrap items-center gap-1">
              <li>
                <Link href="/" className="hover:text-white hover:underline">
                  {t("course.home")}
                </Link>
              </li>
              {crumbs.slice(0, -1).map((crumb) => (
                <li key={crumb.href} className="flex items-center gap-1">
                  <ChevronRight aria-hidden className="size-3.5" />
                  <Link href={crumb.href} className="hover:text-white hover:underline">
                    {crumb.name}
                  </Link>
                </li>
              ))}
            </ol>
          </nav>
          <h1 className="max-w-3xl text-3xl leading-tight font-black tracking-tight sm:text-4xl lg:text-5xl">
            {course.title}
          </h1>
          {course.subtitle ? (
            <p className="max-w-3xl text-lg text-indigo-100 sm:text-xl">{course.subtitle}</p>
          ) : null}
          <div className="flex flex-wrap items-center gap-x-5 gap-y-2 text-sm text-indigo-100">
            <RatingStars rating={course.rating} count={course.rating_count} onDark />
            <span className="inline-flex items-center gap-1.5">
              <Users aria-hidden className="size-4" />
              {t("catalog.students", { count: course.enrollment_count })}
            </span>
            <span className="inline-flex items-center gap-1.5">
              {t.rich("catalog.by", {
                name: course.professor.display_name,
                professor: (chunks) => (
                  <Link
                    href={`/professors/${course.professor.slug}`}
                    className="font-bold text-white underline-offset-4 hover:underline"
                  >
                    {chunks}
                  </Link>
                ),
              })}
              {course.professor.is_verified ? (
                <BadgeCheck aria-label={t("catalog.verified")} className="size-4 text-amber-300" />
              ) : null}
            </span>
          </div>
          <ul className="flex flex-wrap gap-2 text-sm">
            <li className={chip}>{t("course.language", { language: languageName })}</li>
            <li className={chip}>
              {t("course.level", {
                level: t(
                  `catalog.levels.${course.level as "beginner" | "intermediate" | "advanced" | "all"}`,
                ),
              })}
            </li>
            {course.updated_at ? (
              <li className={chip}>{t("course.updated", { date: formatDate(course.updated_at, locale) })}</li>
            ) : null}
          </ul>
        </header>

        {/* Purchase card: follows the hero on phones; beside it on wide screens, overlapping the band, sticky. */}
        <aside className="mt-6 lg:col-start-2 lg:row-span-2 lg:row-start-1 lg:my-10">
          <div className="grid gap-4 rounded-3xl border bg-card p-4 text-card-foreground shadow-2xl shadow-indigo-950/15 lg:sticky lg:top-24">
            <div className="relative aspect-video overflow-hidden rounded-2xl bg-indigo-100 dark:bg-indigo-950">
              {course.cover_url ? (
                <Image
                  src={course.cover_url}
                  alt=""
                  fill
                  priority
                  sizes="(min-width: 1024px) 24rem, 100vw"
                  className="object-cover"
                />
              ) : null}
            </div>
            <div className="grid gap-3 px-1">
              <PriceTag
                isFree={course.is_free}
                price={course.price}
                locale={locale}
                className="text-3xl font-black"
              />
              <EnrollButton courseId={course.id} slug={slug} isFree={course.is_free} />
              {preview ? (
                <PreviewButton
                  lessonUid={preview.uid}
                  title={preview.title}
                  kind={preview.type as "video" | "audio"}
                />
              ) : null}
              {course.can_buy_for_others ? (
                <Link
                  href={`/courses/${slug}/gift`}
                  className="text-center text-sm font-bold text-primary underline-offset-4 hover:underline"
                >
                  {t("course.payForStudent")}
                </Link>
              ) : null}
            </div>
            <section aria-labelledby="includes" className="grid gap-2.5 border-t px-1 pt-4">
              <h2 id="includes" className="font-bold">
                {t("course.includesTitle")}
              </h2>
              <ul className="grid gap-2 text-sm">
                {includes.map(({ Icon, text }) => (
                  <li key={text} className="flex items-center gap-2.5">
                    <Icon aria-hidden className="size-4 shrink-0 text-primary" />
                    {text}
                  </li>
                ))}
              </ul>
            </section>
            <div className="grid gap-2 border-t px-1 pt-3">
              <div className="flex flex-wrap items-center justify-between gap-2">
                <WishlistButton courseId={course.id} slug={slug} />
                <ShareButtons url={pageUrl} text={course.title ?? ""} />
              </div>
              <ReportButton type="course" id={course.id} returnTo={`/courses/${slug}`} />
            </div>
          </div>
        </aside>

        <div className="grid content-start gap-12 py-10 lg:col-start-1 lg:row-start-2 lg:py-12">
          {course.outcomes.length > 0 ? (
            <section aria-labelledby="outcomes" className="grid gap-4 rounded-3xl bg-surface p-6 sm:p-8">
              <h2 id="outcomes" className="text-2xl font-extrabold tracking-tight">
                {t("course.outcomes")}
              </h2>
              <ul className="grid gap-3 sm:grid-cols-2">
                {course.outcomes.map((outcome) => (
                  <li key={outcome} className="flex gap-3">
                    <span className="mt-0.5 grid size-5 shrink-0 place-items-center rounded-full bg-success/15">
                      <Check aria-hidden className="size-3.5 text-success" />
                    </span>
                    <span>{outcome}</span>
                  </li>
                ))}
              </ul>
            </section>
          ) : null}

          <section aria-labelledby="curriculum" className="grid gap-4">
            <div className="grid gap-1">
              <h2 id="curriculum" className="text-2xl font-extrabold tracking-tight">
                {t("course.curriculum")}
              </h2>
              <p className="text-sm text-muted-foreground">
                {t("course.curriculumSummary", {
                  sections: course.sections.length,
                  lessons: course.lesson_count,
                  duration: formatDuration(course.total_duration_seconds, locale),
                })}
              </p>
              <p className="text-sm text-muted-foreground">{t("course.downloadHint")}</p>
            </div>
            <Curriculum sections={course.sections} locale={locale} />
          </section>

          {course.requirements.length > 0 ? (
            <section aria-labelledby="requirements" className="grid gap-3">
              <h2 id="requirements" className="text-2xl font-extrabold tracking-tight">
                {t("course.requirements")}
              </h2>
              <ul className="grid gap-2">
                {course.requirements.map((requirement) => (
                  <li key={requirement} className="flex gap-3">
                    <span aria-hidden className="mt-2 size-1.5 shrink-0 rounded-full bg-amber-500" />
                    {requirement}
                  </li>
                ))}
              </ul>
            </section>
          ) : null}

          {course.description ? (
            <section aria-labelledby="description" className="grid gap-3">
              <h2 id="description" className="text-2xl font-extrabold tracking-tight">
                {t("course.description")}
              </h2>
              <p className="leading-relaxed whitespace-pre-line">{course.description}</p>
            </section>
          ) : null}

          <section aria-labelledby="professor" className="grid gap-4 rounded-3xl border p-6 sm:p-8">
            <h2 id="professor" className="text-2xl font-extrabold tracking-tight">
              {t("course.professor")}
            </h2>
            <ProfessorSummary professor={course.professor} variant="card" />
            {course.professor.bio ? (
              <p className="line-clamp-6 leading-relaxed whitespace-pre-line text-muted-foreground">
                {course.professor.bio}
              </p>
            ) : null}
          </section>

          {course.bundles.length > 0 ? (
            <section
              aria-labelledby="bundles"
              className="grid gap-3 rounded-3xl bg-amber-50 p-6 dark:bg-amber-950/30"
            >
              <h2 id="bundles" className="text-xl font-extrabold">
                {t("bundle.alsoIn")}
              </h2>
              <ul className="grid gap-2 text-sm">
                {course.bundles.map((b) => (
                  <li key={b.slug} className="flex flex-wrap items-center justify-between gap-2">
                    <Link href={`/bundles/${b.slug}`} className="font-bold text-primary underline">
                      {b.title}
                    </Link>
                    <span className="text-muted-foreground">
                      {t("bundle.summary", { count: b.course_count })} ·{" "}
                      <MoneyText value={b.price} locale={locale} />
                    </span>
                  </li>
                ))}
              </ul>
            </section>
          ) : null}

          <section aria-labelledby="reviews" className="grid gap-4">
            <div className="flex flex-wrap items-center gap-3">
              <h2 id="reviews" className="text-2xl font-extrabold tracking-tight">
                {t("course.reviews")}
              </h2>
              <RatingStars rating={course.rating} count={course.rating_count} />
            </div>
            <ReviewList
              slug={slug}
              reviews={reviews?.data ?? []}
              lastPage={reviews?.meta.last_page ?? 1}
              locale={locale}
              returnTo={`/courses/${slug}`}
            />
          </section>
        </div>
      </div>
    </article>
  );
}
