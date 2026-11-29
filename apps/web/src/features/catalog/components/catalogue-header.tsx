import type { ReactNode } from "react";

/** Tinted band at the top of the catalogue and category pages: breadcrumb, title, description, then children. */
export function CatalogueHeader({
  title,
  description,
  breadcrumb,
  children,
}: {
  title: ReactNode;
  description?: ReactNode;
  breadcrumb?: ReactNode;
  children?: ReactNode;
}) {
  return (
    <section className="relative isolate overflow-hidden border-b bg-surface">
      <div
        aria-hidden
        className="absolute inset-0 -z-10 pattern-lattice text-indigo-800 opacity-4 dark:text-indigo-300"
      />
      <div className="mx-auto grid max-w-7xl gap-4 px-4 py-10 sm:px-6 sm:py-14">
        {breadcrumb}
        <h1 className="text-3xl font-black tracking-tight sm:text-4xl">{title}</h1>
        {description ? <p className="max-w-2xl text-lg text-muted-foreground">{description}</p> : null}
        {children ? <div className="mt-2 grid gap-4">{children}</div> : null}
      </div>
    </section>
  );
}
