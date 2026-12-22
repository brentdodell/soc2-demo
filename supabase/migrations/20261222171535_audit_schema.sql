-- The shape of a SOC 2 audit: an audit firm audits a client organization over
-- a period. Each audit has controls; clients attach evidence to controls, and
-- auditors record whether each control passed or had an exception.

create type public.org_kind as enum ('audit_firm', 'client');
create type public.member_role as enum ('auditor', 'client_user');
create type public.audit_type as enum ('type_1', 'type_2');
create type public.test_result as enum ('pass', 'exception');

create table public.organizations (
  id uuid primary key default gen_random_uuid(),
  name text not null,
  kind public.org_kind not null,
  created_at timestamptz not null default now()
);

create table public.memberships (
  user_id uuid not null references auth.users (id) on delete cascade,
  organization_id uuid not null references public.organizations (id) on delete cascade,
  role public.member_role not null,
  created_at timestamptz not null default now(),
  primary key (user_id, organization_id)
);

create table public.audits (
  id uuid primary key default gen_random_uuid(),
  client_org_id uuid not null references public.organizations (id),
  firm_org_id uuid not null references public.organizations (id),
  type public.audit_type not null,
  period_start date not null,
  period_end date not null,
  created_at timestamptz not null default now(),
  constraint audits_period_order check (period_start <= period_end),
  -- A Type I audit tests design at a single point in time; a Type II audit
  -- tests operating effectiveness over an observation period.
  constraint audits_type_1_single_date check (type <> 'type_1' or period_start = period_end),
  constraint audits_distinct_orgs check (client_org_id <> firm_org_id)
);

create table public.audit_assignments (
  user_id uuid not null references auth.users (id) on delete cascade,
  audit_id uuid not null references public.audits (id) on delete cascade,
  created_at timestamptz not null default now(),
  primary key (user_id, audit_id)
);

create table public.controls (
  id uuid primary key default gen_random_uuid(),
  audit_id uuid not null references public.audits (id) on delete cascade,
  code text not null,
  title text not null,
  description text not null default '',
  created_at timestamptz not null default now(),
  unique (audit_id, code)
);

create table public.evidence (
  id uuid primary key default gen_random_uuid(),
  control_id uuid not null references public.controls (id),
  uploaded_by uuid not null references auth.users (id),
  collected_on date not null,
  note text not null,
  -- Nullable for now: file uploads to storage are out of scope.
  file_url text,
  created_at timestamptz not null default now()
);

create table public.test_results (
  id uuid primary key default gen_random_uuid(),
  control_id uuid not null references public.controls (id),
  tested_by uuid not null references auth.users (id),
  result public.test_result not null,
  note text not null default '',
  tested_at timestamptz not null default now(),
  -- The server action enforces this too; the database is the backstop.
  constraint test_results_exception_needs_note
    check (result = 'pass' or length(btrim(note)) > 0)
);

-- Postgres doesn't index foreign keys on its own. Every RLS check and page
-- query joins along these, so index them all.
create index on public.memberships (organization_id);
create index on public.audits (client_org_id);
create index on public.audits (firm_org_id);
create index on public.audit_assignments (audit_id);
create index on public.controls (audit_id);
create index on public.evidence (control_id);
create index on public.evidence (uploaded_by);
create index on public.test_results (control_id, tested_at desc);
create index on public.test_results (tested_by);

-- One row per control with its evidence count and most recent result, so pages
-- get "latest result" from the database instead of sorting in JavaScript.
-- security_invoker makes the view run as the querying user, so RLS on the
-- underlying tables still applies. Without it, a view runs as its owner and
-- bypasses RLS.
create view public.control_status
with (security_invoker = true) as
select
  c.id as control_id,
  c.audit_id,
  (select count(*) from public.evidence e where e.control_id = c.id) as evidence_count,
  latest.result as latest_result,
  latest.tested_at as latest_tested_at
from public.controls c
left join lateral (
  select tr.result, tr.tested_at
  from public.test_results tr
  where tr.control_id = c.id
  order by tr.tested_at desc
  limit 1
) latest on true;

-- Row-level security is on from the first migration. With RLS enabled and no
-- policies, the API can read and write nothing, so no table is ever exposed
-- while its policies are being written.
alter table public.organizations enable row level security;
alter table public.memberships enable row level security;
alter table public.audits enable row level security;
alter table public.audit_assignments enable row level security;
alter table public.controls enable row level security;
alter table public.evidence enable row level security;
alter table public.test_results enable row level security;
