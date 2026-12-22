import type { Metadata } from "next";
import { Logo } from "@/components/logo";
import { Card } from "@/components/ui/card";
import { LoginForm } from "./login-form";

export const metadata: Metadata = { title: "Sign in" };

const demoAccounts = [
  ["auditor@ledgerline.test", "Auditor, both audits"],
  ["junior@ledgerline.test", "Auditor, Acme only"],
  ["alice@acme.test", "Client, Acme"],
  ["bob@globex.test", "Client, Globex"],
];

export default function LoginPage() {
  return (
    <main className="flex min-h-full flex-1 items-center justify-center px-4 py-16">
      <div className="w-full max-w-sm space-y-8">
        <Logo />
        <Card className="p-6">
          <h1 className="mb-6 text-lg font-semibold text-ink">Sign in</h1>
          <LoginForm />
        </Card>
        <div className="text-xs text-muted">
          <p className="mb-2 font-medium text-ink-soft">
            Demo accounts (password <code className="font-mono">password123</code>)
          </p>
          <ul className="space-y-1">
            {demoAccounts.map(([email, who]) => (
              <li key={email} className="flex justify-between gap-4">
                <code className="font-mono">{email}</code>
                <span>{who}</span>
              </li>
            ))}
          </ul>
        </div>
      </div>
    </main>
  );
}
