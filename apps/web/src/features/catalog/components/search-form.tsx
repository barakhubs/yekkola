import type { Locale } from "@yekkola/i18n";
import { Button } from "@yekkola/ui/components/button";
import { cn } from "@yekkola/ui/lib/utils";
import { Search } from "lucide-react";
import { getTranslations } from "next-intl/server";

import { getPathname } from "@/i18n/navigation";

interface SearchFormProps {
  locale: Locale;
  defaultValue?: string;
  /** `hero`: large pill with a submit button (home, catalogue). `header`: compact pill in the site header. */
  variant?: "hero" | "header";
  /** Unique per page: the header and a page can both show a search. */
  id?: string;
  className?: string;
}

/** Catalogue search (PRD-04 FR-03): a plain GET form, so it works before any JavaScript loads. */
export async function SearchForm({
  locale,
  defaultValue,
  variant = "hero",
  id = "catalogue-search",
  className,
}: SearchFormProps) {
  const t = await getTranslations("web.search");
  const header = variant === "header";

  return (
    <form
      action={getPathname({ href: "/courses", locale })}
      method="get"
      role="search"
      aria-label={t("label")}
      className={cn(
        "group/search relative flex w-full items-center rounded-full border bg-background transition-shadow focus-within:border-ring focus-within:ring-2 focus-within:ring-ring/30",
        header ? "h-10" : "h-14 p-1.5 pl-0 shadow-lg shadow-indigo-950/5",
        className,
      )}
    >
      <label htmlFor={id} className="sr-only">
        {t("label")}
      </label>
      <Search
        aria-hidden
        className={cn(
          "pointer-events-none shrink-0 text-muted-foreground",
          header ? "ml-3.5 size-4" : "ml-5 size-5",
        )}
      />
      <input
        id={id}
        name="q"
        type="search"
        defaultValue={defaultValue}
        placeholder={t("placeholder")}
        maxLength={100}
        enterKeyHint="search"
        className={cn(
          "h-full min-w-0 flex-1 bg-transparent outline-none placeholder:text-muted-foreground [&::-webkit-search-cancel-button]:hidden",
          header ? "px-2.5 text-sm" : "px-3 text-base",
        )}
      />
      {header ? null : (
        <Button type="submit" className="h-full rounded-full px-5" aria-label={t("submit")}>
          <Search aria-hidden className="sm:hidden" />
          <span className="hidden sm:inline">{t("submit")}</span>
        </Button>
      )}
    </form>
  );
}
