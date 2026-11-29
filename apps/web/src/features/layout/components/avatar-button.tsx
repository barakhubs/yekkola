import { UserRound } from "lucide-react";

/** The round avatar that opens the account menu (also its loading placeholder, so nothing shifts). */
export const avatarButtonClass =
  "grid size-9 place-items-center rounded-full bg-indigo-100 text-sm font-extrabold text-indigo-800 ring-offset-background transition-shadow outline-none hover:ring-2 hover:ring-indigo-200 focus-visible:ring-2 focus-visible:ring-ring focus-visible:ring-offset-2 dark:bg-indigo-900 dark:text-indigo-100";

/** Up to two initials ("Amani Kalala" → "AK"); null when there's no name yet. */
export function initials(name: string | null | undefined): string | null {
  const parts = (name ?? "").trim().split(/\s+/).filter(Boolean);
  if (parts.length === 0) {
    return null;
  }
  const first = parts[0] ?? "";
  const last = parts.length > 1 ? (parts[parts.length - 1] ?? "") : "";

  return (first.charAt(0) + last.charAt(0)).toUpperCase();
}

/** Initials, or a person icon when the account has no name yet. */
export function AvatarButtonFace({ name }: { name: string | null | undefined }) {
  return <>{initials(name) ?? <UserRound aria-hidden className="size-4" />}</>;
}
