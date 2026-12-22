import Link from "next/link";
import { Suspense } from "react";
import { Logo } from "@/components/logo";
import { UserMenu } from "./user-menu";

// The shell (header and frame) is static and prerendered. Anything that reads
// the session streams in behind a Suspense boundary, which is how Cache
// Components keeps request-time work out of the static shell. Pages put their
// own boundary around their data: on a client navigation only the part below
// this layout re-renders, so a boundary up here wouldn't cover it.
export default function AppLayout({ children }: LayoutProps<"/">) {
  return (
    <div className="flex min-h-full flex-1 flex-col">
      <header className="border-b border-line bg-surface">
        <div className="mx-auto flex h-14 max-w-5xl items-center justify-between px-4 sm:px-6">
          <Link href="/audits" aria-label="Ledgerline home">
            <Logo />
          </Link>
          <Suspense fallback={<div className="h-5 w-40 animate-pulse rounded bg-canvas" />}>
            <UserMenu />
          </Suspense>
        </div>
      </header>
      <main className="mx-auto w-full max-w-5xl flex-1 px-4 py-8 sm:px-6">
        {children}
      </main>
    </div>
  );
}
