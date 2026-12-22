-- Local demo data. Every user's password is "password123".
--
--   auditor@ledgerline.test  Ledgerline CPAs  auditor      assigned to both audits
--   junior@ledgerline.test   Ledgerline CPAs  auditor      assigned to Acme only
--   alice@acme.test          Acme             client_user
--   bob@globex.test          Globex           client_user
--
-- IDs are fixed so tests and examples can refer to them.

-- Users ----------------------------------------------------------------------

insert into auth.users (
  instance_id, id, aud, role, email, encrypted_password, email_confirmed_at,
  raw_app_meta_data, raw_user_meta_data, created_at, updated_at,
  confirmation_token, email_change, email_change_token_new, recovery_token
)
select
  '00000000-0000-0000-0000-000000000000', u.id, 'authenticated', 'authenticated',
  u.email, extensions.crypt('password123', extensions.gen_salt('bf')), now(),
  '{"provider":"email","providers":["email"]}', '{}', now(), now(),
  '', '', '', ''
from (values
  ('a0000000-0000-0000-0000-000000000001'::uuid, 'auditor@ledgerline.test'),
  ('a0000000-0000-0000-0000-000000000002'::uuid, 'junior@ledgerline.test'),
  ('c0000000-0000-0000-0000-00000000000a'::uuid, 'alice@acme.test'),
  ('c0000000-0000-0000-0000-00000000000b'::uuid, 'bob@globex.test')
) as u (id, email);

insert into auth.identities (
  id, user_id, provider_id, identity_data, provider, last_sign_in_at, created_at, updated_at
)
select
  gen_random_uuid(), u.id, u.id::text,
  jsonb_build_object('sub', u.id::text, 'email', u.email, 'email_verified', true),
  'email', now(), now(), now()
from auth.users u;

-- Organizations and people ---------------------------------------------------

insert into public.organizations (id, name, kind) values
  ('0f000000-0000-0000-0000-000000000001', 'Ledgerline CPAs', 'audit_firm'),
  ('0c000000-0000-0000-0000-00000000000a', 'Acme', 'client'),
  ('0c000000-0000-0000-0000-00000000000b', 'Globex', 'client');

insert into public.memberships (user_id, organization_id, role) values
  ('a0000000-0000-0000-0000-000000000001', '0f000000-0000-0000-0000-000000000001', 'auditor'),
  ('a0000000-0000-0000-0000-000000000002', '0f000000-0000-0000-0000-000000000001', 'auditor'),
  ('c0000000-0000-0000-0000-00000000000a', '0c000000-0000-0000-0000-00000000000a', 'client_user'),
  ('c0000000-0000-0000-0000-00000000000b', '0c000000-0000-0000-0000-00000000000b', 'client_user');

-- Audits: one Type II per client, observation period Jan 1 to Jun 30, 2026 ----

insert into public.audits (id, client_org_id, firm_org_id, type, period_start, period_end) values
  ('ad000000-0000-0000-0000-00000000000a', '0c000000-0000-0000-0000-00000000000a',
   '0f000000-0000-0000-0000-000000000001', 'type_2', '2026-01-01', '2026-06-30'),
  ('ad000000-0000-0000-0000-00000000000b', '0c000000-0000-0000-0000-00000000000b',
   '0f000000-0000-0000-0000-000000000001', 'type_2', '2026-01-01', '2026-06-30');

insert into public.audit_assignments (user_id, audit_id) values
  ('a0000000-0000-0000-0000-000000000001', 'ad000000-0000-0000-0000-00000000000a'),
  ('a0000000-0000-0000-0000-000000000001', 'ad000000-0000-0000-0000-00000000000b'),
  ('a0000000-0000-0000-0000-000000000002', 'ad000000-0000-0000-0000-00000000000a');

-- Controls: the same six Security criteria controls on each audit ------------
-- Control IDs end in the audit letter (a or b) and the control's position.

insert into public.controls (id, audit_id, code, title, description)
select
  ('c1000000-0000-0000-0000-0000000000' || a.letter || c.pos)::uuid,
  a.id, c.code, c.title, c.description
from (values
  ('ad000000-0000-0000-0000-00000000000a'::uuid, 'a'),
  ('ad000000-0000-0000-0000-00000000000b'::uuid, 'b')
) as a (id, letter)
cross join (values
  ('1', 'CC6.1', 'Production access requires SSO with MFA',
   'Access to production infrastructure and customer data goes through the identity provider, with multi-factor authentication enforced.'),
  ('2', 'CC6.2', 'New access is approved before it is granted',
   'Requests for access to in-scope systems are approved by the requester''s manager and the system owner before provisioning.'),
  ('3', 'CC6.3', 'Access is removed within one business day of termination',
   'When someone leaves, their access to in-scope systems is revoked within one business day.'),
  ('4', 'CC7.2', 'Security events are logged and alerts are triaged',
   'Infrastructure and application logs feed a monitoring system, and security alerts are triaged by on-call within the defined SLA.'),
  ('5', 'CC7.3', 'Security incidents are evaluated and resolved',
   'Suspected incidents are logged, assessed for impact, resolved and reviewed after the fact.'),
  ('6', 'CC8.1', 'Production changes are reviewed before deploy',
   'Every change to production code or infrastructure is peer reviewed and passes CI before it is deployed.')
) as c (pos, code, title, description);

-- Evidence and test results ---------------------------------------------------
-- Acme shows every state: passed, exception, evidence awaiting a test (CC7.3),
-- and no evidence at all (CC7.2). Globex is earlier in its audit.

insert into public.evidence (control_id, uploaded_by, collected_on, note) values
  ('c1000000-0000-0000-0000-0000000000a1', 'c0000000-0000-0000-0000-00000000000a', '2026-02-03',
   'Okta policy export showing MFA required for the AWS and database apps.'),
  ('c1000000-0000-0000-0000-0000000000a2', 'c0000000-0000-0000-0000-00000000000a', '2026-03-14',
   'Sample of 25 access requests from Jira with manager and owner approvals.'),
  ('c1000000-0000-0000-0000-0000000000a3', 'c0000000-0000-0000-0000-00000000000a', '2026-04-02',
   'HR termination list for Q1 matched against Okta deactivation timestamps.'),
  ('c1000000-0000-0000-0000-0000000000a5', 'c0000000-0000-0000-0000-00000000000a', '2026-05-20',
   'Incident log for the period, with post-incident reviews for INC-112 and INC-118.'),
  ('c1000000-0000-0000-0000-0000000000a6', 'c0000000-0000-0000-0000-00000000000a', '2026-02-10',
   'GitHub branch protection settings requiring one approving review and passing checks.'),
  ('c1000000-0000-0000-0000-0000000000a6', 'c0000000-0000-0000-0000-00000000000a', '2026-06-12',
   'Sample of 40 merged pull requests to main, each with an approval before merge.'),
  ('c1000000-0000-0000-0000-0000000000b1', 'c0000000-0000-0000-0000-00000000000b', '2026-01-22',
   'Google Workspace admin export showing 2-step verification enforced.'),
  ('c1000000-0000-0000-0000-0000000000b6', 'c0000000-0000-0000-0000-00000000000b', '2026-03-09',
   'Change tickets for the March release with CAB approvals.');

insert into public.test_results (control_id, tested_by, result, note, tested_at) values
  ('c1000000-0000-0000-0000-0000000000a1', 'a0000000-0000-0000-0000-000000000001', 'pass',
   'Inspected the Okta policy and confirmed MFA on a sample of 10 production logins.', '2026-07-08 15:00+00'),
  ('c1000000-0000-0000-0000-0000000000a2', 'a0000000-0000-0000-0000-000000000002', 'pass',
   'All 25 sampled requests had both approvals before access was granted.', '2026-07-09 14:30+00'),
  ('c1000000-0000-0000-0000-0000000000a3', 'a0000000-0000-0000-0000-000000000001', 'exception',
   '1 of 12 sampled terminations kept GitHub access for 4 business days. Management says GitHub was not yet connected to Okta.', '2026-07-10 16:45+00'),
  ('c1000000-0000-0000-0000-0000000000a6', 'a0000000-0000-0000-0000-000000000001', 'exception',
   '2 of 40 sampled PRs were merged by an admin bypassing review.', '2026-07-11 13:00+00'),
  ('c1000000-0000-0000-0000-0000000000a6', 'a0000000-0000-0000-0000-000000000001', 'pass',
   'Retested after management showed both bypasses were approved emergency fixes with a retroactive review. Exception withdrawn.', '2026-07-14 10:15+00'),
  ('c1000000-0000-0000-0000-0000000000b1', 'a0000000-0000-0000-0000-000000000001', 'pass',
   'Confirmed 2SV enforcement for all users in the production OU.', '2026-07-15 11:00+00');
