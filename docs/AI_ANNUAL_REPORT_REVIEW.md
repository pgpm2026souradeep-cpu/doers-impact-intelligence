# AI-assisted annual report review

The Annual Reports page now includes an AI drafting and management-review workflow.

## Configure the AI service

1. In Supabase, open **Edge Functions** and deploy `annual-report-draft`.
2. Add the Edge Function secret `OPENAI_API_KEY` with an OpenAI API key that is permitted for this project.
3. Ensure the function has the standard Supabase environment variables `SUPABASE_URL` and `SUPABASE_ANON_KEY`.
4. The function checks the signed-in user's organisation profile and permits only `admin` or `management` roles.
5. In the live application, open **Annual reports**, choose the financial year and select **Generate report with AI**.

## Review and export

- AI uses the current workspace's project descriptions, selected-year project updates, evidence-register metadata and non-identifying fields from the historical 2026 import.
- Personal identifiers from historical rows are excluded from the AI request.
- AI leaves sections blank when the records do not support a factual narrative. In particular, it must not invent beneficiary stories, leadership statements, partnerships, governance disclosures or financial results.
- Edit each section in the left-hand review panel. Mark every section reviewed, including sections intentionally left blank.
- HTML and PDF export remain disabled until all ten sections have been reviewed.
- The right-hand preview reflects the text currently entered in the review panel.

## Important prototype limitations

- AI drafts and reviewer edits currently live in the browser session; they are not a shared multi-user approval record.
- The AI feature requires a configured Supabase project and an OpenAI API key. The demo workspace uses fictional sample data and does not call the AI service.
- Historical 2026 Excel rows remain a separate calendar-year source appendix. They are not automatically assigned to a financial year or treated as unique activities, beneficiaries, outcomes or impact.
- The OpenAI API key is used only by the server-side Edge Function and must never be placed in frontend environment variables.
