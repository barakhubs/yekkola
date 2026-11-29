import { CheckCircle2, GraduationCap, Download, Headphones, Smartphone, Sparkles } from "lucide-react";
import { getTranslations } from "next-intl/server";

/**
 * Decorative hero illustration, drawn in HTML/CSS (no image to download on slow connections): a lesson card with
 * the low-data and offline cues, and floating chips for what sets Yekkola apart. Hidden from screen readers; the
 * same points are made in text in the features section. Shows no figures, so it can't misstate anything.
 */
export async function HeroArt() {
  const t = await getTranslations("web.home.heroArt");

  return (
    <div aria-hidden className="relative mx-auto hidden aspect-square w-full max-w-md lg:block">
      {/* Soft glow behind the stack. */}
      <div className="absolute inset-8 rounded-full bg-linear-to-br from-indigo-300/50 via-amber-200/40 to-transparent blur-3xl dark:from-indigo-700/40 dark:via-amber-500/10" />

      {/* Lesson card */}
      <div className="absolute inset-x-6 top-16 -rotate-2 rounded-3xl border bg-card p-5 shadow-2xl shadow-indigo-950/15">
        <div className="relative aspect-video overflow-hidden rounded-2xl bg-linear-to-br from-indigo-800 to-indigo-950">
          <div className="absolute inset-0 pattern-lattice text-white opacity-10" />
          <div className="absolute inset-0 grid place-items-center">
            <span className="grid size-16 place-items-center rounded-full bg-white/15 ring-1 ring-white/30 backdrop-blur">
              <Headphones className="size-7 text-white" />
            </span>
          </div>
          {/* Audio waveform */}
          <div className="absolute inset-x-5 bottom-4 flex h-6 items-end gap-1">
            {[40, 70, 55, 90, 35, 65, 80, 45, 60, 85, 50, 30, 75, 55, 40, 70, 60, 45].map((h, i) => (
              <span
                key={i}
                className={i < 7 ? "flex-1 rounded-full bg-amber-300" : "flex-1 rounded-full bg-white/30"}
                style={{ height: `${h}%` }}
              />
            ))}
          </div>
        </div>
        <div className="mt-4 flex items-center justify-between gap-3">
          <div className="grid gap-1">
            <p className="font-bold">{t("lesson")}</p>
            <p className="text-sm text-muted-foreground">{t("lessonMeta")}</p>
          </div>
          <span className="inline-flex items-center gap-1.5 rounded-full bg-success/10 px-3 py-1 text-xs font-bold text-success">
            <Download className="size-3.5" />
            {t("downloaded")}
          </span>
        </div>
        <div className="mt-4 h-2 overflow-hidden rounded-full bg-muted">
          <div className="h-full w-2/5 rounded-full bg-primary" />
        </div>
      </div>

      {/* Floating chips */}
      <div className="absolute top-4 -left-2 flex -rotate-4 items-center gap-2 rounded-2xl border bg-card px-3.5 py-2.5 text-sm font-bold shadow-xl shadow-indigo-950/10">
        <span className="grid size-8 place-items-center rounded-xl bg-indigo-100 text-indigo-800 dark:bg-indigo-900 dark:text-indigo-100">
          <GraduationCap className="size-4" />
        </span>
        {t("verified")}
      </div>
      <div className="absolute -right-2 bottom-24 flex rotate-3 items-center gap-2 rounded-2xl border bg-card px-3.5 py-2.5 text-sm font-bold shadow-xl shadow-indigo-950/10">
        <span className="grid size-8 place-items-center rounded-xl bg-amber-300 text-indigo-800">
          <Smartphone className="size-4" />
        </span>
        {t("mobileMoney")}
      </div>
      <div className="absolute bottom-6 left-6 flex -rotate-2 items-center gap-2 rounded-2xl border bg-card px-3.5 py-2.5 text-sm font-bold shadow-xl shadow-indigo-950/10">
        <span className="grid size-8 place-items-center rounded-xl bg-success/15 text-success">
          <CheckCircle2 className="size-4" />
        </span>
        {t("quiz")}
        <Sparkles className="size-4 text-amber-500" />
      </div>
    </div>
  );
}
