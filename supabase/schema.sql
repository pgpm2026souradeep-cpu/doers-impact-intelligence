-- Doers Impact Intelligence: Supabase schema (initial release)
create extension if not exists pgcrypto;

create table if not exists public.organisations (
 id uuid primary key default gen_random_uuid(),
 name text not null,
 slug text unique not null,
 created_at timestamptz not null default now()
);
create table if not exists public.profiles (
 id uuid primary key references auth.users(id) on delete cascade,
 organisation_id uuid references public.organisations(id) on delete set null,
 full_name text,
 role text not null default 'coordinator' check(role in ('admin','management','coordinator','viewer')),
 created_at timestamptz not null default now()
);
create table if not exists public.projects (
 id uuid primary key default gen_random_uuid(),
 organisation_id uuid not null references public.organisations(id) on delete cascade,
 code text not null,
 name text not null,
 programme text not null,
 location text,
 lead text,
 status text not null default 'Planning',
 start_date date,
 end_date date,
 budget numeric(14,2) not null default 0 check(budget>=0),
 spend numeric(14,2) not null default 0 check(spend>=0),
 beneficiaries integer not null default 0 check(beneficiaries>=0),
 progress integer not null default 0 check(progress between 0 and 100),
 description text,
 created_by uuid references auth.users(id),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 unique(organisation_id,code)
);
create table if not exists public.project_updates (
 id uuid primary key default gen_random_uuid(),
 organisation_id uuid not null references public.organisations(id) on delete cascade,
 project_id uuid not null references public.projects(id) on delete cascade,
 title text not null,
 reporting_date date not null default current_date,
 period text,
 type text not null default 'Activity' check(type in ('Activity','Output','Outcome','Challenge','Learning')),
 summary text not null,
 reach integer not null default 0 check(reach>=0),
 status text not null default 'Submitted' check(status in ('Draft','Submitted','Approved','Needs review')),
 submitted_by uuid references auth.users(id),
 reviewed_by uuid references auth.users(id),
 reviewed_at timestamptz,
 created_at timestamptz not null default now()
);
create table if not exists public.indicators (
 id uuid primary key default gen_random_uuid(),
 organisation_id uuid not null references public.organisations(id) on delete cascade,
 project_id uuid not null references public.projects(id) on delete cascade,
 name text not null,
 unit text not null,
 baseline numeric,
 target numeric not null default 0,
 actual numeric not null default 0,
 measurement_frequency text default 'Monthly',
 created_at timestamptz not null default now()
);
create table if not exists public.documents (
 id uuid primary key default gen_random_uuid(),
 organisation_id uuid not null references public.organisations(id) on delete cascade,
 project_id uuid not null references public.projects(id) on delete cascade,
 name text not null,
 storage_path text not null,
 mime_type text,
 size_bytes bigint,
 evidence_type text default 'Supporting evidence',
 uploaded_by uuid references auth.users(id),
 created_at timestamptz not null default now()
);
create table if not exists public.audit_logs (
 id uuid primary key default gen_random_uuid(),
 organisation_id uuid not null references public.organisations(id) on delete cascade,
 actor_id uuid references auth.users(id),
 action text not null,
 entity_type text not null,
 entity_id uuid,
 metadata jsonb not null default '{}'::jsonb,
 created_at timestamptz not null default now()
);

create or replace function public.current_organisation_id()
returns uuid language sql stable security definer set search_path=public
as $$ select organisation_id from public.profiles where id=auth.uid() $$;
create or replace function public.current_user_role()
returns text language sql stable security definer set search_path=public
as $$ select role from public.profiles where id=auth.uid() $$;

alter table public.organisations enable row level security;
alter table public.profiles enable row level security;
alter table public.projects enable row level security;
alter table public.project_updates enable row level security;
alter table public.indicators enable row level security;
alter table public.documents enable row level security;
alter table public.audit_logs enable row level security;

drop policy if exists "org members read organisation" on public.organisations;
create policy "org members read organisation" on public.organisations for select using(id=public.current_organisation_id());
drop policy if exists "users read profiles in own organisation" on public.profiles;
create policy "users read profiles in own organisation" on public.profiles for select using(id=auth.uid() or organisation_id=public.current_organisation_id());
drop policy if exists "org members read projects" on public.projects;
create policy "org members read projects" on public.projects for select using(organisation_id=public.current_organisation_id());
drop policy if exists "coordinators and managers create projects" on public.projects;
create policy "coordinators and managers create projects" on public.projects for insert with check(organisation_id=public.current_organisation_id() and created_by=auth.uid() and public.current_user_role() in ('admin','management','coordinator'));
drop policy if exists "managers update projects" on public.projects;
create policy "managers update projects" on public.projects for update using(organisation_id=public.current_organisation_id() and public.current_user_role() in ('admin','management')) with check(organisation_id=public.current_organisation_id());
drop policy if exists "org members read updates" on public.project_updates;
create policy "org members read updates" on public.project_updates for select using(organisation_id=public.current_organisation_id());
drop policy if exists "coordinators submit updates" on public.project_updates;
create policy "coordinators submit updates" on public.project_updates for insert with check(organisation_id=public.current_organisation_id() and submitted_by=auth.uid() and public.current_user_role() in ('admin','management','coordinator'));
drop policy if exists "managers review updates" on public.project_updates;
create policy "managers review updates" on public.project_updates for update using(organisation_id=public.current_organisation_id() and public.current_user_role() in ('admin','management')) with check(organisation_id=public.current_organisation_id());
drop policy if exists "org members read indicators" on public.indicators;
create policy "org members read indicators" on public.indicators for select using(organisation_id=public.current_organisation_id());
drop policy if exists "managers manage indicators" on public.indicators;
create policy "managers manage indicators" on public.indicators for all using(organisation_id=public.current_organisation_id() and public.current_user_role() in ('admin','management')) with check(organisation_id=public.current_organisation_id() and public.current_user_role() in ('admin','management'));
drop policy if exists "org members read documents" on public.documents;
create policy "org members read documents" on public.documents for select using(organisation_id=public.current_organisation_id());
drop policy if exists "coordinators upload documents" on public.documents;
create policy "coordinators upload documents" on public.documents for insert with check(organisation_id=public.current_organisation_id() and uploaded_by=auth.uid() and public.current_user_role() in ('admin','management','coordinator'));
drop policy if exists "managers read audit logs" on public.audit_logs;
create policy "managers read audit logs" on public.audit_logs for select using(organisation_id=public.current_organisation_id() and public.current_user_role() in ('admin','management'));

insert into storage.buckets(id,name,public) values('project-evidence','project-evidence',false) on conflict(id) do nothing;
drop policy if exists "upload own evidence folder" on storage.objects;
create policy "upload own evidence folder" on storage.objects for insert to authenticated with check(bucket_id='project-evidence' and (storage.foldername(name))[1]=auth.uid()::text);
drop policy if exists "read own evidence folder" on storage.objects;
create policy "read own evidence folder" on storage.objects for select to authenticated using(bucket_id='project-evidence' and (storage.foldername(name))[1]=auth.uid()::text);

-- Provisioning: create an organisation, then create a profile row for each invited auth.users.id.
-- Set organisation_id and role in public.profiles using the Supabase SQL editor as an administrator.
-- The application does not allow self-service organisation creation or role escalation.


create table if not exists public.initiatives (
 id uuid primary key default gen_random_uuid(),
 organisation_id uuid not null references public.organisations(id) on delete cascade,
 name text not null,
 created_by uuid references auth.users(id),
 created_at timestamptz not null default now(),
 unique(organisation_id,name)
);
alter table public.initiatives enable row level security;
drop policy if exists "org members read initiatives" on public.initiatives;
create policy "org members read initiatives" on public.initiatives for select using(organisation_id=public.current_organisation_id());
drop policy if exists "coordinators add initiatives" on public.initiatives;
create policy "coordinators add initiatives" on public.initiatives for insert with check(organisation_id=public.current_organisation_id() and created_by=auth.uid() and public.current_user_role() in ('admin','management','coordinator'));
drop policy if exists "managers update initiatives" on public.initiatives;
create policy "managers update initiatives" on public.initiatives for update using(organisation_id=public.current_organisation_id() and public.current_user_role() in ('admin','management')) with check(organisation_id=public.current_organisation_id());
