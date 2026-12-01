# Google Form → Supabase deployment guide

This guide deploys the organisation-wide intake integration in a controlled test environment. Do not use real beneficiary-sensitive information during the pilot.

## Before starting
- Confirm the Doers NGO organisation UUID in Supabase.
- Confirm each staff account has a profile row with the correct organisation UUID.
- Assign employees the `employee` role and field staff the `field_staff` role. Coordinators may retain `coordinator`; management approval stays with `management` or `admin`.
- Confirm the project codes in Supabase match the codes shown in the Google Form.
- Keep the current application and database backup available.

## 1. Update the Google Form
Use `docs/GOOGLE_FORM_INTAKE_SPEC.md` as the field-by-field build sheet. Preserve the exact question labels because the Apps Script reads those labels. Link the form to a response spreadsheet.

## 2. Apply the database migration
1. Open Supabase → SQL Editor.
2. Open `supabase/migrations/20261201000100_organisation_activity_intake.sql` in GitHub.
3. Copy the complete SQL into a new Supabase SQL query.
4. Review the SQL, then run it once.
5. Confirm that `activities`, `activity_metrics`, and `activity_partners` appear in Table Editor and that `documents` now supports activity evidence links.

Do not re-run a modified partial fragment. The migration is designed to be re-runnable, but always inspect any SQL error before continuing.

## 3. Deploy the Edge Function from Codespaces
In the repository Codespaces terminal, from the project root:

```bash
npx supabase login
npx supabase link --project-ref YOUR_SUPABASE_PROJECT_REF
npx supabase secrets set DOERS_ORGANISATION_ID=YOUR_DOERS_ORGANISATION_UUID
npx supabase secrets set GOOGLE_FORMS_WEBHOOK_SECRET=PASTE_A_LONG_RANDOM_SECRET
npx supabase functions deploy google-form-intake
```

The Supabase project reference is the subdomain in the project URL, not the full URL. The organisation UUID is the `id` from `public.organisations`.

The Supabase CLI normally supplies `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` to deployed Edge Functions. If your deployment environment requires them to be set explicitly, configure them as Edge Function secrets in Supabase. Never copy the service-role key into Apps Script, a spreadsheet, GitHub, or frontend environment variables.

After deployment, the function URL is:
`https://YOUR_SUPABASE_PROJECT_REF.supabase.co/functions/v1/google-form-intake`

## 4. Install the Google Sheets trigger
1. Open the linked Google response spreadsheet.
2. Select Extensions → Apps Script.
3. Replace the editor content with `google-apps-script/Code.gs` from this repository.
4. In Apps Script, open Project Settings → Script Properties.
5. Add:
   - `DOERS_WEBHOOK_URL` = the deployed Edge Function URL
   - `DOERS_WEBHOOK_SECRET` = the same long random secret configured in Supabase
6. Save the script.
7. Open Triggers → Add Trigger.
8. Select function `onFormSubmit`, event source `From spreadsheet`, event type `On form submit`.
9. Save and authorise the trigger.

Do not use a simple trigger; UrlFetchApp requires an authorised installable trigger.

## 5. Pilot test
Submit three fictional test responses:
1. A project activity with a valid project code and one metric.
2. An initiative/organisation-wide activity without a project code.
3. A response with an invalid project code (expected to be rejected).

Then verify:
- Each valid response creates exactly one row in `activities`.
- Metric rows appear in `activity_metrics`.
- Partner rows appear in `activity_partners`.
- Evidence URLs appear in `documents` linked by `activity_id`.
- Reprocessing the same spreadsheet row does not create a duplicate.
- Invalid project codes are rejected and visible in Apps Script Executions.
- Every activity starts with review status `Submitted`.
- A form respondent's claimed photo clearance does not set the database publication approval. Management must approve separately.

## 6. Important current limitation
This release adds the database schema and ingestion endpoint scaffold. The existing React application still reads the older `project_updates` table and does not yet display the new `activities` records. Before the live pilot is opened to all staff, the next application change must add an Activities review screen, evidence links, metric display and management verification controls. Do not treat successful ingestion alone as completion of the user-facing workflow.
