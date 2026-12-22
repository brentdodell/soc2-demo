export function PageSkeleton() {
  return (
    <div className="space-y-4" aria-busy="true">
      <div className="h-40 animate-pulse rounded-lg bg-line/40" />
    </div>
  );
}
