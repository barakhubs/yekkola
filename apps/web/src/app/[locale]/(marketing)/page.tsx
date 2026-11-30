import type { Locale } from "@yekkola/i18n";
import { EmptyState } from "@yekkola/ui/blocks/empty-state";
import { Button } from "@yekkola/ui/components/button";
import {
  ArrowRight,
  Award,
  Download,
  Headphones,
  Search,
  Smartphone,
  Sparkles,
  UserRoundCheck,
} from "lucide-react";
import type { Metadata } from "next";
import { getTranslations, setRequestLocale } from "next-intl/server";

import { CategoryTiles } from "@/features/catalog/components/category-tiles";
import { CourseRail } from "@/features/catalog/components/course-rail";
import { SearchForm } from "@/features/catalog/components/search-form";
import { HeroArt } from "@/features/home/components/hero-art";
import { Link } from "@/i18n/navigation";
import { getCategories, getHomeRails } from "@/lib/public-api";
import { localeAlternates } from "@/lib/seo";

/** Rebuilt in the background at most every 5 minutes (ISR). */
export const revalidate = 300;

/** Quick picks under the search: the catalogue's audience filter, exam prep first (the core persona). */
const AUDIENCES = ["exetat", "universite", "secondaire", "professionnel"] as const;

const FEATURES = [
  {
    key: "verified",
    Icon: UserRoundCheck,
    tint: "bg-indigo-100 text-indigo-800 dark:bg-indigo-900 dark:text-indigo-100",
  },
  { key: "offline", Icon: Download, tint: "bg-teal-100 text-teal-800 dark:bg-teal-900 dark:text-teal-100" },
  { key: "lowData", Icon: Headphones, tint: "bg-sky-100 text-sky-800 dark:bg-sky-900 dark:text-sky-100" },
  { key: "mobileMoney", Icon: Smartphone, tint: "bg-amber-300 text-indigo-800" },
] as const;

const STEPS = [
  { key: "find", Icon: Search },
  { key: "learn", Icon: Download },
  { key: "certify", Icon: Award },
] as const;

export async function generateMetadata({
  params,
}: {
  params: Promise<{ locale: string }>;
}): Promise<Metadata> {
  const { locale } = await params;

  return { alternates: localeAlternates("/", locale as Locale) };
}

/**
 * Home (PRD-04 FR-01): search first, then what sets Yekkola apart, then the admin-featured, popular, free and new
 * rails, categories, how it works, and a call to teach.
 */
export default async function HomePage({ params }: { params: Promise<{ locale: string }> }) {
  const { locale: rawLocale } = await params;
  const locale = rawLocale as Locale;
  setRequestLocale(locale);
  const t = await getTranslations("web");
  const [rails, categories] = await Promise.all([getHomeRails(), getCategories()]);
  const empty = Object.values(rails).every((rail) => rail.length === 0);

  return (
    <>
      {/* Hero */}
      <section className="relative isolate overflow-hidden bg-surface">
        <div
          aria-hidden
          className="absolute inset-0 -z-10 pattern-lattice text-indigo-800 opacity-5 dark:text-indigo-300"
        />
        <div
          aria-hidden
          className="absolute -top-40 -right-40 -z-10 size-144 rounded-full bg-indigo-200/40 blur-3xl dark:bg-indigo-900/40"
        />
        <div className="mx-auto grid max-w-7xl items-center gap-10 px-4 py-12 sm:px-6 sm:py-16 lg:grid-cols-[1.15fr_1fr] lg:py-24">
          <div className="grid content-center gap-6">
            <p className="inline-flex w-fit items-center gap-2 rounded-full border bg-background/80 px-3 py-1 text-sm font-bold text-indigo-800 shadow-sm dark:text-indigo-200">
              <Sparkles aria-hidden className="size-4 text-amber-500" />
              {t("home.eyebrow")}
            </p>
            <h1 className="max-w-2xl text-4xl leading-[1.08] font-black tracking-tight text-indigo-950 sm:text-5xl lg:text-6xl dark:text-white">
              {t.rich("home.title", {
                hl: (chunks) => (
                  // An inline background, so the highlight wraps line by line on narrow phones.
                  <span className="bg-linear-to-t from-amber-300/80 from-35% to-transparent to-35% box-decoration-clone px-1 text-indigo-800 dark:from-amber-300/25 dark:text-indigo-200">
                    {chunks}
                  </span>
                ),
              })}
            </h1>
            <p className="max-w-xl text-lg text-muted-foreground sm:text-xl">{t("home.subtitle")}</p>
            <div className="grid max-w-xl gap-3">
              <h2 className="sr-only">{t("home.searchTitle")}</h2>
              <SearchForm locale={locale} id="home-search" />
              <div className="flex flex-wrap items-center gap-2 text-sm">
                <span className="font-semibold text-muted-foreground">{t("home.quickPicks")}</span>
                {AUDIENCES.map((audience) => (
                  <Link
                    key={audience}
                    href={`/courses?audience=${audience}`}
                    className="rounded-full border bg-background px-3 py-1 font-semibold transition-colors hover:border-indigo-300 hover:bg-accent hover:text-accent-foreground"
                  >
                    {t(`catalog.audiences.${audience}`)}
                  </Link>
                ))}
              </div>
            </div>
          </div>
          <HeroArt />
        </div>
      </section>

      {/* What sets Yekkola apart */}
      <section aria-labelledby="home-features" className="border-b">
        <div className="mx-auto grid max-w-7xl gap-8 px-4 py-14 sm:px-6 sm:py-20">
          <div className="grid max-w-2xl gap-2">
            <h2 id="home-features" className="text-2xl font-extrabold tracking-tight sm:text-3xl">
              {t("home.featuresTitle")}
            </h2>
            <p className="text-muted-foreground">{t("home.featuresSubtitle")}</p>
          </div>
          <ul className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
            {FEATURES.map(({ key, Icon, tint }) => (
              <li key={key} className="grid content-start gap-3 rounded-2xl border bg-card p-5">
                <span className={`grid size-11 place-items-center rounded-xl ${tint}`}>
                  <Icon aria-hidden className="size-5" />
                </span>
                <h3 className="text-lg font-bold">{t(`home.features.${key}.title`)}</h3>
                <p className="text-sm text-muted-foreground">{t(`home.features.${key}.body`)}</p>
              </li>
            ))}
          </ul>
        </div>
      </section>

      <div className="mx-auto grid max-w-7xl gap-16 px-4 py-14 sm:px-6 sm:py-20">
        {empty ? <EmptyState title={t("home.emptyRails")} /> : null}
        <CourseRail
          id="featured"
          title={t("catalog.rails.featured")}
          courses={rails.featured}
          locale={locale}
          priority
        />
        <CourseRail
          id="popular"
          title={t("catalog.rails.popular")}
          courses={rails.popular}
          locale={locale}
          href="/courses?sort=popular"
        />
      </div>

      {rails.free.length > 0 ? (
        <div className="bg-amber-50 dark:bg-amber-950/30">
          <div className="mx-auto max-w-7xl px-4 py-14 sm:px-6 sm:py-16">
            <CourseRail
              id="free"
              title={t("catalog.rails.free")}
              courses={rails.free}
              locale={locale}
              href="/courses?price=free"
            />
          </div>
        </div>
      ) : null}

      <div className="mx-auto grid max-w-7xl gap-16 px-4 py-14 sm:px-6 sm:py-20">
        <CourseRail
          id="new"
          title={t("catalog.rails.new")}
          courses={rails.new}
          locale={locale}
          href="/courses?sort=newest"
        />

        {categories.some((c) => c.course_count > 0) ? (
          <section aria-labelledby="home-categories-title" id="home-categories" className="grid gap-5">
            <div className="grid gap-1">
              <h2 id="home-categories-title" className="text-2xl font-extrabold tracking-tight sm:text-3xl">
                {t("catalog.categories")}
              </h2>
              <p className="text-muted-foreground">{t("home.categoriesSubtitle")}</p>
            </div>
            <CategoryTiles categories={categories} />
          </section>
        ) : null}

        {/* How it works */}
        <section aria-labelledby="home-steps" className="grid gap-8">
          <h2 id="home-steps" className="text-2xl font-extrabold tracking-tight sm:text-3xl">
            {t("home.stepsTitle")}
          </h2>
          <ol className="grid gap-4 md:grid-cols-3">
            {STEPS.map(({ key, Icon }, index) => (
              <li key={key} className="relative grid content-start gap-3 rounded-2xl bg-surface p-6">
                <span
                  aria-hidden
                  className="absolute top-4 right-5 text-5xl font-black text-indigo-800/10 dark:text-indigo-300/10"
                >
                  {index + 1}
                </span>
                <span className="grid size-11 place-items-center rounded-xl bg-primary text-primary-foreground">
                  <Icon aria-hidden className="size-5" />
                </span>
                <h3 className="text-lg font-bold">{t(`home.steps.${key}.title`)}</h3>
                <p className="text-sm text-muted-foreground">{t(`home.steps.${key}.body`)}</p>
              </li>
            ))}
          </ol>
        </section>

        {/* Teach call to action */}
        <section
          aria-labelledby="home-teach"
          className="relative isolate overflow-hidden rounded-3xl bg-indigo-800 px-6 py-12 text-white sm:px-12 sm:py-16"
        >
          <div aria-hidden className="absolute inset-0 -z-10 pattern-lattice text-white opacity-7" />
          <div
            aria-hidden
            className="absolute -right-24 -bottom-24 -z-10 size-80 rounded-full bg-amber-300/30 blur-3xl"
          />
          <div className="grid max-w-2xl gap-4">
            <h2 id="home-teach" className="text-3xl font-black tracking-tight sm:text-4xl">
              {t("home.teachTitle")}
            </h2>
            <p className="text-lg text-indigo-100">{t("home.teachBody")}</p>
            <Button asChild variant="accent" size="lg" className="mt-2 w-fit rounded-full">
              <Link href="/teach">
                {t("home.teachCta")}
                <ArrowRight aria-hidden />
              </Link>
            </Button>
          </div>
        </section>
      </div>
    </>
  );
}
