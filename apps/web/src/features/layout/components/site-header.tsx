import type { Locale } from "@yekkola/i18n";
import { Button } from "@yekkola/ui/components/button";
import { Search } from "lucide-react";
import { getLocale, getTranslations } from "next-intl/server";
import { Suspense } from "react";

import { ImpersonationBanner } from "@/features/auth/components/impersonation-banner";
import { SearchForm } from "@/features/catalog/components/search-form";
import { Link } from "@/i18n/navigation";
import { getBranding } from "@/lib/public-api";

import { AccountNav } from "./account-nav";
import { BrandMark } from "./brand-mark";
import { LocaleSwitcher } from "./locale-switcher";

/** Sticky, translucent header: logo, explore and teach links, search (wide screens) and account actions. */
export async function SiteHeader() {
  const t = await getTranslations("web.nav");
  const common = await getTranslations("common");
  const locale = (await getLocale()) as Locale;
  const { logo_url } = await getBranding();

  return (
    <header className="sticky top-0 z-40 border-b bg-background/95 md:bg-background/85 md:backdrop-blur-md md:supports-backdrop-filter:bg-background/70">
      <ImpersonationBanner />
      <div className="mx-auto flex h-16 max-w-7xl items-center gap-3 px-4 sm:gap-6 sm:px-6">
        <Link href="/" className="flex shrink-0 items-center gap-2 rounded-md text-primary">
          {logo_url ? (
            // eslint-disable-next-line @next/next/no-img-element -- uploaded by staff, any size; no layout shift (fixed height)
            <img src={logo_url} alt={common("appName")} className="h-9 w-auto max-w-44 object-contain" />
          ) : (
            <BrandMark label={common("appName")} />
          )}
        </Link>

        <nav className="hidden items-center gap-1 md:flex">
          <Button asChild variant="ghost" size="sm">
            <Link href="/courses">{t("explore")}</Link>
          </Button>
          <Button asChild variant="ghost" size="sm" className="hidden lg:inline-flex">
            <Link href="/teach">{t("teach")}</Link>
          </Button>
        </nav>

        <div className="hidden max-w-md flex-1 md:block">
          <SearchForm locale={locale} variant="header" id="header-search" />
        </div>

        <div className="ml-auto flex items-center gap-1 sm:gap-1.5">
          <Button asChild variant="ghost" size="sm" className="md:hidden">
            <Link href="/courses" aria-label={t("openSearch")}>
              <Search aria-hidden />
            </Link>
          </Button>
          <Suspense>
            <LocaleSwitcher />
          </Suspense>
          <Suspense fallback={<span className="h-8 w-24" aria-hidden />}>
            <AccountNav />
          </Suspense>
        </div>
      </div>
    </header>
  );
}
