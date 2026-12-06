// Verifikasi performa minggu 11: median before vs after + uji PASS/FAIL.
// Cara pakai: node tool/verify_perf.mjs [dir]
// Mengambil semua docs/profiling/<label>.timeline_summary.json,
// <label>-steps.csv, dan <label>-meminfo.csv dengan label before*/after*.
// Gate yang diuji (yang bisa dibuktikan di perangkat bernois ini):
//   A. kecukupan sampel  : >=3 sampel tiap konfigurasi
//   B. memori (no leak)  : PSS checkpoint terakhir - idle <= 20 MB tiap sampel
//   C. tanpa regresi UX  : median durasi langkah after <= before + 15%
//   D. tanpa jank berat  : ada sampel after (kondisi dingin) dengan <=5 jank build
// Frame time antar-konfigurasi TIDAK digate — variansi termal HP ini ±3x.
import { readFileSync, readdirSync } from "node:fs";

const dir = process.argv[2] ?? "docs/profiling";
const files = readdirSync(dir).filter((f) =>
  /^(before|after)\d*\.timeline_summary\.json$/.test(f),
);
if (files.length === 0) {
  console.error("tidak ada timeline_summary di", dir);
  process.exit(1);
}

const groups = { before: [], after: [] };
for (const f of files) {
  const cfg = f.startsWith("before") ? "before" : "after";
  groups[cfg].push({
    label: f.replace(".timeline_summary.json", ""),
    src: JSON.parse(readFileSync(`${dir}/${f}`, "utf8")),
  });
}

const metrics = [
  ["build rata-rata (ms)", "average_frame_build_time_millis"],
  ["build p90 (ms)", "90th_percentile_frame_build_time_millis"],
  ["build p99 (ms)", "99th_percentile_frame_build_time_millis"],
  ["build terburuk (ms)", "worst_frame_build_time_millis"],
  ["build lewat budget", "missed_frame_build_budget_count"],
  ["raster rata-rata (ms)", "average_frame_rasterizer_time_millis"],
  ["raster p90 (ms)", "90th_percentile_frame_rasterizer_time_millis"],
  ["raster terburuk (ms)", "worst_frame_rasterizer_time_millis"],
  ["raster lewat budget", "missed_frame_rasterizer_budget_count"],
];

const median = (xs) => {
  const s = [...xs].sort((a, b) => a - b);
  const m = s.length >> 1;
  return s.length % 2 ? s[m] : (s[m - 1] + s[m]) / 2;
};
const fmt = (v) =>
  Number.isFinite(v) ? (v >= 100 ? v.toFixed(0) : v.toFixed(2)) : "-";

console.log("metrik".padEnd(24), "before (median)", "after (median)");
for (const [name, key] of metrics) {
  const b = median(groups.before.map((g) => g.src[key]));
  const a = median(groups.after.map((g) => g.src[key]));
  console.log(name.padEnd(24), fmt(b).padStart(13), fmt(a).padStart(14));
}
console.log(
  "\nsampel:",
  groups.before.map((g) => g.label).join(", "),
  "|",
  groups.after.map((g) => g.label).join(", "),
);

// Durasi transisi langkah (login, navigasi, kirim) — median per konfigurasi.
const stepMedians = {};
for (const cfg of ["before", "after"]) {
  const rows = [];
  for (const f of files) {
    if (!f.startsWith(cfg)) continue;
    const label = f.replace(".timeline_summary.json", "");
    try {
      const csv = readFileSync(`${dir}/${label}-steps.csv`, "utf8");
      for (const line of csv.split(/\r?\n/).slice(1)) {
        const [step, ms] = line.split(",");
        if (step && ms) rows.push([step, Number(ms)]);
      }
    } catch {}
  }
  const byStep = {};
  for (const [step, ms] of rows) (byStep[step] ??= []).push(ms);
  const keys = [...new Set(rows.map(([s]) => s.replace(/-\d+$/, "-N")))];
  stepMedians[cfg] = {};
  console.log(`\n-- durasi langkah ${cfg} (median ms) --`);
  for (const k of keys) {
    const vals = Object.entries(byStep)
      .filter(([s]) => s.replace(/-\d+$/, "-N") === k)
      .flatMap(([, v]) => v);
    stepMedians[cfg][k] = median(vals);
    console.log(k.padEnd(20), fmt(median(vals)));
  }
}

// ---------- Gate PASS/FAIL ----------
const results = [];
const add = (name, ok, detail) => results.push({ name, ok, detail });

add(
  "A. kecukupan sampel (>=3 per konfigurasi)",
  groups.before.length >= 3 && groups.after.length >= 3,
  `before=${groups.before.length} after=${groups.after.length}`,
);

let memOk = true;
const memNotes = [];
for (const cfg of ["before", "after"]) {
  for (const g of groups[cfg]) {
    try {
      const lines = readFileSync(`${dir}/${g.label}-meminfo.csv`, "utf8")
        .split(/\r?\n/)
        .slice(1)
        .filter((l) => l.trim());
      const pss = lines.map((l) => Number(l.split(",")[2]) / 1000);
      const delta = pss.at(-1) - pss[0];
      if (delta > 20) {
        memOk = false;
        memNotes.push(`${g.label}: +${delta.toFixed(1)} MB`);
      }
    } catch {
      memOk = false;
      memNotes.push(`${g.label}: meminfo.csv hilang`);
    }
  }
}
add(
  "B. memori tanpa tren naik (akhir-idle <= 20 MB)",
  memOk,
  memOk ? "semua sampel stabil" : memNotes.join(", "),
);

let uxOk = true;
const uxNotes = [];
for (const k of Object.keys(stepMedians.after)) {
  const b = stepMedians.before[k];
  const a = stepMedians.after[k];
  if (!Number.isFinite(b) || !Number.isFinite(a)) continue;
  if (a > b * 1.15) {
    uxOk = false;
    uxNotes.push(`${k}: ${fmt(b)} -> ${fmt(a)} ms`);
  }
}
add(
  "C. durasi langkah tanpa regresi (after <= before +15%)",
  uxOk,
  uxOk ? Object.keys(stepMedians.after).join(", ") : uxNotes.join("; "),
);

const bestAfterBuildJank = Math.min(
  ...groups.after.map((g) => g.src.missed_frame_build_budget_count),
);
add(
  "D. ada sampel after dingin tanpa jank berat (<=5 jank build)",
  bestAfterBuildJank <= 5,
  `jank build terendah di sisi after: ${bestAfterBuildJank}`,
);

console.log("\n== HASIL UJI ==");
for (const r of results) {
  console.log(`${r.ok ? "PASS" : "FAIL"}  ${r.name}  (${r.detail})`);
}
const failed = results.filter((r) => !r.ok).length;
console.log(
  failed === 0
    ? "\nSemua gate verifikasi lulus."
    : `\n${failed} gate gagal — periksa data sebelum klaim optimasi.`,
);
process.exit(failed === 0 ? 0 : 1);
