import { cn } from "@yekkola/ui/lib/utils";

interface BrandMarkProps {
  /** The app name ("Yekkola"), from translations. */
  label: string;
  /** On a dark band (footer): light wordmark. */
  onDark?: boolean;
  className?: string;
}

/**
 * Built-in wordmark shown until staff upload a logo (Settings → Branding, PRD-09 FR-15): an indigo tile with the
 * initial and an amber dot, then the name. Placeholder for the real logo (docs/brand.md §4).
 */
export function BrandMark({ label, onDark = false, className }: BrandMarkProps) {
  return (
    <span className={cn("inline-flex items-center gap-2", className)}>
      <span
        aria-hidden
        className={cn(
          "relative grid size-8 place-items-center rounded-[0.6rem] text-lg leading-none font-black",
          onDark
            ? "bg-white text-indigo-800"
            : "bg-indigo-800 text-white dark:bg-indigo-300 dark:text-indigo-950",
        )}
      >
        {label.charAt(0)}
        <span
          className={cn(
            "absolute -top-0.5 -right-0.5 size-2.5 rounded-full bg-amber-300 ring-2",
            onDark ? "ring-indigo-950" : "ring-background",
          )}
        />
      </span>
      <span
        className={cn(
          "text-xl font-extrabold tracking-tight",
          onDark ? "text-white" : "text-indigo-800 dark:text-indigo-200",
        )}
      >
        {label}
      </span>
    </span>
  );
}
