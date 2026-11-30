"use client";

import { Button } from "@yekkola/ui/components/button";
import dynamic from "next/dynamic";
import { useSearchParams } from "next/navigation";
import { useTranslations } from "next-intl";

import { useSession } from "@/features/auth/hooks/use-session";
import { NotificationBell } from "@/features/notifications/notification-bell";
import { Link, usePathname } from "@/i18n/navigation";

import { AvatarButtonFace, avatarButtonClass } from "./avatar-button";

/** The dropdown (Radix) is only needed once signed in: keep it out of public pages' first load. */
const AccountMenu = dynamic(() => import("./account-menu"), {
  ssr: false,
  loading: () => (
    <span aria-hidden className={avatarButtonClass}>
      <AvatarButtonFace name={null} />
    </span>
  ),
});

/**
 * Header actions: "Sign in" for visitors. Signed in: Studio (professors), My courses, the bell, and an account
 * menu with every personal page and sign-out.
 */
export function AccountNav() {
  const t = useTranslations("web");
  const { user, isSignedIn, isSuspended, isLoading } = useSession();
  const pathname = usePathname();
  const query = useSearchParams().toString();

  if (isLoading) {
    return <span className="h-8 w-24" aria-hidden />;
  }

  if (!isSignedIn) {
    const here = query ? `${pathname}?${query}` : pathname;
    return (
      <Button asChild size="sm" className="rounded-full px-4">
        <Link href={pathname === "/login" ? "/login" : `/login?next=${encodeURIComponent(here)}`}>
          {t("nav.signIn")}
        </Link>
      </Button>
    );
  }

  const isProfessor = !isSuspended && Boolean(user?.roles.includes("professor"));

  return (
    <>
      {isProfessor ? (
        <Button asChild size="sm" variant="ghost" className="hidden lg:inline-flex">
          <Link href="/studio/courses">{t("nav.studio")}</Link>
        </Button>
      ) : null}
      {isSuspended ? null : (
        <Button asChild size="sm" variant="ghost" className="hidden sm:inline-flex">
          <Link href="/my-courses">{t("nav.myCourses")}</Link>
        </Button>
      )}
      <NotificationBell />
      <AccountMenu user={user} isSuspended={isSuspended} isProfessor={isProfessor} />
    </>
  );
}
