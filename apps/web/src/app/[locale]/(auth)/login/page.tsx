import type { Locale } from "@yekkola/i18n";
import type { Metadata } from "next";
import { getTranslations, setRequestLocale } from "next-intl/server";
import { Check } from "lucide-react";
import { Suspense } from "react";

import { SignInFlow } from "@/features/auth/components/sign-in-flow";

export async function generateMetadata({
  params,
}: {
  params: Promise<{ locale: string }>;
}): Promise<Metadata> {
  const { locale } = await params;
  const t = await getTranslations({ locale: locale as Locale, namespace: "web.auth" });

  return { title: t("title"), robots: { index: false, follow: false } };
}

/** Phone + SMS code sign-in (PRD-01). */
export default async function LoginPage({ params }: { params: Promise<{ locale: string }> }) {
  const { locale } = await params;
  setRequestLocale(locale as Locale);
  const t = await getTranslations("web.auth");

  return (
    <div className="bg-surface px-4 py-10 sm:py-16">
      <div className="mx-auto grid w-full max-w-5xl overflow-hidden rounded-3xl border bg-card shadow-xl shadow-indigo-950/5 lg:grid-cols-2">
        <aside className="relative isolate hidden overflow-hidden bg-indigo-800 p-10 text-white lg:grid lg:content-between lg:gap-10">
          <div aria-hidden className="absolute inset-0 -z-10 pattern-lattice opacity-8" />
          <div
            aria-hidden
            className="absolute -right-20 -bottom-20 -z-10 size-72 rounded-full bg-amber-300/30 blur-3xl"
          />
          <p className="text-3xl leading-tight font-black tracking-tight">{t("panelTitle")}</p>
          <ul className="grid gap-3 text-indigo-100">
            {(["otp", "offline", "free"] as const).map((key) => (
              <li key={key} className="flex gap-3">
                <span className="mt-0.5 grid size-5 shrink-0 place-items-center rounded-full bg-amber-300 text-indigo-800">
                  <Check aria-hidden className="size-3.5" />
                </span>
                {t(`panelPoints.${key}`)}
              </li>
            ))}
          </ul>
        </aside>
        <div className="grid content-center gap-6 p-6 sm:p-10">
          <div className="grid gap-2">
            <h1 className="text-3xl font-black tracking-tight">{t("title")}</h1>
            <p className="text-muted-foreground">{t("subtitle")}</p>
          </div>
          <Suspense>
            <SignInFlow />
          </Suspense>
        </div>
      </div>
    </div>
  );
}
