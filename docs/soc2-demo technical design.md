# soc2-demo technical design

Dec 22, 2026 · @Brent

## Goal

A small SOC 2 audit tracker that teaches the Next.js, Supabase and Vercel stack to Ruby on Rails developers. It also teaches the shape of a real audit. An audit firm runs audits for client companies. Clients upload evidence for each control, and auditors record whether each control passed or had an exception.

## Stack

- **Next.js App Router** with TypeScript and Tailwind
- **Supabase** for Postgres, email login, row-level security and one Edge Function
- **Zod** for input validation
- **Vercel** for hosting

## Rails to Next.js map

| Rails | soc2-demo |
| --- | --- |
| `rails new` | `create-next-app` |
| `routes.rb` and controllers | folders under `app/`, server components, route handlers |
| `form_with` plus a `create` action | a form calling a server action |
| `before_action :authenticate` | an auth check inside each server action, plus RLS |
| strong params and validations | Zod schemas plus database constraints |
| migrations | `supabase migration new` SQL files |
| ActiveRecord | the Supabase client |
| Sidekiq job | Supabase Edge Function |
| `application.html.erb` | `app/layout.tsx` |

## Data model

- **organizations:** id, name, kind (`audit_firm` or `client`)
- **memberships:** user\_id, organization\_id, role (`auditor` or `client_user`)
- **audit\_assignments:** auditor user\_id, audit\_id. Says which auditors work which audit.
- **audits:** id, client\_org\_id, firm\_org\_id, type (`type_1` or `type_2`), period\_start, period\_end. A Type I audit uses one date, so period\_start equals period\_end.
- **controls:** id, audit\_id, code (like CC6.1 or CC8.1), title, description
- **evidence:** id, control\_id, uploaded\_by, collected\_on, note, file\_url
- **test\_results:** id, control\_id, tested\_by, result (`pass` or `exception`), note, tested\_at

Seed one audit firm, two clients, one Type II audit per client, and five or six controls each, drawn from the Security criteria (CC6 access, CC7 operations, CC8 change management).

## Access rules (RLS)

RLS is on for every table, with no exceptions.

- **Client users** read and write only rows for audits of their own organization. They can add evidence but never test results.
- **Auditors** read only audits they’re assigned to, and are the only ones who can insert test results.
- **Nobody** can update or delete a test result once it’s recorded, so the audit trail holds.

Prove it by signing in as one client, the other client and an auditor, and checking what each sees.

## Pages

- `/audits`: the audits you can see
- `/audits/[id]`: the audit’s controls, with evidence count and latest result
- `/audits/[id]/controls/[controlId]`: evidence list, test history and the forms

All three are server components that read through the Supabase server client.

## Server actions

- **addEvidence:** client users only. Validates with Zod, checks the user belongs to the audit’s client org, and rejects a collected\_on date outside the audit period.
- **recordTestResult:** auditors only. Validates with Zod, checks the auditor is assigned, and requires a note for an exception.

Each action checks auth itself, because a server action is a public endpoint. RLS is the second line of defense, not the only one.

## Route handler and Edge Function

- **GET `/api/audits/[id]/controls`:** an audit’s controls and latest results as JSON, under the same RLS.
- **flag-missing-evidence:** an Edge Function that lists controls with no evidence dated inside the observation period.

## Out of scope

File uploads to storage, invitations, styling polish, the other four criteria categories, and generating a SOC 2 report.

## Plan

1. Supabase project and email login
2. Migration and seed data
3. RLS policies
4. Pages
5. Server actions
6. Deploy to Vercel
7. Route handler
8. Edge Function
