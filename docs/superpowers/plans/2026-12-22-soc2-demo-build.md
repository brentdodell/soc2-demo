# soc2-demo Build Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build the TDD's SOC 2 audit tracker (steps 1–5) against local Supabase, as five small PRs.

**Architecture:** Next.js App Router server components read through a per-request Supabase server client, so Postgres RLS scopes every query to the signed-in user. Mutations are server actions that validate with Zod and check authorization themselves before writing. RLS is the second line of defense. Authorization helpers live in Postgres as `security definer` functions in a `private` schema.

**Tech Stack:** Next.js 16.5 (App Router, `proxy.ts`), React 19.3, TypeScript, Tailwind 4, Zod 4, `@supabase/ssr`, Supabase CLI (local Docker), pgTAP via `supabase test db`, Vitest, Playwright.

**Spec:** `docs/superpowers/specs/2026-12-22-soc2-demo-build-design.md`, built on `docs/soc2-demo technical design.md`.

## Global Constraints

- Read `node_modules/next/dist/docs/` before using a Next.js API. In 16.5, `middleware.ts` is `proxy.ts`, page `params` is a `Promise`, and server actions refresh with `refresh()` from `next/cache`.
- RLS is enabled on every table in `public`, with no exceptions.
- `test_results` and `evidence` are append-only: no update or delete policies, and `revoke update, delete ... from authenticated`.
- `organizations`, `memberships`, `audit_assignments`, `audits` and `controls` are read-only to app users.
- Seed password for all local users: `password123`. Users: `auditor@ledgerline.test`, `junior@ledgerline.test`, `alice@acme.test`, `bob@globex.test`.
- There's no component library. Shared UI lives in `components/ui/`.
- Every PR passes `npm run lint` and `npm run build` before opening. A PR with UI changes includes screenshots from the `pr-assets` branch.
- Commits are small, with messages that explain why. Each PR branches from the current `origin/main`.

## Review Focus

- A user who isn't signed in hits `/audits/...` directly: they should be redirected to `/login`, never shown an empty page or an error. (Task 1 test)
- A client user opens another org's audit or control URL by id: they should get a 404, not someone else's data. (Task 4 test)
- `collected_on` exactly on `period_start` or `period_end` should be accepted, because the period is inclusive. (Task 5 test)
- An exception with a whitespace-only note should be rejected like an empty note. (Task 5 test)
- A control with evidence but no test result yet should show "Untested", not a blank or a crash. (Task 4 test)

---

### Task 1 (PR 1): Foundation: Supabase clients, session refresh, login and app shell

**Files:**
- Create: `lib/supabase/server.ts`, `lib/supabase/client.ts`, `proxy.ts`, `app/login/page.tsx`, `app/login/actions.ts`, `app/(app)/layout.tsx`, `components/ui/{button,card,badge,field}.tsx`, `.env.example`, `playwright.config.ts`, `e2e/auth.spec.ts`, `scripts/screenshots.ts`
- Modify: `app/layout.tsx`, `app/globals.css`, `app/page.tsx` (redirect to `/audits`), `package.json` (scripts)

**Interfaces:**
- Produces: `createClient(): Promise<SupabaseClient>` in `lib/supabase/server.ts` (cookie-backed, for server components, actions and route handlers). `requireUser(): Promise<User>` in `lib/auth.ts`, which redirects to `/login` when there's no user. Server actions `signIn(prev, formData)` and `signOut()`. UI primitives `Button`, `Card`, `Badge` (`tone: 'pass' | 'exception' | 'untested' | 'neutral'`) and `Field`.

- [ ] **Step 1:** Run `npx supabase start`, then write `.env.local` from `npx supabase status -o env` with `NEXT_PUBLIC_SUPABASE_URL` and `NEXT_PUBLIC_SUPABASE_PUBLISHABLE_KEY`. Commit `.env.example` with the variable names only.
- [ ] **Step 2: Write the failing e2e test** in `e2e/auth.spec.ts`: `unauthenticated visit to /audits redirects to /login`, and `sign in with wrong password shows "Invalid email or password"`.
- [ ] **Step 3:** Run `npx playwright test e2e/auth.spec.ts --trace off`. Expected: FAIL.
- [ ] **Step 4:** Implement the Supabase clients per `@supabase/ssr`. `proxy.ts` refreshes the session cookie and redirects to `/login` when there's no user and the path isn't `/login`. The matcher excludes `_next/static`, `_next/image` and favicon.
- [ ] **Step 5:** Build the login page, `signIn` and `signOut` actions, and the `(app)` layout with a header showing the user's email, org name and a sign-out button. Add design tokens in `globals.css` (`@theme`): neutral slate, one indigo accent, and pass, exception and untested colours.
- [ ] **Step 6:** Rerun the e2e tests. Expected: PASS. Then run `npm run lint && npm run build`.
- [ ] **Step 7:** Commit in story order (clients and proxy → login → shell and design tokens → e2e harness), push the branch, capture login and shell screenshots, and open PR 1.

### Task 2 (PR 2): Schema and seed

**Files:**
- Create: `supabase/migrations/<ts>_audit_schema.sql`, `supabase/seed.sql`

**Interfaces:**
- Produces: tables `organizations`, `memberships`, `audit_assignments`, `audits`, `controls`, `evidence` and `test_results` with the TDD's columns. Enums `org_kind`, `member_role`, `audit_type`, `test_result`. View `control_status (control_id, audit_id, evidence_count, latest_result, latest_tested_at)` built with `security_invoker = true` so RLS still applies.

- [ ] **Step 1:** Write the migration with foreign keys, `not null`s, indexes on every foreign key, `check (period_start <= period_end)`, `check (type <> 'type_1' or period_start = period_end)`, `unique (audit_id, code)` on controls, and `check (result = 'pass' or length(btrim(note)) > 0)` on test_results.
- [ ] **Step 2:** Write the seed: the 4 auth users (`auth.users` and `auth.identities`), Ledgerline CPAs (audit_firm), Acme and Globex (clients), one Type II audit each (2026-01-01 to 2026-06-30), and 6 controls each from CC6.1, CC6.2, CC6.3, CC7.2, CC8.1 and CC7.3. Assign `auditor@` to both audits and `junior@` to Acme only. Add a few evidence rows and test results so the pages have states to show.
- [ ] **Step 3:** Run `npx supabase db reset`. Expected: completes with no errors, and `select count(*) from controls` returns 12.
- [ ] **Step 4:** Commit (schema → constraints and the view → seed) and open PR 2.

### Task 3 (PR 3): Row-level security

**Files:**
- Create: `supabase/migrations/<ts>_rls.sql`, `supabase/tests/rls.test.sql`

**Interfaces:**
- Produces: `private.is_org_member(org uuid) returns boolean`, `private.is_assigned(audit uuid) returns boolean`, `private.can_view_audit(audit uuid) returns boolean` (client member of `client_org_id` OR assigned auditor), and `private.audit_id_for_control(control uuid) returns uuid`. All are `security definer`, `stable` and `set search_path = ''`.

- [ ] **Step 1: Write the failing pgTAP test** `rls.test.sql`, using `set local role authenticated` and `set local request.jwt.claims` for each seed user. Assert that alice sees 1 audit and 6 controls, bob sees 1 audit, auditor sees 2, and junior sees 1. Alice can't insert into test_results. Alice's evidence insert on a Globex control fails. Updating and deleting test_results and evidence affect 0 rows or error.
- [ ] **Step 2:** Run `npx supabase test db`. Expected: FAIL (RLS not enabled).
- [ ] **Step 3:** Enable RLS on all 7 tables. Add the helpers. Add select policies through `private.can_view_audit`, evidence insert for client members of the audit's client org with `uploaded_by = auth.uid()`, and test_results insert for assigned auditors with `tested_by = auth.uid()`. Revoke update and delete on evidence and test_results. Brent writes the evidence insert policy.
- [ ] **Step 4:** Run `npx supabase db reset && npx supabase test db`. Expected: PASS.
- [ ] **Step 5:** Commit (helpers → read policies → write policies and revokes → tests) and open PR 3.

### Task 4 (PR 4): Pages

**Files:**
- Create: `app/(app)/audits/page.tsx`, `app/(app)/audits/[id]/page.tsx`, `app/(app)/audits/[id]/controls/[controlId]/page.tsx`, `lib/queries.ts`, `components/result-badge.tsx`, `e2e/pages.spec.ts`

**Interfaces:**
- Consumes: `createClient`, `requireUser`, `Badge`, the `control_status` view.
- Produces: `getAudits()`, `getAudit(id)`, `getControlsWithStatus(auditId)`, `getControl(controlId)` returning `{ control, evidence[], results[] }`, all in `lib/queries.ts`. `getAudit` and `getControl` call `notFound()` when RLS returns no row.

- [ ] **Step 1: Write the failing e2e tests:** alice sees "Acme" and not "Globex" on `/audits`. Alice visiting bob's audit URL gets a 404. The CC7.3 row (evidence, no result) shows "Untested". The control page lists evidence and test history newest first.
- [ ] **Step 2:** Run them. Expected: FAIL.
- [ ] **Step 3:** Implement the queries and pages: an audit list (client, firm, type, period, progress), an audit page with a controls table (code, title, evidence count, latest result badge), and a control page with an evidence list and test history.
- [ ] **Step 4:** Run the tests, lint and build. Expected: PASS.
- [ ] **Step 5:** Commit (queries → list → audit → control), capture screenshots as alice and as an auditor, and open PR 4.

### Task 5 (PR 5): Server actions

**Files:**
- Create: `lib/validation.ts`, `lib/validation.test.ts`, `app/(app)/audits/[id]/controls/[controlId]/actions.ts`, `.../evidence-form.tsx`, `.../test-result-form.tsx`, `e2e/actions.spec.ts`
- Modify: `package.json` (add `vitest`, script `test`), the control page

**Interfaces:**
- Produces: `evidenceSchema` (`controlId` uuid, `collectedOn` ISO date, `note` 1–2000 chars trimmed). `testResultSchema` (`controlId` uuid, `result` enum, `note` trimmed, required when `result === 'exception'`). `isWithinPeriod(date: string, start: string, end: string): boolean` (inclusive). Actions `addEvidence(prev: ActionState, formData: FormData): Promise<ActionState>` and `recordTestResult(...)` with the same shape, where `type ActionState = { ok: boolean; message?: string; fieldErrors?: Record<string, string[]> }`.

- [ ] **Step 1: Write the failing Vitest tests:** `isWithinPeriod` true on both boundaries and false a day outside. `testResultSchema` rejects an exception with note `"   "` and accepts a pass with no note. `evidenceSchema` rejects a non-ISO date.
- [ ] **Step 2:** Run `npx vitest run`. Expected: FAIL.
- [ ] **Step 3:** Brent writes the Zod rules and `isWithinPeriod`. Then run the tests. Expected: PASS.
- [ ] **Step 4:** Implement the actions. Each one calls `requireUser`, parses with its schema, checks role and authorization against the database (Brent writes `addEvidence`'s checks), inserts, and calls `refresh()`. Build the client forms with `useActionState`, showing field errors and a pending state. Forms render only for the role allowed to use them.
- [ ] **Step 5: Write and run e2e tests:** alice adds evidence and it appears. Alice entering a date outside the period sees an error. The auditor records an exception without a note and sees an error, then records a pass and the badge updates.
- [ ] **Step 6:** Run lint and build, commit (validation → evidence action and form → test result action and form), capture screenshots, and open PR 5.

### Stretch (each its own PR, in order, only if time allows)

1. `app/api/audits/[id]/controls/route.ts`: `GET` returns `getControlsWithStatus` as JSON, with 401 when not signed in and 404 when not visible.
2. Hosted Supabase project, `npx supabase db push`, and a Vercel deploy with env vars.
3. `supabase/functions/flag-missing-evidence`: controls with no evidence whose `collected_on` falls within the period.
4. Full design pass.
