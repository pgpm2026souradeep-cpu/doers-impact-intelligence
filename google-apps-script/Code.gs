/**
 * Doers Organisational Activity & Impact Update
 * Install as an installable "On form submit" trigger on the linked response spreadsheet.
 * Set Script Properties:
 *   DOERS_WEBHOOK_URL = deployed Supabase Edge Function URL
 *   DOERS_WEBHOOK_SECRET = same value as GOOGLE_FORMS_WEBHOOK_SECRET Edge Function secret
 */
function onFormSubmit(e) {
  if (!e || !e.namedValues || !e.range) {
    throw new Error("This function must run from an installable spreadsheet On form submit trigger.");
  }
  const props = PropertiesService.getScriptProperties();
  const url = props.getProperty("DOERS_WEBHOOK_URL");
  const secret = props.getProperty("DOERS_WEBHOOK_SECRET");
  if (!url || !secret) throw new Error("Set DOERS_WEBHOOK_URL and DOERS_WEBHOOK_SECRET in Script Properties.");

  const nv = e.namedValues;
  const sheet = e.range.getSheet();
  const rowNumber = e.range.getRow();
  const headers = sheet.getRange(1, 1, 1, sheet.getLastColumn()).getValues()[0].map(String);
  const rawValue = (label) => {
    const index = headers.indexOf(label);
    if (index >= 0) return sheet.getRange(rowNumber, index + 1).getValue();
    return nv[label] && nv[label][0] ? nv[label][0] : "";
  };
  const value = (label) => {
    const raw = rawValue(label);
    if (raw instanceof Date && !isNaN(raw.getTime())) {
      return Utilities.formatDate(raw, Session.getScriptTimeZone(), "yyyy-MM-dd");
    }
    return String(raw || "").trim();
  };
  const numberOrNull = (label) => {
    const raw = value(label);
    if (raw === "") return null;
    const n = Number(raw);
    if (!Number.isFinite(n)) throw new Error("Invalid number in " + label);
    return n;
  };
  const metrics = [];
  for (let i = 1; i <= 3; i++) {
    const name = value("Metric " + i + " name");
    if (!name) continue;
    const unit = value("Metric " + i + " unit");
    if (!unit) throw new Error("Metric " + i + " unit is required when a metric name is supplied.");
    metrics.push({
      metricName: name,
      metricType: value("Metric " + i + " type") || "Output",
      targetValue: numberOrNull("Metric " + i + " target"),
      actualValue: numberOrNull("Metric " + i + " achieved"),
      unit: unit
    });
  }

  const responseId = [
    e.source.getId(),
    sheet.getSheetId(),
    e.range.getRow()
  ].join(":");

  const payload = {
    responseId: responseId,
    submittedAt: new Date().toISOString(),
    submittedByName: value("Full name"),
    submittedByEmail: value("Official work email") || (e.namedValues["Email Address"] || [""])[0],
    submitterRole: value("Role"),
    department: value("Department/team"),
    reportingScope: value("Reporting scope"),
    projectCode: value("Project code"),
    initiativeName: value("Initiative/programme name") || value("If Other, enter initiative name"),
    title: value("Activity title"),
    activityDate: value("Activity date"),
    reportingPeriod: value("Reporting period"),
    activityType: value("Activity category") || "Other",
    activityStatus: value("Activity status") || "Completed",
    district: value("District"),
    location: value("Block / village / locality"),
    institution: value("Institution / venue"),
    summary: value("Activity summary"),
    keyLearning: value("Key learning / outcome narrative"),
    challenges: value("Challenges and follow-up actions"),
    metrics: metrics,
    partners: value("Partner organisations").split(",").map(s => s.trim()).filter(Boolean),
    evidenceUrl: value("Evidence/report URL"),
    photoUrl: value("Photo/folder URL"),
    publicationStatus: value("Photo publication clearance") || "Not requested",
    publicationApprover: value("Name/role of person who approved publication"),
    evidenceNotes: value("Additional evidence notes")
  };

  if (!payload.title || !payload.summary || !payload.activityDate) {
    throw new Error("Activity title, activity date and activity summary are required.");
  }

  const response = UrlFetchApp.fetch(url, {
    method: "post",
    contentType: "application/json",
    headers: { "x-webhook-secret": secret },
    payload: JSON.stringify(payload),
    muteHttpExceptions: true
  });
  const code = response.getResponseCode();
  if (code < 200 || code >= 300) {
    throw new Error("Doers intake failed (" + code + "): " + response.getContentText());
  }
}
