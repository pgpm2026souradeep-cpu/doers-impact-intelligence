-- Organisation-wide activity intake (Google Forms -> Apps Script -> Supabase)
-- Apply after supabase/schema.sql. Safe to re-run.

alter table public.profiles drop constraint if exists profiles_role_check;
alter table public.profiles add constraint profiles_role_check
  check (role in ('admin','management','coordinator','employee','field_staff','viewer'));

create table if not exists public.activities (
  id uuid primary key default gen_random_uuid(),
  organisation_id uuid not null references public.organisations(id) on delete cascade,
  project_id uuid references public.projects(id) on delete set null,
  initiative_id uuid references public.initiatives(id) on delete set null,
  project_code text,
  initiative_name text,
  reporting_scope text not null default 'Project activity',
  submitter_role text,
  submitter_department text,
  title text not null,
  activity_date date,
  reporting_period text,
  district text,
  location text,
  institution text,
  activity_type text not null default 'Other',
  activity_status text not null default 'Completed'
    check (activity_status in ('Planned','In progress','Completed','Cancelled')),
  summary text not null,
  key_learning text,
  challenges text,
  partner_names text[] not null default '{}',
  submitted_by uuid references auth.users(id) on delete set null,
  submitted_by_name text,
  submitted_by_email text,
  review_status text not null default 'Submitted'
    check (review_status in ('Submitted','Needs revision','Verified','Approved','Rejected')),
  reviewer_id uuid references auth.users(id) on delete set null,
  reviewed_at timestamptz,
  publication_clearance_claimed text,
  publication_clearance_contact text,
  evidence_notes text,
  publication_status text not null default 'Not requested'
    check (publication_status in ('Not requested','Pending','Approved','Rejected')),
  publication_approved_by uuid references auth.users(id) on delete set null,
  publication_approved_at timestamptz,
  source_system text not null default 'platform',
  external_response_id text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  unique (organisation_id, source_system, external_response_id)
);

alter table public.activities add column if not exists reporting_scope text not null default 'Project activity';
alter table public.activities add column if not exists submitter_role text;
alter table public.activities add column if not exists submitter_department text;
alter table public.activities add column if not exists publication_clearance_claimed text;
alter table public.activities add column if not exists publication_clearance_contact text;
alter table public.activities add column if not exists evidence_notes text;

create index if not exists activities_org_date_idx
  on public.activities (organisation_id, activity_date desc);
create index if not exists activities_project_idx
  on public.activities (project_id, activity_date desc);
create index if not exists activities_review_idx
  on public.activities (organisation_id, review_status, created_at desc);

create table if not exists public.activity_metrics (
  id uuid primary key default gen_random_uuid(),
  activity_id uuid not null references public.activities(id) on delete cascade,
  metric_name text not null,
  metric_type text not null default 'Output'
    check (metric_type in ('Output','Outcome')),
  target_value numeric,
  actual_value numeric,
  unit text not null,
  verification_note text,
  is_verified boolean not null default false,
  verified_by uuid references auth.users(id) on delete set null,
  verified_at timestamptz,
  created_at timestamptz not null default now()
);
create index if not exists activity_metrics_activity_idx
  on public.activity_metrics (activity_id);

create table if not exists public.activity_partners (
  id uuid primary key default gen_random_uuid(),
  activity_id uuid not null references public.activities(id) on delete cascade,
  partner_name text not null,
  created_at timestamptz not null default now(),
  unique (activity_id, partner_name)
);

-- Documents can now evidence either a project or a specific activity.
alter table public.documents alter column project_id drop not null;
alter table public.documents add column if not exists activity_id uuid references public.activities(id) on delete cascade;
alter table public.documents add column if not exists external_url text;
alter table public.documents add column if not exists publication_status text not null default 'Not requested'
  check (publication_status in ('Not requested','Pending','Approved','Rejected'));
alter table public.documents add column if not exists publication_approved_by uuid references auth.users(id) on delete set null;
alter table public.documents add column if not exists publication_approved_at timestamptz;
alter table public.documents alter column storage_path drop not null;
alter table public.documents drop constraint if exists documents_project_or_activity_check;
alter table public.documents add constraint documents_project_or_activity_check
  check (project_id is not null or activity_id is not null);

alter table public.activities enable row level security;
alter table public.activity_metrics enable row level security;
alter table public.activity_partners enable row level security;

drop policy if exists "org members read activities" on public.activities;
create policy "org members read activities" on public.activities
  for select using (organisation_id = public.current_organisation_id());

drop policy if exists "staff submit activities" on public.activities;
create policy "staff submit activities" on public.activities
  for insert with check (
    organisation_id = public.current_organisation_id()
    and public.current_user_role() in ('admin','management','coordinator','employee','field_staff')
  );

drop policy if exists "managers review activities" on public.activities;
create policy "managers review activities" on public.activities
  for update using (
    organisation_id = public.current_organisation_id()
    and public.current_user_role() in ('admin','management')
  ) with check (organisation_id = public.current_organisation_id());

drop policy if exists "org members read activity metrics" on public.activity_metrics;
create policy "org members read activity metrics" on public.activity_metrics
  for select using (
    exists (select 1 from public.activities a
      where a.id = activity_id and a.organisation_id = public.current_organisation_id())
  );

drop policy if exists "staff add activity metrics" on public.activity_metrics;
create policy "staff add activity metrics" on public.activity_metrics
  for insert with check (
    exists (select 1 from public.activities a
      where a.id = activity_id
        and a.organisation_id = public.current_organisation_id()
        and public.current_user_role() in ('admin','management','coordinator','employee','field_staff'))
  );

drop policy if exists "org members read activity partners" on public.activity_partners;
create policy "org members read activity partners" on public.activity_partners
  for select using (
    exists (select 1 from public.activities a
      where a.id = activity_id and a.organisation_id = public.current_organisation_id())
  );

drop policy if exists "staff add activity partners" on public.activity_partners;
create policy "staff add activity partners" on public.activity_partners
  for insert with check (
    exists (select 1 from public.activities a
      where a.id = activity_id
        and a.organisation_id = public.current_organisation_id()
        and public.current_user_role() in ('admin','management','coordinator','employee','field_staff'))
  );

-- Evidence links are visible to members of the same organisation.
drop policy if exists "org members read documents" on public.documents;
create policy "org members read documents" on public.documents
  for select using (organisation_id = public.current_organisation_id());

-- Only authenticated staff may register evidence against their organisation.
drop policy if exists "staff register documents" on public.documents;
create policy "staff register documents" on public.documents
  for insert with check (
    organisation_id = public.current_organisation_id()
    and public.current_user_role() in ('admin','management','coordinator','employee','field_staff')
  );

drop policy if exists "managers approve document publication" on public.documents;
create policy "managers approve document publication" on public.documents
  for update using (
    organisation_id = public.current_organisation_id()
    and public.current_user_role() in ('admin','management')
  ) with check (organisation_id = public.current_organisation_id());

-- Note: Google Apps Script calls a server-side Edge Function using a dedicated webhook secret.
-- Never put the Supabase service-role key in Apps Script, a Google Sheet, or frontend code.
