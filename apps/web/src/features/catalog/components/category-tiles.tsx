import type { CategoryResource } from "@yekkola/api-client/model";
import { cn } from "@yekkola/ui/lib/utils";
import { ArrowUpRight } from "lucide-react";
import { getTranslations } from "next-intl/server";

import { Link } from "@/i18n/navigation";

/** Tile tints, cycled in the admin's category order (no meaning attached to a colour). */
const TINTS = [
  "bg-indigo-100 text-indigo-800 dark:bg-indigo-900 dark:text-indigo-100",
  "bg-amber-100 text-amber-800 dark:bg-amber-900 dark:text-amber-100",
  "bg-teal-100 text-teal-800 dark:bg-teal-900 dark:text-teal-100",
  "bg-rose-100 text-rose-800 dark:bg-rose-900 dark:text-rose-100",
  "bg-sky-100 text-sky-800 dark:bg-sky-900 dark:text-sky-100",
  "bg-violet-100 text-violet-800 dark:bg-violet-900 dark:text-violet-100",
] as const;

/** Top-level categories as tiles (home): monogram, name, course count. Empty categories are left out. */
export async function CategoryTiles({ categories }: { categories: CategoryResource[] }) {
  const t = await getTranslations("web.catalog");
  const shown = categories.filter((c) => c.course_count > 0);
  if (shown.length === 0) {
    return null;
  }

  return (
    <ul className="grid grid-cols-2 gap-3 sm:grid-cols-3 sm:gap-4 lg:grid-cols-4">
      {shown.map((category, index) => (
        <li key={category.id}>
          <Link
            href={`/categories/${category.slug}`}
            className="group flex h-full items-center gap-3 rounded-2xl border bg-card p-3 transition-all hover:-translate-y-0.5 hover:border-indigo-200 hover:shadow-lg hover:shadow-indigo-950/5 focus-visible:ring-2 focus-visible:ring-ring focus-visible:outline-none motion-reduce:hover:translate-y-0 sm:p-4 dark:hover:border-indigo-800"
          >
            <span
              aria-hidden
              className={cn(
                "grid size-11 shrink-0 place-items-center rounded-xl text-lg font-black",
                TINTS[index % TINTS.length],
              )}
            >
              {category.name.charAt(0).toUpperCase()}
            </span>
            <span className="grid min-w-0 flex-1 gap-0.5">
              <span className="line-clamp-2 leading-tight font-bold">{category.name}</span>
              <span className="text-xs text-muted-foreground">
                {t("courseCount", { count: category.course_count })}
              </span>
            </span>
            <ArrowUpRight
              aria-hidden
              className="hidden size-4 shrink-0 text-muted-foreground transition-transform group-hover:translate-x-0.5 group-hover:-translate-y-0.5 sm:block"
            />
          </Link>
        </li>
      ))}
    </ul>
  );
}
