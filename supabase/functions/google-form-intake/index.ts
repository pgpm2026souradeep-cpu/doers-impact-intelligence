// Supabase Edge Function: google-form-intake
// Deploy with: supabase functions deploy google-form-intake
// Configure secrets: SUPABASE_URL, SUPABASE_SERVICE_ROLE_KEY,
// DOERS_ORGANISATION_ID, GOOGLE_FORMS_WEBHOOK_SECRET.
import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type, x-webhook-secret",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), { status, headers: { ...corsHeaders, "Content-Type": "application/json" } });

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: corsHeaders });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);

  const expected = Deno.env.get("GOOGLE_FORMS_WEBHOOK_SECRET");
  if (!expected || req.headers.get("x-webhook-secret") !== expected) {
    return json({ error: "Unauthorised webhook" }, 401);
  }

  const url = Deno.env.get("SUPABASE_URL");
  const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
  const organisationId = Deno.env.get("DOERS_ORGANISATION_ID");
  if (!url || !serviceKey || !organisationId) return json({ error: "Server configuration incomplete" }, 500);

  let body: Record<string, unknown>;
  try { body = await req.json(); } catch { return json({ error: "Invalid JSON" }, 400); }

  const required = ["responseId", "title", "activityDate", "summary", "submittedByEmail"];
  for (const field of required) {
    if (typeof body[field] !== "string" || !(body[field] as string).trim()) {
      return json({ error: "Missing required field: " + field }, 422);
    }
  }

  const reportingScope = String(body.reportingScope || "Project activity");
  if (!["Project activity", "Initiative activity not linked to a project", "Organisation-wide activity"].includes(reportingScope)) {
    return json({ error: "Invalid reporting scope" }, 422);
  }
  if (reportingScope === "Project activity" && !String(body.projectCode || "").trim()) {
    return json({ error: "Project code is required for project activity" }, 422);
  }
  if (!/^\d{4}-\d{2}-\d{2}$/.test(String(body.activityDate))) {
    return json({ error: "Activity date must use YYYY-MM-DD format" }, 422);
  }

  const db = createClient(url, serviceKey, { auth: { persistSession: false } });
  const sourceId = String(body.responseId);
  const { data: existing, error: existingError } = await db
    .from("activities").select("id")
    .eq("organisation_id", organisationId)
    .eq("source_system", "google_forms")
    .eq("external_response_id", sourceId).maybeSingle();
  if (existingError) return json({ error: "Idempotency check failed", detail: existingError.message }, 500);
  if (existing) return json({ ok: true, duplicate: true, activityId: existing.id });

  let projectId: string | null = null;
  const projectCode = String(body.projectCode || "").trim();
  if (projectCode) {
    const { data: project, error } = await db.from("projects").select("id")
      .eq("organisation_id", organisationId).eq("code", projectCode).maybeSingle();
    if (error) return json({ error: "Project lookup failed", detail: error.message }, 500);
    if (!project) return json({ error: "Unknown project code: " + projectCode }, 422);
    projectId = project.id;
  }

  let initiativeId: string | null = null;
  const initiativeName = String(body.initiativeName || "").trim();
  if (initiativeName) {
    const { data: initiative } = await db.from("initiatives").select("id")
      .eq("organisation_id", organisationId).ilike("name", initiativeName).maybeSingle();
    initiativeId = initiative?.id || null;
  }

  const metrics = Array.isArray(body.metrics) ? body.metrics as Record<string, unknown>[] : [];
  if (metrics.length > 3) return json({ error: "A maximum of three metrics is supported in this form version" }, 422);
  for (const m of metrics) {
    if (!m.metricName || !m.unit) return json({ error: "Each metric requires a name and unit" }, 422);
    if (m.metricType && !["Output", "Outcome"].includes(String(m.metricType))) return json({ error: "Invalid metric type" }, 422);
  }

  const activity = {
    organisation_id: organisationId,
    project_id: projectId,
    initiative_id: initiativeId,
    project_code: projectCode || null,
    initiative_name: initiativeName || null,
    reporting_scope: String(body.reportingScope || 'Project activity'),
    submitter_role: String(body.submitterRole || ''),
    submitter_department: String(body.department || ''),
    title: String(body.title).trim(),
    activity_date: String(body.activityDate),
    reporting_period: String(body.reportingPeriod || ""),
    district: String(body.district || ""),
    location: String(body.location || ""),
    institution: String(body.institution || ""),
    activity_type: String(body.activityType || "Other"),
    activity_status: String(body.activityStatus || "Completed"),
    summary: String(body.summary).trim(),
    key_learning: String(body.keyLearning || ""),
    challenges: String(body.challenges || ""),
    partner_names: Array.isArray(body.partners) ? body.partners.map(String) : [],
    submitted_by_name: String(body.submittedByName || ""),
    submitted_by_email: String(body.submittedByEmail).trim().toLowerCase(),
    review_status: "Submitted",
    publication_clearance_claimed: String(body.publicationStatus || 'Not requested'),
    publication_clearance_contact: String(body.publicationApprover || ''),
    evidence_notes: String(body.evidenceNotes || ''),
    publication_status: 'Not requested',
    source_system: "google_forms",
    external_response_id: sourceId
  };

  const { data: created, error: insertError } = await db.from("activities").insert(activity).select("id").single();
  if (insertError) return json({ error: "Activity insert failed", detail: insertError.message }, 500);

  const rollbackActivity = async () => {
    await db.from("activities").delete().eq("id", created.id);
  };

  if (metrics.length) {
    const rows = metrics.map(m => ({
      activity_id: created.id,
      metric_name: String(m.metricName),
      metric_type: String(m.metricType || "Output"),
      target_value: m.targetValue === null || m.targetValue === "" ? null : Number(m.targetValue),
      actual_value: m.actualValue === null || m.actualValue === "" ? null : Number(m.actualValue),
      unit: String(m.unit)
    }));
    const { error } = await db.from("activity_metrics").insert(rows);
    if (error) { await rollbackActivity(); return json({ error: "Metric insert failed; activity transaction was rolled back", detail: error.message }, 500); }
  }

  const partners = Array.isArray(body.partners) ? body.partners.map(String).map(s => s.trim()).filter(Boolean) : [];
  if (partners.length) {
    const { error } = await db.from("activity_partners").insert(
      partners.map(partner_name => ({ activity_id: created.id, partner_name }))
    );
    if (error) { await rollbackActivity(); return json({ error: "Partner insert failed; activity transaction was rolled back", detail: error.message }, 500); }
  }

  const evidence = [];
  if (body.evidenceUrl) evidence.push({ name: "Activity evidence", external_url: String(body.evidenceUrl), evidence_type: "Report / evidence" });
  if (body.photoUrl) evidence.push({ name: "Activity photographs", external_url: String(body.photoUrl), evidence_type: "Photograph" });
  if (evidence.length) {
    const { error } = await db.from("documents").insert(evidence.map(d => ({
      organisation_id: organisationId, activity_id: created.id, project_id: projectId,
      name: d.name, external_url: d.external_url, evidence_type: d.evidence_type,
      publication_status: 'Not requested'
    })));
    if (error) { await rollbackActivity(); return json({ error: "Evidence insert failed; activity transaction was rolled back", detail: error.message }, 500); }
  }

  return json({ ok: true, duplicate: false, activityId: created.id });
});
