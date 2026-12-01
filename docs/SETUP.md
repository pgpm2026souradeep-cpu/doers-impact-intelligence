# Doers Impact Intelligence — setup

## Included in this release
- Responsive management workspace and portfolio dashboard.
- Project register, project creation, project detail and update submission.
- Update review/approval workflow (management/admin only in the database policy).
- Indicator view, evidence register and private file upload.
- Rule-based data quality checks.
- Annual-report text draft export from current project records.
- Demo mode with fictional sample records when Supabase is not configured.
- Supabase email/password authentication and PostgreSQL integration when configured.

## Run locally
For a browser-only workflow, open this repository in GitHub and choose Code → Codespaces → Create codespace on main. In the Codespaces terminal, run the commands below. Alternatively, install Node.js 20 or later on your computer, then run:
npm install
cp .env.example .env
npm run dev

Open the local address shown by Vite, usually http://localhost:5173.
Run npm run build to create the production bundle in dist/.

## Connect Supabase
1. Create a Supabase project in an organisation-controlled account.
2. Copy Project URL and anon/public key from Project Settings → API.
3. Add them to .env as VITE_SUPABASE_URL and VITE_SUPABASE_ANON_KEY.
4. Run supabase/schema.sql in Supabase SQL Editor.
5. In Authentication settings, configure email confirmation, password recovery, Site URL and Redirect URLs.
6. Create the organisation row in public.organisations.
7. Invite users through Supabase Authentication. Create one public.profiles row per user with the auth user UUID, organisation_id and approved role.
8. Test two accounts from separate organisations and verify that neither can read the other's data.
9. Test role permissions: coordinator can submit updates but cannot approve; management/admin can approve.

The application reads the signed-in user's organisation_id from public.profiles. Create the profile row for each user in the Supabase SQL Editor (or an administrator-controlled provisioning process). Do not let users edit their own role or organisation.

## Deploy
1. Import this repository into Vercel or Netlify.
2. Build command: npm run build
3. Output directory: dist
4. Add VITE_SUPABASE_URL and VITE_SUPABASE_ANON_KEY as environment variables.
5. Add the deployed domain to Supabase Auth URL configuration.
6. Keep development and production Supabase projects separate.

## Current limitations — do not treat as production-complete
- The application has not yet been built/tested in a local Node environment in this session.
- Indicator page currently displays illustrative values; indicator CRUD and measurement history are not wired to the database.
- The annual report export is a basic text draft, not a designed DOCX/PDF report with verified source citations.
- AI assistant is a rules/preview interface; no LLM, OCR or document extraction service is connected.
- The database schema includes audit_logs but automatic audit events are not yet written.
- Project membership, donor/grant records, partners, activities, beneficiary aggregates, consent, finance ledger and report approvals need implementation.
- Add automated tests, monitoring, backups, retention and a security review before production.

## Data protection
Use fictional data while prototyping. Do not upload beneficiary names, phone numbers, addresses, health information, case histories or sensitive financial data until Doers approves consent, access control, retention and incident-response procedures. Never expose a Supabase service-role key or model API key in frontend code.
