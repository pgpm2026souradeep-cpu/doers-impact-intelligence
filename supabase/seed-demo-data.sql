-- Doers Impact Intelligence: illustrative starter records
-- IMPORTANT: These are fictional demonstration records, not verified Doers NGO results.
-- Replace or delete them before using the system for official reporting.
-- Safe to re-run: initiatives/projects are upserted; updates/indicators are inserted only when absent.

begin;

do $$
declare
  v_org uuid := 'a227c19e-0459-421f-984b-76cd4aa69880';
  v_user uuid := '909c68e8-477e-4a83-b397-3f6bf2a101e3';
begin
  if not exists (select 1 from public.organisations where id = v_org) then
    raise exception 'Doers NGO organisation ID was not found. No seed data inserted.';
  end if;
  if not exists (select 1 from public.profiles where id = v_user and organisation_id = v_org and role = 'admin') then
    raise exception 'Expected administrator profile was not found. No seed data inserted.';
  end if;

  insert into public.initiatives (organisation_id, name, created_by)
  values
    (v_org, 'CLAP', v_user),
    (v_org, 'STEP', v_user),
    (v_org, 'Road Safety', v_user),
    (v_org, 'Climate Action', v_user),
    (v_org, 'Disaster Risk Reduction', v_user),
    (v_org, 'Humanitarian Response', v_user),
    (v_org, 'Youth Development', v_user)
  on conflict (organisation_id, name) do nothing;

  insert into public.projects
    (organisation_id, code, name, programme, location, lead, status,
     budget, spend, beneficiaries, progress, description, created_by)
  values
    (v_org, 'CLAP-026', 'Climate Literacy and Action Programme',
     'CLAP', 'Shimla, Himachal Pradesh', 'Programme Team', 'Active',
     1850000, 720000, 1260, 58,
     '[DEMONSTRATION DATA] Illustrative record for testing climate literacy, youth preparedness and institutional resilience reporting.',
     v_user),
    (v_org, 'DRR-014', 'Community Disaster Preparedness',
     'Disaster Risk Reduction', 'Kangra, Himachal Pradesh', 'Field Team North', 'Active',
     1250000, 410000, 840, 42,
     '[DEMONSTRATION DATA] Illustrative record for testing community risk awareness and preparedness reporting.',
     v_user),
    (v_org, 'HUM-009', 'Humanitarian Response and Recovery',
     'Humanitarian Response', 'Himachal Pradesh', 'Response Unit', 'On track',
     2800000, 1960000, 2150, 76,
     '[DEMONSTRATION DATA] Illustrative record for testing response and recovery reporting.',
     v_user),
    (v_org, 'STEP-021', 'Student Training and Engagement Programme',
     'STEP', 'Shimla, Himachal Pradesh', 'Education Team', 'Planning',
     950000, 95000, 320, 18,
     '[DEMONSTRATION DATA] Illustrative record for testing student training and engagement reporting.',
     v_user)
  on conflict (organisation_id, code) do update set
    name = excluded.name,
    programme = excluded.programme,
    location = excluded.location,
    lead = excluded.lead,
    status = excluded.status,
    budget = excluded.budget,
    spend = excluded.spend,
    beneficiaries = excluded.beneficiaries,
    progress = excluded.progress,
    description = excluded.description,
    updated_at = now();

  insert into public.project_updates
    (organisation_id, project_id, title, reporting_date, period, type, summary, reach, status, submitted_by)
  select v_org, p.id, x.title, x.reporting_date::date, x.period, x.type, x.summary, x.reach, x.status, v_user
  from (values
    ('CLAP-026', 'College climate risk workshops completed', date '2026-11-20', 'November 2026', 'Output',
     '[DEMONSTRATION DATA] Illustrative update: three campus workshops recorded; attendance sheets and photographs are not attached.', 186, 'Submitted'),
    ('DRR-014', 'Village preparedness mapping', date '2026-11-18', 'November 2026', 'Activity',
     '[DEMONSTRATION DATA] Illustrative update: initial hazard and resource mapping recorded in four communities.', 94, 'Approved'),
    ('HUM-009', 'Household recovery follow-up', date '2026-10-25', 'October 2026', 'Outcome',
     '[DEMONSTRATION DATA] Illustrative update: follow-up visits recorded to test reporting and review workflows.', 127, 'Needs review')
  ) as x(code, title, reporting_date, period, type, summary, reach, status)
  join public.projects p on p.organisation_id = v_org and p.code = x.code
  where not exists (
    select 1 from public.project_updates u
    where u.organisation_id = v_org and u.project_id = p.id
      and u.title = x.title and u.period = x.period
  );

  insert into public.indicators
    (organisation_id, project_id, name, unit, baseline, target, actual, measurement_frequency)
  select v_org, p.id, x.name, x.unit, x.baseline, x.target, x.actual, 'Monthly'
  from (values
    ('CLAP-026', 'Students reached with climate literacy', 'People', 0::numeric, 2000::numeric, 1260::numeric),
    ('CLAP-026', 'Institutions engaged', 'Institutions', 0::numeric, 12::numeric, 7::numeric),
    ('DRR-014', 'Community preparedness plans', 'Plans', 0::numeric, 10::numeric, 4::numeric),
    ('HUM-009', 'Households supported', 'Households', 0::numeric, 2500::numeric, 2150::numeric),
    ('STEP-021', 'Students participating in training', 'People', 0::numeric, 500::numeric, 320::numeric)
  ) as x(code, name, unit, baseline, target, actual)
  join public.projects p on p.organisation_id = v_org and p.code = x.code
  where not exists (
    select 1 from public.indicators i
    where i.organisation_id = v_org and i.project_id = p.id and i.name = x.name
  );
end $$;

commit;

-- Verify inserted demonstration records.
select 'initiatives' as table_name, count(*) as records
from public.initiatives where organisation_id = 'a227c19e-0459-421f-984b-76cd4aa69880'
union all
select 'projects', count(*) from public.projects
where organisation_id = 'a227c19e-0459-421f-984b-76cd4aa69880'
union all
select 'project_updates', count(*) from public.project_updates
where organisation_id = 'a227c19e-0459-421f-984b-76cd4aa69880'
union all
select 'indicators', count(*) from public.indicators
where organisation_id = 'a227c19e-0459-421f-984b-76cd4aa69880';
