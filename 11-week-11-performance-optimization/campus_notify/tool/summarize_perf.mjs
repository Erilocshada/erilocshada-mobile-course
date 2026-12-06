// Merangkum docs/profiling/<label>.timeline_summary.json jadi tabel metrik
// dan grafik distribusi waktu frame (HTML/SVG, di-render headless Chrome jadi PNG).
// Cara pakai: node tool/summarize_perf.mjs baseline
import { readFileSync, writeFileSync, mkdirSync } from "node:fs";

const label = process.argv[2] ?? "baseline";
const dir = process.argv[3] ?? "docs/profiling";
const src = JSON.parse(readFileSync(`${dir}/${label}.timeline_summary.json`, "utf8"));

const n = (k) => (typeof src[k] === "number" ? src[k] : NaN);
const rows = [
  ["frame tercatat", src.frame_count],
  ["rasterisasi tercatat", src.frame_rasterizer_count],
  ["build rata-rata (ms)", n("average_frame_build_time_millis")],
  ["build p90 (ms)", n("90th_percentile_frame_build_time_millis")],
  ["build p99 (ms)", n("99th_percentile_frame_build_time_millis")],
  ["build terburuk (ms)", n("worst_frame_build_time_millis")],
  ["build lewat budget 16,6ms", src.missed_frame_build_budget_count],
  ["raster rata-rata (ms)", n("average_frame_rasterizer_time_millis")],
  ["raster p90 (ms)", n("90th_percentile_frame_rasterizer_time_millis")],
  ["raster p99 (ms)", n("99th_percentile_frame_rasterizer_time_millis")],
  ["raster terburuk (ms)", n("worst_frame_rasterizer_time_millis")],
  ["raster lewat budget", src.missed_frame_rasterizer_budget_count],
  ["vsync lag rata-rata (ms)", n("average_vsync_frame_lag")],
  ["vsync transitions missed (avg)", n("average_vsync_transitions_missed")],
  ["GC young", src.new_generation_gc_count ?? "-"],
  ["GC old", src.old_generation_gc_count ?? "-"],
];

console.log(`\n== ${label} ==`);
for (const [k, v] of rows) {
  console.log(`${k.padEnd(34)} ${typeof v === "number" ? (Number.isFinite(v) ? (v >= 100 ? v.toFixed(0) : v.toFixed(2)) : "-") : v}`);
}

const build = Array.isArray(src.frame_build_times) ? src.frame_build_times : [];
const raster = Array.isArray(src.frame_rasterizer_times) ? src.frame_rasterizer_times : [];
const budget = 16670; // mikrodetik

function chart(values, title, color) {
  const w = 900, h = 260, pad = 40;
  const max = Math.max(budget * 2, ...values);
  const pts = values.map((v, i) => `${pad + (i * (w - pad * 2)) / Math.max(1, values.length - 1)},${h - pad - (v / max) * (h - pad * 2)}`).join(" ");
  const jank = values.filter((v) => v > budget).length;
  const budgetY = h - pad - (budget / max) * (h - pad * 2);
  return `<svg width="${w}" height="${h}" xmlns="http://www.w3.org/2000/svg">
  <text x="${pad}" y="20" font-family="monospace" font-size="14">${title} — ${values.length} frame, ${jank} lewat budget (skala maks ${(max / 1000).toFixed(0)} ms)</text>
  <line x1="${pad}" y1="${budgetY}" x2="${w - pad}" y2="${budgetY}" stroke="#c0392b" stroke-dasharray="4 3"/>
  <text x="${w - pad - 150}" y="${budgetY - 4}" font-family="monospace" font-size="11" fill="#c0392b">budget 16,67 ms</text>
  <polyline fill="none" stroke="${color}" stroke-width="1.2" points="${pts}"/>
  <line x1="${pad}" y1="${h - pad}" x2="${w - pad}" y2="${h - pad}" stroke="#888"/>
</svg>`;
}

mkdirSync(dir, { recursive: true });
const html = `<!doctype html><meta charset="utf-8"><body style="margin:0;background:#fff;font-family:monospace">
<h3 style="padding:8px 40px 0">${label} — waktu frame per frame (dari timeline Flutter engine)</h3>
${chart(build, "UI thread (build/layout/paint)", "#2472c4")}
${chart(raster, "Raster thread (GPU)", "#2e8b57")}
</body>`;
writeFileSync(`${dir}/${label}-frames.html`, html);
console.log(`grafik -> ${dir}/${label}-frames.html`);
