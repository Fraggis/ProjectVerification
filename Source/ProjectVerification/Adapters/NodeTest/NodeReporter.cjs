// Node 24 structured test events: never parse human-readable test output.
const fs = require("node:fs");
const path = require("node:path");
module.exports = async function* (source) {
  let summary = null;
  const perFile = new Set(), failures = [];
  let totalDiagnostics = 0;
  for await (const event of source) {
    const d = event.data || {};
    if (event.type === "test:summary") {
      if (d.file) perFile.add(path.resolve(d.file));
      else summary = d;
    }
    if (event.type === "test:fail") {
      totalDiagnostics++;
      if (failures.length < 5) {
        const err = d.details?.error;
        const message = err?.cause?.message || err?.message || String(err?.cause || "test failed");
        failures.push({ name:String(d.name || "unnamed").slice(0,160),
          path:typeof d.file === "string" ? path.relative(process.cwd(),d.file) : null,
          line:d.line || null, message:String(message).slice(0,240) });
      }
    }
  }
  if (!summary?.counts) return;
  const selected = JSON.parse(process.env.PROJECT_VERIFICATION_NODE_FILES);
  const missing = selected.filter(f => !perFile.has(path.resolve(f)));
  const c = summary.counts;
  fs.writeFileSync(process.env.PROJECT_VERIFICATION_RESULT, JSON.stringify({
    counts:{ discovered:c.tests, passed:c.passed, failed:c.failed, skipped:c.skipped+c.todo, notRun:c.cancelled },
    failures, omittedDiagnostics:Math.max(0,totalDiagnostics-failures.length),
    missingFiles:missing.map(f=>path.relative(process.cwd(),f)), success:summary.success === true
  }),{mode:0o600});
};
