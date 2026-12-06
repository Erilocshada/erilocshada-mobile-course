// Pengumpul metrik frame dari VM Service (mode --profile).
// Cara pakai: node tool/collect_frames.mjs --uri http://127.0.0.1:xxxxx/yyyy=/ --seconds 45 --out docs/profiling/baseline.json
// Skenario UI didrive dari adb supaya profil waktu identik antara before dan after.

import { writeFileSync, mkdirSync } from "node:fs";
import { dirname, resolve } from "node:path";

const FRAME_BUDGET_US = 16_670; // 60 FPS

function arg(name, fallback) {
  const i = process.argv.indexOf(`--${name}`);
  return i > -1 ? process.argv[i + 1] : fallback;
}

const uri = arg("uri", "");
const seconds = Number(arg("seconds", "45"));
const out = resolve(arg("out", "docs/profiling/session.json"));
const scenario = arg("scenario", "baseline");

if (!uri) {
  console.error("wajib memberi --uri <http://127.0.0.1:port/token=>");
  process.exit(1);
}

const wsUrl = uri.replace(/^http/, "ws").replace(/\/$/, "") + "/ws";
const frames = [];

const wait = (ms) => new Promise((r) => setTimeout(r, ms));

async function rpc(socket, id, method, params = {}) {
  return new Promise((resolvePromise, reject) => {
    const onMessage = (raw) => {
      const msg = JSON.parse(raw.data.toString());
      if (msg.id === id) {
        socket.removeEventListener("message", onMessage);
        if (msg.error) reject(new Error(`${method}: ${JSON.stringify(msg.error)}`));
        else resolvePromise(msg.result);
      }
    };
    socket.addEventListener("message", onMessage);
    socket.send(JSON.stringify({ jsonrpc: "2.0", id, method, params }));
  });
}

function pickNumber(args = {}, keys) {
  for (const key of keys) {
    const value = args[key];
    if (typeof value === "number") return value;
    if (value && typeof value === "object" && typeof value.value === "number") {
      return value.value;
    }
  }
  return null;
}

const socket = new WebSocket(wsUrl);
socket.addEventListener("error", (e) => {
  console.error("gagal koneksi VM Service:", e?.message ?? e);
  process.exit(1);
});

socket.addEventListener("open", async () => {
  let id = 1;
  const vm = await rpc(socket, id++, "getVM");
  const isolate = vm.isolates?.[0];
  if (!isolate) throw new Error("isolat Flutter tidak ditemukan: " + JSON.stringify(vm).slice(0, 200));

  await rpc(socket, id++, "streamListen", { streamId: "Timeline" });
  await rpc(socket, id++, "streamListen", { streamId: "Isolate" });
  console.log(`merekam ${seconds}s dari isolat ${isolate.number} ...`);

  socket.addEventListener("message", (event) => {
    const msg = JSON.parse(event.data.toString());
    const e = msg.params?.events;
    if (!e) return;
    for (const ev of e) {
      if (ev.kind !== "DurationEvent") continue;
      const name = ev.name ?? "";
      if (!/frame|vsync|pipeline/i.test(name)) continue;
      const ui = pickNumber(ev.args, ["uiDuration", "UI Duration", "buildDuration"]);
      const raster = pickNumber(ev.args, [
        "rasterDuration",
        "Raster Duration",
        "paintDuration",
      ]);
      const wall = pickNumber(ev.args, ["wallDuration", "Duration (us)", "Duration"]);
      if (ui == null && raster == null && wall == null) continue;
      frames.push({
        name,
        ui_us: ui,
        raster_us: raster,
        wall_us: wall ?? (Math.max(ui ?? 0, raster ?? 0) || null),
      });
    }
  });

  await wait(seconds * 1000);

  const usable = frames.filter((f) => f.wall_us != null);
  const uiList = usable.map((f) => f.ui_us ?? 0).sort((a, b) => a - b);
  const rasterList = usable.map((f) => f.raster_us ?? 0).sort((a, b) => a - b);
  const pct = (list, p) =>
    list.length ? list[Math.min(list.length - 1, Math.floor(list.length * p))] : 0;
  const avg = (list) =>
    list.length ? list.reduce((s, v) => s + v, 0) / list.length : 0;

  const summary = {
    skenario: scenario,
    durasi_detik: seconds,
    sumber_vm_uri: uri,
    total_frame: usable.length,
    ui: {
      rata_us: Math.round(avg(uiList)),
      p50_us: pct(uiList, 0.5),
      p90_us: pct(uiList, 0.9),
      maks_us: uiList.at(-1) ?? 0,
      jank: uiList.filter((v) => v > FRAME_BUDGET_US).length,
    },
    raster: {
      rata_us: Math.round(avg(rasterList)),
      p50_us: pct(rasterList, 0.5),
      p90_us: pct(rasterList, 0.9),
      maks_us: rasterList.at(-1) ?? 0,
      jank: rasterList.filter((v) => v > FRAME_BUDGET_US).length,
    },
    frame: usable,
  };
  summary.jank_total = summary.ui.jank + summary.raster.jank;
  summary.jank_persen = summary.total_frame
    ? Math.round((100 * summary.jank_total) / (2 * summary.total_frame))
    : 0;

  mkdirSync(dirname(out), { recursive: true });
  writeFileSync(out, JSON.stringify(summary, null, 2));
  console.log(
    `frame=${summary.total_frame} uiJank=${summary.ui.jank} rasterJank=${summary.raster.jank} ` +
      `uiRata=${summary.ui.rata_us}us rasterRata=${summary.raster.rata_us}us -> ${out}`,
  );
  socket.close();
  process.exit(0);
});
