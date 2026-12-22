import { useId, type InputHTMLAttributes } from "react";

export function Field({
  label,
  error,
  ...props
}: InputHTMLAttributes<HTMLInputElement> & { label: string; error?: string }) {
  const id = useId();
  return (
    <div className="space-y-1.5">
      <label htmlFor={id} className="block text-sm font-medium text-ink-soft">
        {label}
      </label>
      <input
        id={id}
        aria-invalid={error ? true : undefined}
        className="block h-9 w-full rounded-md border border-line bg-surface px-3 text-sm text-ink shadow-xs placeholder:text-muted focus:border-accent focus:outline-none focus:ring-2 focus:ring-accent/20 aria-invalid:border-exception"
        {...props}
      />
      {error && <p className="text-xs text-exception">{error}</p>}
    </div>
  );
}
