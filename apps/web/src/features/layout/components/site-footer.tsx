import { getTranslations } from "next-intl/server";
import type { ReactNode } from "react";

import { Link } from "@/i18n/navigation";
import { getBranding } from "@/lib/public-api";

import { BrandMark } from "./brand-mark";

function FooterColumn({ title, children }: { title: string; children: ReactNode }) {
  return (
    <div className="grid content-start gap-3">
      <h2 className="text-sm font-bold text-white">{title}</h2>
      <ul className="grid gap-2 text-sm">{children}</ul>
    </div>
  );
}

function FooterLink({ href, children }: { href: string; children: ReactNode }) {
  return (
    <li>
      <Link href={href} className="text-indigo-200 transition-colors hover:text-white hover:underline">
        {children}
      </Link>
    </li>
  );
}

/** Dark footer: brand and tagline, then explore / teach / legal links. */
export async function SiteFooter() {
  const t = await getTranslations();
  const branding = await getBranding();
  const logo = branding.footer_logo_url ?? branding.logo_url;

  return (
    <footer className="relative isolate overflow-hidden bg-indigo-950 text-indigo-200">
      <div aria-hidden className="absolute inset-0 -z-10 pattern-lattice text-white opacity-4" />
      <div className="mx-auto grid max-w-7xl gap-10 px-4 py-12 sm:px-6 md:grid-cols-[1.5fr_1fr_1fr_1fr]">
        <div className="grid content-start gap-4">
          {logo ? (
            // eslint-disable-next-line @next/next/no-img-element -- uploaded by staff, any size
            <img
              src={logo}
              alt={t("common.appName")}
              className="h-9 w-auto max-w-44 object-contain object-left"
            />
          ) : (
            <BrandMark label={t("common.appName")} onDark />
          )}
          <p className="max-w-xs text-base font-semibold text-white">{t("common.tagline")}</p>
        </div>
        <FooterColumn title={t("web.footer.explore")}>
          <FooterLink href="/courses">{t("web.footer.allCourses")}</FooterLink>
          <FooterLink href="/courses?price=free">{t("web.footer.freeCourses")}</FooterLink>
        </FooterColumn>
        <FooterColumn title={t("web.footer.teach")}>
          <FooterLink href="/teach">{t("web.nav.teach")}</FooterLink>
          <FooterLink href="/studio/apply">{t("web.footer.apply")}</FooterLink>
        </FooterColumn>
        <FooterColumn title={t("web.footer.legal")}>
          <FooterLink href="/legal/terms">{t("web.legal.terms.title")}</FooterLink>
          <FooterLink href="/legal/privacy">{t("web.legal.privacy.title")}</FooterLink>
          <FooterLink href="/legal/professor-agreement">{t("web.legal.professorAgreement.title")}</FooterLink>
        </FooterColumn>
      </div>
      <div className="border-t border-white/10">
        <p className="mx-auto max-w-7xl px-4 py-5 text-xs text-indigo-300 sm:px-6">
          {t("web.footer.rights", { year: new Date().getFullYear() })}
        </p>
      </div>
    </footer>
  );
}
