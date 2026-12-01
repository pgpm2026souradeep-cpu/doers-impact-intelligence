# Doers organisation-wide activity intake — form and integration specification

## Purpose and operating rule
One response records one activity. All employees and field staff may submit. A submission is unverified until reviewed; evidence links are not automatically approved for publication. Supabase is the authoritative database. Google Sheets is a staging/response register.

## Google Form title
Doers Organisational Activity & Impact Update

## Form description
Use this form to report one organisational activity, project update, output or outcome per response. Enter non-sensitive organisational information only. Do not enter names or contact details of beneficiaries, attendance lists, health or case records, or other sensitive personal information. Provide evidence links that authorised Doers reviewers can access. Submission does not mean that an activity, result or photograph has been verified or approved for publication.

## Form fields (in order)

### Section 1 — Submitter details
1. Full name — Short answer — Required
2. Official work email — Short answer with email validation — Required (prefer Google Forms collect email addresses)
3. Role — Dropdown: Employee; Field staff; Project coordinator; Programme lead; Management; Other — Required
4. Department/team — Short answer — Optional

### Section 2 — Project and initiative
5. Reporting scope — Multiple choice: Project activity; Initiative activity not linked to a project; Organisation-wide activity — Required
6. Project code — Dropdown populated from approved project register; required when scope is Project activity; otherwise skip
7. Initiative/programme name — Dropdown from approved initiatives plus Other; required for initiative activity
8. If Other, enter initiative name — Short answer — Conditional

### Section 3 — Activity details
9. Activity title — Short answer — Required
10. Activity date — Date — Required
11. Reporting period — Dropdown: Month and year, or short answer using YYYY-MM — Required
12. Activity category — Dropdown: Training and capacity building; Workshop and awareness; Community engagement; Disaster risk reduction; Humanitarian response; Research and publication; Partnership and collaboration; Institutional engagement; Advocacy; Organisational development; Other — Required
13. Activity status — Dropdown: Planned; In progress; Completed; Cancelled — Required
14. District — Short answer — Required
15. Block / village / locality — Short answer — Optional
16. Institution / venue — Short answer — Optional

### Section 4 — Description, learning and challenges
17. Activity summary — Paragraph — Required; guidance: what was done, who was involved by group/category (not names), and why?
18. Key learning / outcome narrative — Paragraph — Optional
19. Challenges and follow-up actions — Paragraph — Optional

### Section 5 — Outputs and outcomes
Repeat this optional four-field group up to three times. Do not require a metric when the activity has no measurable result yet.
20. Metric 1 name — Short answer — Optional
21. Metric 1 type — Dropdown: Output; Outcome — Optional
22. Metric 1 target — Number — Optional
23. Metric 1 achieved — Number — Optional
24. Metric 1 unit — Short answer — Required if a metric name is entered
Repeat for Metric 2 and Metric 3.

Guidance: distinguish targets from achieved results; do not report an estimate as a verified result. Use units such as people, students, institutions, sessions, households, villages or plans.

### Section 6 — Partners
25. Partner organisations — Paragraph — Optional; separate multiple names with commas

### Section 7 — Evidence and publication clearance
26. Evidence/report URL — Short answer with URL validation — Required for completed activities; otherwise optional
27. Photo/folder URL — Short answer with URL validation — Optional
28. Photo publication clearance — Dropdown: Not applicable; Not requested; Pending; Approved; Rejected — Required
29. Name/role of person who approved publication — Short answer — Required only if Approved
30. Additional evidence notes — Paragraph — Optional

### Section 8 — Declaration
31. Confirmation — Checkbox required: I confirm that this submission contains no sensitive beneficiary personal data and that reported figures are accurate to the best of my knowledge.

## Google Sheets response headers
Use the exact question labels above as headers. Do not rename response columns after connecting the Apps Script. The script in `google-apps-script/Code.gs` expects these labels. Install an installable spreadsheet "On form submit" trigger.

## Data model and lifecycle
- `activities`: one activity record, submitter, project/initiative reference, location, summary, review status and source response ID.
- `activity_metrics`: zero to three metric records per activity, with separate target and achieved values and units.
- `activity_partners`: one row per partner name.
- `documents`: evidence URLs linked to an activity; uploaded files remain in private Supabase Storage.
- Review status: Submitted → Needs revision / Verified → Approved. Only management/admin can approve.
- Publication clearance is separate from activity verification.

## Integration contract
The spreadsheet trigger sends a JSON payload to a Supabase Edge Function. Configure these Edge Function secrets:
- `SUPABASE_URL`
- `SUPABASE_SERVICE_ROLE_KEY`
- `DOERS_ORGANISATION_ID` (the UUID of the Doers NGO row)
- `GOOGLE_FORMS_WEBHOOK_SECRET` (long random secret)

Store only the webhook URL and webhook secret in Apps Script Script Properties. Do not store the Supabase service-role key in Google Apps Script or the browser.

The Edge Function should:
1. Authenticate the request using `x-webhook-secret`.
2. Validate required fields and normalise dates/numbers.
3. Resolve project code within the configured organisation; reject unknown project codes rather than creating duplicate projects.
4. Insert the activity with `source_system='google_forms'` and a deterministic response ID based on spreadsheet ID + sheet + row.
5. Insert metric, partner and evidence-link rows.
6. Return success only after all records are stored; log failures for retry.
7. Be idempotent: a retried response must not create a second activity.

## Rollout controls
- Pilot with fictional/test submissions first.
- Reconcile row counts between Google Sheets and Supabase.
- Test invalid project code, duplicate delivery, missing metric unit, inaccessible evidence URL and webhook authentication failure.
- Give employees/field staff the `employee` or `field_staff` profile role; keep management/admin approval privileges restricted.
- Do not collect beneficiary names, phone numbers, addresses, health information, attendance lists or case histories in this form.
