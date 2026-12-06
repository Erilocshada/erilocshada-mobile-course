// Ringkas coverage/lcov.info jadi tabel persen per file (jobsheet 12).
// Cara pakai: flutter test --coverage && node tool/summarize_coverage.mjs
// Angkanya PETUNJUK, bukan target — lihat catatan di README minggu 12.
import { existsSync, readFileSync } from "node:fs";

const file = process.argv[2] ?? "coverage/lcov.info";
if (!existsSync(file)) {
  console.error(`tidak ada ${file} — jalankan: flutter test --coverage`);
  process.exit(1);
}

const perFile = [];
let cur = null;
for (const line of readFileSync(file, "utf8").split(/\r?\n/)) {
  if (line.startsWith("SF:")) cur = { sf: line.slice(3).replace(/\\/g, "/"), hit: 0, total: 0 };
  else if (line.startsWith("DA:") && cur) {
    const hits = Number(line.split(",")[1]);
    cur.total++;
    if (hits > 0) cur.hit++;
  } else if (line === "end_of_record" && cur) {
    perFile.push(cur);
    cur = null;
  }
}

perFile.sort((a, b) => a.hit / a.total - b.hit / b.total);
let hit = 0,
  total = 0;
for (const f of perFile) {
  if (!f.sf.startsWith("lib/")) continue;
  hit += f.hit;
  total += f.total;
}
console.log("file (lib/)".padEnd(64), "baris", "hit", "%");
for (const f of perFile) {
  if (!f.sf.startsWith("lib/")) continue;
  const pct = ((f.hit / f.total) * 100).toFixed(1).padStart(5);
  console.log(f.sf.padEnd(64), String(f.total).padStart(4), String(f.hit).padStart(4), pct);
}
console.log("-".repeat(78));
console.log(
  `TOTAL baris tereksekusi: ${hit}/${total} (${((hit / total) * 100).toFixed(1)}%)`,
);
console.log(
  "\nCatatan: lcov hanya menghitung baris yang PERNAH dijalankan — tidak",
  "\nmenjamin cabang/interaksi sudah diperiksa. Angka tanpa skenario bermakna",
  "\nadalah placebo (lihat README §Cakupan).",
);
