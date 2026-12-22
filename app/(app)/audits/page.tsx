import type { Metadata } from "next";
import { Suspense } from "react";
import { PageSkeleton } from "@/components/page-skeleton";
import { Card } from "@/components/ui/card";
import { requireUser } from "@/lib/auth";

export const metadata: Metadata = { title: "Audits" };

export default function AuditsPage() {
  return (
    <div className="space-y-6">
      <h1 className="text-xl font-semibold tracking-tight">Audits</h1>
      <Suspense fallback={<PageSkeleton />}>
        <AuditList />
      </Suspense>
    </div>
  );
}

async function AuditList() {
  await requireUser();

  return (
    <Card className="p-10 text-center text-sm text-muted">No audits yet.</Card>
  );
}
