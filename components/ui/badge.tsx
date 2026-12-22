import type { ReactNode } from "react";

export type BadgeTone = "pass" | "exception" | "untested" | "neutral";

const tones: Record<BadgeTone, string> = {
  pass: "bg-pass-soft text-pass ring-pass/20",
  exception: "bg-exception-soft text-exception ring-exception/20",
  untested: "bg-untested-soft text-untested ring-untested/20",
  neutral: "bg-accent-soft text-accent-strong ring-accent/20",
};

export function Badge({ tone, children }: { tone: BadgeTone; children: ReactNode }) {
  return (
    <span
      className={`inline-flex items-center rounded-full px-2 py-0.5 text-xs font-medium ring-1 ring-inset ${tones[tone]}`}
    >
      {children}
    </span>
  );
}
