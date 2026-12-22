# soc2-demo build design

Dec 22, 2026. Builds on `docs/soc2-demo technical design.md` (the TDD), which stays the source of truth for the data model, access rules, pages and server actions. This doc records how we build it today.

## Intent

Brent is a Rails developer who is new to Next.js, React, Supabase RLS and SOC 2. He's building this app to learn the stack and the shape of a real audit, and he needs to explain every part of it. Success means a working, good-looking app whose every layer he can walk through: schema, RLS, server components, server actions and validation. Speed matters, but understanding matters more.

## Goals

- The TDD's steps 1–5 working end to end against a local Supabase.
- A clean, consistent look from the first page, not an unstyled scaffold.
- Small PRs whose commits tell the story of what was built and why, each reviewable by a human in a few minutes.
- Screenshots of new views in every PR that changes UI.

## Non-goals

The TDD's out-of-scope list still applies: no file uploads to storage, no invitations, no report generation, and no criteria beyond CC6, CC7 and CC8.

## Anti-goals

- Code that Brent can't explain. Prefer the plain, idiomatic way over the clever one.
- RLS as the only line of defense. Server actions check auth themselves (TDD).
- Big-bang PRs.

## Constraints

- Time: about 2 hours of building. Stretch work is cut before understanding is.
- Next.js 16.5, React 19.3, Tailwind 4, Zod 4. Read `node_modules/next/dist/docs/` before relying on any Next.js API, because this version differs from older guides (AGENTS.md).
- Supabase runs locally via `npx supabase start` (Docker). No hosted project until the stretch deploy.

## Approaches considered

- **Local Supabase first, hosted at the end (picked).** Fast resets, no signup, and the same migrations push to a hosted project later.
- **Hosted Supabase from the start.** Live URL sooner, but slower iteration and messier resets while RLS is in flux.

## How it gets built

### Delivery: one PR per step

| PR | Contents |
|---|---|
| 1. Foundation | Local Supabase, server and browser Supabase clients, session refresh (Next 16's request interceptor), email and password login and logout, app shell, design tokens |
| 2. Schema and seed | One migration for the TDD's seven tables with constraints, and `seed.sql` with users, orgs, audits and controls |
| 3. RLS | Policies for every table, the `security definer` helper functions, immutability of test results, and a SQL script that proves who sees what |
| 4. Pages | `/audits`, `/audits/[id]`, `/audits/[id]/controls/[controlId]` as server components |
| 5. Server actions | `addEvidence` and `recordTestResult` with Zod, auth checks and forms on the control page |
| Stretch, in order | Route handler, hosted Supabase and Vercel deploy, `flag-missing-evidence` Edge Function, full design pass |

Brent works live during the session. Each PR stops at its marked spots for him to write, then he reviews it, any follow-up fixes land as new commits, and he merges before the next PR starts. Each PR branches from the freshly merged `main`, so nothing is stacked. His writing and reviewing come out of the same 2 hours, which is why the stretch list exists.

### Login

Email and password through Supabase Auth, which the TDD's "email login" allows. Magic links would mean a trip to the local mail catcher on every sign-in.

### Seed accounts (local only, shared password)

| User | Org | Role | Can see |
|---|---|---|---|
| `auditor@ledgerline.test` | Ledgerline CPAs (audit firm) | auditor | both audits (assigned to both) |
| `junior@ledgerline.test` | Ledgerline CPAs | auditor | the Acme audit only |
| `alice@acme.test` | Acme (client) | client_user | the Acme audit |
| `bob@globex.test` | Globex (client) | client_user | the Globex audit |

Two auditors with different assignments let us prove that auditors see only the audits they're assigned to, not every audit their firm runs.

### Database details beyond the TDD

- `evidence.file_url` is nullable, since uploads are out of scope.
- `audits` has a check constraint that `period_start <= period_end`, and that they are equal for `type_1`.
- Test results are made immutable in two ways: there are no update or delete policies, and `update` and `delete` are revoked from `authenticated`.
- What client users can write (a builder's call, not stated in the TDD): they insert evidence for their own org's audits and nothing else. Evidence is append-only, like test results: no update or delete policies, and those grants are revoked. If an auditor tested a control against a piece of evidence, that evidence must still exist unchanged later, or the test result loses its meaning. A correction is a new evidence row with a note. `organizations`, `memberships`, `audit_assignments`, `audits` and `controls` are read-only to every app user and come only from migrations and seed data.
- RLS helpers (such as "is the current user a member of org X" or "is the current user assigned to audit Y") are `security definer` functions in a private schema. This avoids policy recursion on `memberships`.

### Pages and data

Server components read through the server Supabase client, so RLS applies to each signed-in user. "Latest result" per control comes from the database (a view or `distinct on`), not from sorting in JavaScript.

### Design

Tailwind 4 with a small set of hand-built components (button, card, badge, table, form field). There's no component library, so there's nothing extra to learn or explain. The look is quiet and professional, in the spirit of an audit tool: a neutral palette, one accent colour, and result badges (pass, exception, untested).

### Who writes what

Claude writes boilerplate and scaffolding. Brent writes the parts with real decisions, each prepared as a marked spot with the trade-offs explained: at least one RLS policy, the server action auth checks, and the Zod rules.

### Verification

- RLS: a SQL script that switches to each seed user's JWT claims and counts the rows they see. Run with `psql`.
- UI: a Playwright script signs in as each seed user, captures screenshots for PRs, and confirms each page renders.
- `npm run lint` and `npm run build` pass before every PR.

### PR screenshots

Playwright captures them at 2x. They're committed to an orphan `pr-assets` branch and embedded in PR descriptions from there, so images stay out of the code diffs.

## Left to the builder

File layout under `app/` and `lib/`, component APIs, the exact seed controls (5–6 per audit from CC6, CC7 and CC8 with realistic titles), copy, and the exact colours.
