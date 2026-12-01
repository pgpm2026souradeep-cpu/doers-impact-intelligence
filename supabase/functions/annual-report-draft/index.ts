// Supabase Edge Function: annual-report-draft
// Required secrets: OPENAI_API_KEY. Deploy with: supabase functions deploy annual-report-draft
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const cors = { "Access-Control-Allow-Origin": "*", "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type", "Access-Control-Allow-Methods": "POST, OPTIONS" };
const json = (body: unknown, status = 200) => new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
const keys = ["introduction","leadership","highlights","stories","partnerships","challenges","learning","governance","finance","priorities"];

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  if (req.method !== "POST") return json({ error: "Method not allowed" }, 405);
  const auth = req.headers.get("Authorization");
  const apiKey = Deno.env.get("OPENAI_API_KEY");
  const url = Deno.env.get("SUPABASE_URL");
  const anon = Deno.env.get("SUPABASE_ANON_KEY");
  if (!auth || !apiKey || !url || !anon) return json({ error: "AI service is not configured. Add OPENAI_API_KEY and ensure Supabase environment variables are available." }, 503);
  const userClient = createClient(url, anon, { global: { headers: { Authorization: auth } } });
  const { data: userData, error: userError } = await userClient.auth.getUser();
  if (userError || !userData.user) return json({ error: "Sign-in required." }, 401);
  const { data: profile, error: profileError } = await userClient.from("profiles").select("role,organisation_id").eq("id", userData.user.id).maybeSingle();
  if (profileError || !profile || !["admin","management"].includes(profile.role)) return json({ error: "Only organisation management can generate annual report drafts." }, 403);
  let body: any;
  try { body = await req.json(); } catch { return json({ error: "Invalid JSON." }, 400); }
  const context = body?.context;
  if (!context || typeof context !== "object" || !Array.isArray(context.projects) || !Array.isArray(context.updates)) return json({ error: "Report source data is missing." }, 422);
  const safeContext = JSON.stringify(context).slice(0, 90000);
  const prompt = `You are drafting an annual report for an NGO. Use ONLY the supplied source data. Do not invent facts, beneficiary stories, quotes, partners, governance details, financial performance, outcomes, impact, dates or numbers. Treat project descriptions as intended objectives, not proof of achievement. Treat reported reach as unverified and not deduplicated. Do not present historical calendar-year 2026 Excel rows as belonging to the selected financial year unless dates prove that match. If the sources do not support a section, return an empty string for it. You may write concise, professional narrative from supported activity records. Proposed future priorities may be included only when explicitly labelled as proposals based on the observed data gaps, not approved organisational strategy. Leadership message, beneficiary stories, partnerships, governance and finance must remain empty unless directly supported by source records. Return JSON with exactly these string keys: ${keys.join(", ")}. Financial year: ${String(body.financialYear || "unspecified")}. Source data: ${safeContext}`;
  const response = await fetch("https://api.openai.com/v1/chat/completions", {
    method: "POST",
    headers: { "Authorization": `Bearer ${apiKey}`, "Content-Type": "application/json" },
    body: JSON.stringify({ model: "gpt-4.1-mini", temperature: 0.2, response_format: { type: "json_object" }, messages: [{ role: "system", content: "You are a careful NGO annual-report drafting assistant. Never fabricate or overstate evidence." }, { role: "user", content: prompt }] })
  });
  if (!response.ok) {
    const detail = await response.text();
    return json({ error: "AI provider request failed.", detail: detail.slice(0, 1000) }, 502);
  }
  const result = await response.json();
  let sections: Record<string,string>;
  try {
    sections = JSON.parse(result.choices?.[0]?.message?.content || "{}");
  } catch { return json({ error: "AI response could not be parsed." }, 502); }
  const clean: Record<string,string> = {};
  for (const key of keys) clean[key] = typeof sections[key] === "string" ? sections[key].trim() : "";
  return json({ sections: clean, model: "gpt-4.1-mini" });
});
