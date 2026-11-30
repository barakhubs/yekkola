import type { CategoryResource } from "@yekkola/api-client/model";
import { cn } from "@yekkola/ui/lib/utils";

import { Link } from "@/i18n/navigation";

interface CategoryListProps {
  categories: CategoryResource[];
  activeSlug?: string;
  className?: string;
}

/** Category chips with course counts; empty categories are left out. */
export function CategoryList({ categories, activeSlug, className }: CategoryListProps) {
  const shown = categories.filter((c) => c.course_count > 0);
  if (shown.length === 0) {
    return null;
  }

  return (
    <ul className={cn("flex flex-wrap gap-2", className)}>
      {shown.map((category) => (
        <li key={category.id}>
          <Link
            href={`/categories/${category.slug}`}
            aria-current={category.slug === activeSlug ? "page" : undefined}
            className={cn(
              "inline-flex items-center gap-2 rounded-full border bg-background px-3.5 py-1.5 text-sm font-semibold transition-colors hover:border-indigo-300 hover:bg-accent",
              category.slug === activeSlug &&
                "border-primary bg-primary text-primary-foreground hover:bg-primary",
            )}
          >
            {category.name}
            <span
              className={cn(
                "text-xs tabular-nums",
                category.slug === activeSlug ? "text-primary-foreground/80" : "text-muted-foreground",
              )}
            >
              {category.course_count}
            </span>
          </Link>
        </li>
      ))}
    </ul>
  );
}
