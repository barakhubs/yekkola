"use client";

import type { UserResource } from "@yekkola/api-client/model";
import {
  DropdownMenu,
  DropdownMenuContent,
  DropdownMenuGroup,
  DropdownMenuItem,
  DropdownMenuLabel,
  DropdownMenuSeparator,
  DropdownMenuTrigger,
} from "@yekkola/ui/components/dropdown-menu";
import { Award, BookOpen, Heart, LayoutDashboard, LogOut, Receipt, UserRound } from "lucide-react";
import { useTranslations } from "next-intl";

import { useSignOut } from "@/features/auth/components/account-states";
import { Link } from "@/i18n/navigation";

import { AvatarButtonFace, avatarButtonClass } from "./avatar-button";

interface AccountMenuProps {
  user: UserResource | null;
  isSuspended: boolean;
  isProfessor: boolean;
}

/**
 * Account dropdown: every personal page and sign-out. Loaded on demand by `AccountNav` (signed-in only), so
 * visitors on public pages don't download the menu code.
 */
export default function AccountMenu({ user, isSuspended, isProfessor }: AccountMenuProps) {
  const t = useTranslations("web");
  const signOut = useSignOut();

  return (
    <DropdownMenu>
      <DropdownMenuTrigger asChild>
        <button type="button" aria-label={t("nav.accountMenu")} className={avatarButtonClass}>
          <AvatarButtonFace name={user?.name} />
        </button>
      </DropdownMenuTrigger>
      <DropdownMenuContent align="end">
        {user?.name ? (
          <>
            <DropdownMenuLabel className="truncate font-bold">{user.name}</DropdownMenuLabel>
            <DropdownMenuSeparator />
          </>
        ) : null}
        {isSuspended ? null : (
          <DropdownMenuGroup>
            <DropdownMenuItem asChild>
              <Link href="/my-courses">
                <BookOpen aria-hidden />
                {t("nav.myCourses")}
              </Link>
            </DropdownMenuItem>
            <DropdownMenuItem asChild>
              <Link href="/my-certificates">
                <Award aria-hidden />
                {t("nav.certificates")}
              </Link>
            </DropdownMenuItem>
            <DropdownMenuItem asChild>
              <Link href="/wishlist">
                <Heart aria-hidden />
                {t("nav.wishlist")}
              </Link>
            </DropdownMenuItem>
            <DropdownMenuItem asChild>
              <Link href="/orders">
                <Receipt aria-hidden />
                {t("nav.orders")}
              </Link>
            </DropdownMenuItem>
            {isProfessor ? (
              <DropdownMenuItem asChild>
                <Link href="/studio/courses">
                  <LayoutDashboard aria-hidden />
                  {t("nav.studio")}
                </Link>
              </DropdownMenuItem>
            ) : null}
          </DropdownMenuGroup>
        )}
        <DropdownMenuItem asChild>
          <Link href="/account">
            <UserRound aria-hidden />
            {t("nav.account")}
          </Link>
        </DropdownMenuItem>
        <DropdownMenuSeparator />
        <DropdownMenuItem
          variant="destructive"
          disabled={signOut.isPending}
          onSelect={() => signOut.mutate()}
        >
          <LogOut aria-hidden />
          {t("auth.signOut")}
        </DropdownMenuItem>
      </DropdownMenuContent>
    </DropdownMenu>
  );
}
