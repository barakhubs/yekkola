import type { Locale } from "@yekkola/i18n";
import { Button } from "@yekkola/ui/components/button";
import { BadgeCheck, Check, MapPinned, ShieldCheck, Smartphone } from "lucide-react";
import type { Metadata } from "next";
import { getTranslations, setRequestLocale } from "next-intl/server";
import type { ReactNode } from "react";

import { Link } from "@/i18n/navigation";
import { localeAlternates } from "@/lib/seo";

export async function generateMetadata({
  params,
}: {
  params: Promise<{ locale: string }>;
}): Promise<Metadata> {
  const { locale } = await params;
  const t = await getTranslations({ locale: locale as Locale, namespace: "web.teach" });

  return {
    title: t("metaTitle"),
    description: t("subtitle"),
    alternates: localeAlternates("/teach", locale as Locale),
  };
}

const BENEFITS = [
  { key: "reach", icon: <MapPinned aria-hidden className="size-6" /> },
  { key: "earn", icon: <Smartphone aria-hidden className="size-6" /> },
  { key: "protect", icon: <ShieldCheck aria-hidden className="size-6" /> },
  { key: "trust", icon: <BadgeCheck aria-hidden className="size-6" /> },
] as const;

const STEPS = ["apply", "review", "create", "publish"] as const;
const REQUIREMENTS = ["expertise", "experience", "material", "phone"] as const;

/**
 * "Teach on Yekkola" (PRD-02 §6): why, how it works, what it takes, and the way in. Static and light, like the
 * rest of the public site; the application itself is behind sign-in (`/studio/apply`).
 */
export default async function TeachPage({ params }: { params: Promise<{ locale: string }> }) {
  const { locale } = await params;
  setRequestLocale(locale as Locale);
  const t = await getTranslations("web.teach");

  return (
    <div className="grid gap-16 pb-20">
      <section className="relative isolate overflow-hidden bg-indigo-950 text-white">
        <div aria-hidden className="absolute inset-0 -z-10 pattern-lattice opacity-6" />
        <div
          aria-hidden
          className="absolute -bottom-32 left-1/2 -z-10 size-120 -translate-x-1/2 rounded-full bg-indigo-500/30 blur-3xl"
        />
        <div className="mx-auto grid max-w-4xl gap-6 px-4 py-16 text-center sm:py-24">
          <h1 className="text-4xl leading-[1.08] font-black tracking-tight sm:text-6xl">{t("title")}</h1>
          <p className="mx-auto max-w-2xl text-lg text-indigo-100 sm:text-xl">{t("subtitle")}</p>
          <div>
            <Button asChild size="lg" variant="accent" className="rounded-full">
              <Link href="/studio/apply">{t("cta")}</Link>
            </Button>
          </div>
        </div>
      </section>

      <Block title={t("whyTitle")}>
        <ul className="grid gap-4 sm:grid-cols-2">
          {BENEFITS.map(({ key, icon }) => (
            <li key={key} className="flex gap-4 rounded-2xl border bg-card p-6">
              <span className="grid size-12 shrink-0 place-items-center rounded-xl bg-indigo-100 text-indigo-800 dark:bg-indigo-900 dark:text-indigo-100">
                {icon}
              </span>
              <span className="grid gap-1">
                <span className="text-lg font-bold">{t(`benefits.${key}.title`)}</span>
                <span className="text-sm text-muted-foreground">{t(`benefits.${key}.body`)}</span>
              </span>
            </li>
          ))}
        </ul>
      </Block>

      <Block title={t("howTitle")}>
        <ol className="grid gap-4 sm:grid-cols-4">
          {STEPS.map((key, index) => (
            <li key={key} className="grid content-start gap-3 rounded-2xl bg-surface p-6">
              <span
                aria-hidden
                className="grid size-10 place-items-center rounded-xl bg-brand-accent font-extrabold text-brand-accent-foreground"
              >
                {index + 1}
              </span>
              <span className="font-bold">{t(`steps.${key}.title`)}</span>
              <span className="text-sm text-muted-foreground">{t(`steps.${key}.body`)}</span>
            </li>
          ))}
        </ol>
      </Block>

      <Block title={t("needTitle")}>
        <ul className="grid gap-3 sm:grid-cols-2">
          {REQUIREMENTS.map((key) => (
            <li key={key} className="flex gap-3 rounded-2xl border p-4">
              <span className="mt-0.5 grid size-5 shrink-0 place-items-center rounded-full bg-success/15">
                <Check aria-hidden className="size-3.5 text-success" />
              </span>
              {t(`requirements.${key}`)}
            </li>
          ))}
        </ul>
      </Block>

      <section className="mx-auto grid w-[calc(100%-2rem)] max-w-5xl justify-items-center gap-4 rounded-3xl bg-amber-50 px-6 py-12 text-center dark:bg-amber-950/30">
        <h2 className="text-3xl font-black tracking-tight">{t("finalTitle")}</h2>
        <p className="text-muted-foreground">{t("finalBody")}</p>
        <Button asChild size="lg" className="rounded-full">
          <Link href="/studio/apply">{t("cta")}</Link>
        </Button>
      </section>
    </div>
  );
}

function Block({ title, children }: { title: string; children: ReactNode }) {
  return (
    <section className="mx-auto grid w-full max-w-5xl gap-5 px-4">
      <h2 className="text-2xl font-extrabold tracking-tight sm:text-3xl">{title}</h2>
      {children}
    </section>
  );
}
