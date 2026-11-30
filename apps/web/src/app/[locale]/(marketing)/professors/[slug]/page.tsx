import { formatDate, type Locale } from "@yekkola/i18n";
import { EmptyState } from "@yekkola/ui/blocks/empty-state";
import { BadgeCheck, CalendarDays, MapPin, UserRound } from "lucide-react";
import type { Metadata } from "next";
import Image from "next/image";
import { notFound } from "next/navigation";
import { getFormatter, getTranslations, setRequestLocale } from "next-intl/server";

import { CourseGrid } from "@/features/catalog/components/course-grid";
import { ShareButtons } from "@/features/course/components/share-buttons";
import { ReportButton } from "@/features/moderation/report-button";
import { getPathname } from "@/i18n/navigation";
import { JsonLd, professorJsonLd } from "@/lib/json-ld";
import { getProfessor } from "@/lib/public-api";
import { localeAlternates } from "@/lib/seo";

interface Props {
  params: Promise<{ locale: string; slug: string }>;
}

export const revalidate = 300;

export function generateStaticParams() {
  return [];
}

export async function generateMetadata({ params }: Props): Promise<Metadata> {
  const { locale, slug } = await params;
  const professor = await getProfessor(slug);
  if (!professor) {
    return {};
  }

  return {
    title: professor.display_name,
    description: professor.headline ?? professor.bio?.slice(0, 160) ?? undefined,
    alternates: localeAlternates(`/professors/${slug}`, locale as Locale),
    openGraph: {
      type: "profile",
      images: professor.avatar_url ? [{ url: professor.avatar_url }] : undefined,
    },
  };
}

/** A professor's public page with their listed courses (PRD-04 FR-07, PRD-02 FR-12). */
export default async function ProfessorPage({ params }: Props) {
  const { locale: rawLocale, slug } = await params;
  const locale = rawLocale as Locale;
  setRequestLocale(locale);
  const professor = await getProfessor(slug);
  if (!professor) {
    notFound();
  }
  const t = await getTranslations("web");
  const format = await getFormatter();
  const siteUrl = (process.env.NEXT_PUBLIC_SITE_URL || "http://localhost:3000").replace(/\/$/, "");
  const courseCount = professor.courses?.length ?? 0;
  const stats = [
    { label: t("professor.stats.students"), value: format.number(professor.student_count) },
    ...(professor.rating !== null
      ? [
          {
            label: t("professor.stats.rating", { count: professor.rating_count }),
            value: format.number(professor.rating, { minimumFractionDigits: 1, maximumFractionDigits: 1 }),
          },
        ]
      : []),
    { label: t("professor.stats.courses"), value: format.number(courseCount) },
  ];

  return (
    <>
      <JsonLd data={professorJsonLd(professor, locale)} />
      {/* Profile header: a dark cover band, then the photo overlapping it (PRD-04 FR-07, PRD-02 FR-12). */}
      <header className="relative isolate">
        <div className="relative -z-10 h-36 overflow-hidden bg-indigo-950 sm:h-48">
          <div aria-hidden className="absolute inset-0 pattern-lattice text-white opacity-6" />
          <div
            aria-hidden
            className="absolute -top-20 right-10 size-72 rounded-full bg-amber-300/25 blur-3xl"
          />
        </div>
        <div className="mx-auto grid max-w-7xl gap-6 px-4 sm:px-6 lg:grid-cols-[1fr_auto] lg:items-end">
          <div className="-mt-14 flex flex-col gap-4 sm:-mt-16 sm:flex-row sm:items-end sm:gap-6">
            <div className="relative size-28 shrink-0 overflow-hidden rounded-3xl bg-indigo-100 shadow-xl ring-4 ring-background sm:size-36 dark:bg-indigo-900">
              {professor.avatar_url ? (
                <Image
                  src={professor.avatar_url}
                  alt=""
                  fill
                  priority
                  sizes="144px"
                  className="object-cover"
                />
              ) : (
                <UserRound aria-hidden className="absolute inset-0 m-auto size-1/2 text-indigo-400" />
              )}
            </div>
            <div className="grid gap-1.5 sm:pb-1">
              <div className="flex flex-wrap items-center gap-2">
                <h1 className="text-3xl font-black tracking-tight sm:text-4xl">{professor.display_name}</h1>
                {professor.is_verified ? (
                  <span className="inline-flex items-center gap-1 rounded-full bg-indigo-100 px-2.5 py-1 text-xs font-bold text-indigo-800 dark:bg-indigo-900 dark:text-indigo-100">
                    <BadgeCheck aria-hidden className="size-4" />
                    {t("catalog.verified")}
                  </span>
                ) : null}
              </div>
              {professor.headline ? (
                <p className="text-lg text-muted-foreground">{professor.headline}</p>
              ) : null}
              <p className="flex flex-wrap items-center gap-x-4 gap-y-1 text-sm text-muted-foreground">
                {professor.province ? (
                  <span className="inline-flex items-center gap-1">
                    <MapPin aria-hidden className="size-4" />
                    {professor.province.name}
                  </span>
                ) : null}
                <span className="inline-flex items-center gap-1">
                  <CalendarDays aria-hidden className="size-4" />
                  {t("professor.memberSince", { date: formatDate(professor.member_since, locale, "long") })}
                </span>
              </p>
            </div>
          </div>
          <dl
            className={
              stats.length === 3 ? "grid grid-cols-3 gap-3 lg:w-96" : "grid grid-cols-2 gap-3 lg:w-72"
            }
          >
            {stats.map((stat) => (
              <div key={stat.label} className="grid gap-0.5 rounded-2xl border bg-card px-4 py-3 text-center">
                <dt className="order-2 text-xs font-semibold text-muted-foreground">{stat.label}</dt>
                <dd className="order-1 text-2xl font-black tabular-nums">{stat.value}</dd>
              </div>
            ))}
          </dl>
        </div>
      </header>

      <div className="mx-auto grid max-w-7xl gap-12 px-4 py-10 sm:px-6 sm:py-12">
        {professor.subjects.length > 0 || professor.bio ? (
          <section aria-labelledby="about" className="grid max-w-3xl gap-3">
            <h2 id="about" className="text-2xl font-extrabold tracking-tight">
              {t("professor.about")}
            </h2>
            {professor.subjects.length > 0 ? (
              <ul className="flex flex-wrap gap-2">
                {professor.subjects.map((subject) => (
                  <li key={subject} className="rounded-full bg-surface px-3 py-1 text-sm font-semibold">
                    {subject}
                  </li>
                ))}
              </ul>
            ) : null}
            {professor.bio ? <p className="leading-relaxed whitespace-pre-line">{professor.bio}</p> : null}
          </section>
        ) : null}

        <section aria-labelledby="courses" className="grid gap-5">
          <h2 id="courses" className="text-2xl font-extrabold tracking-tight">
            {t("professor.courses", { name: professor.display_name })}
          </h2>
          {professor.courses && professor.courses.length > 0 ? (
            <CourseGrid courses={professor.courses} locale={locale} />
          ) : (
            <EmptyState title={t("professor.noCourses")} />
          )}
        </section>

        <div className="flex flex-wrap items-center justify-between gap-4 border-t pt-6">
          <ShareButtons
            url={`${siteUrl}${getPathname({ href: `/professors/${slug}`, locale })}`}
            text={professor.display_name}
          />
          <ReportButton type="professor" id={professor.id} returnTo={`/professors/${slug}`} />
        </div>
      </div>
    </>
  );
}
