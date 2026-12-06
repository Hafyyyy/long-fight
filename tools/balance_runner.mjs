#!/usr/bin/env node
/**
 * Corridor Pit — Parallel Headless Balance Test Runner & Analyzer
 *
 * Usage:
 *   node tools/balance_runner.mjs --suite=overview
 *   node tools/balance_runner.mjs --suite=overview --scale=0.25 --workers=8
 *   node tools/balance_runner.mjs --suite=custom --runs=200 --character=bruiser --skill=optimal --build=tank
 *   node tools/balance_runner.mjs --diff sim_results/base_summary.json sim_results/new_summary.json
 */

import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import { spawn } from "node:child_process";
import { fileURLToPath } from "node:url";

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const PROJECT_ROOT = path.resolve(__dirname, "..");
const RESULTS_DIR = path.join(PROJECT_ROOT, "sim_results");

const CHARACTERS = ["ricochet_master", "bruiser", "nimble", "prospector"];
const WEAPONS = ["ricochet", "shotgun", "frost", "saw", "lightning", "spore_bomb"];

function parseArgs(argv) {
  const args = { _: [] };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a.startsWith("--")) {
      const body = a.slice(2);
      const eq = body.indexOf("=");
      if (eq >= 0) {
        args[body.slice(0, eq)] = body.slice(eq + 1);
      } else {
        args[body] = true;
      }
    } else {
      args._.push(a);
    }
  }
  return args;
}

function findGodotExecutable(explicitPath) {
  if (explicitPath && fs.existsSync(explicitPath)) return explicitPath;
  const candidates = [
    process.env.GODOT_BIN,
    "C:\\GodotEngine\\Godot_v4.7.2-stable_win64_console.exe",
    "C:\\GodotEngine\\Godot_v4.7.2-stable_win64.exe",
    "C:\\GodotEngine\\godot_console.exe",
    "C:\\GodotEngine\\godot.exe",
  ].filter(Boolean);
  for (const c of candidates) {
    if (fs.existsSync(c)) return c;
  }
  // Scan C:\GodotEngine if it exists
  if (fs.existsSync("C:\\GodotEngine")) {
    const entries = fs.readdirSync("C:\\GodotEngine");
    const consoleExe = entries.find((e) => /console\.exe$/i.test(e));
    if (consoleExe) return path.join("C:\\GodotEngine", consoleExe);
    const anyExe = entries.find((e) => /\.exe$/i.test(e));
    if (anyExe) return path.join("C:\\GodotEngine", anyExe);
  }
  return "godot";
}

function buildJobs(args) {
  const suite = String(args.suite || "overview");
  const scale = Math.max(0.05, Number(args.scale || 1.0));
  const dt = Number(args.dt || 0.05);
  const seedBase = Number(args["seed-start"] || 10000);
  const jobs = [];
  let nextSeed = seedBase;

  const scaled = (n) => Math.max(1, Math.round(n * scale));

  if (suite === "custom") {
    const runs = Number(args.runs || 100);
    const chars = args.character === "all" ? CHARACTERS : [String(args.character || "ricochet_master")];
    const skill = String(args.skill || "average");
    const build = String(args.build || "synergy");
    for (const c of chars) {
      for (let i = 0; i < runs; i++) {
        jobs.push({ seed: nextSeed++, character: c, skill, build, dt, tag: "custom" });
      }
    }
    return jobs;
  }

  // Overview / Quick suite
  const isQuick = suite === "quick";
  const nNovice = isQuick ? 10 : scaled(50);
  const nAverage = isQuick ? 25 : scaled(100);
  const nOptimal = isQuick ? 15 : scaled(50);
  const nArchetype = isQuick ? 5 : scaled(15);
  const nMonoPerChar = isQuick ? 3 : scaled(10);

  // 1. Skill x Character matrix (synergy build)
  for (const c of CHARACTERS) {
    for (let i = 0; i < nNovice; i++) {
      jobs.push({ seed: nextSeed++, character: c, skill: "novice", build: "synergy", dt, tag: "core_skill" });
    }
    for (let i = 0; i < nAverage; i++) {
      jobs.push({ seed: nextSeed++, character: c, skill: "average", build: "synergy", dt, tag: "core_skill" });
    }
    for (let i = 0; i < nOptimal; i++) {
      jobs.push({ seed: nextSeed++, character: c, skill: "optimal", build: "synergy", dt, tag: "core_skill" });
    }
  }

  // 2. Build archetype comparison (average skill across all 4 characters)
  for (const b of ["random", "dps", "tank", "economy"]) {
    for (const c of CHARACTERS) {
      for (let i = 0; i < nArchetype; i++) {
        jobs.push({ seed: nextSeed++, character: c, skill: "average", build: b, dt, tag: "build_archetype" });
      }
    }
  }

  // 3. Mono-weapon benchmark (all 6 weapons evenly across all 4 characters, average skill)
  for (const w of WEAPONS) {
    for (const c of CHARACTERS) {
      for (let i = 0; i < nMonoPerChar; i++) {
        jobs.push({ seed: nextSeed++, character: c, skill: "average", build: `mono:${w}`, dt, tag: "mono_weapon" });
      }
    }
  }

  return jobs;
}

function runWorker(godotBin, workerId, jobsChunk, tmpDir) {
  return new Promise((resolve, reject) => {
    const jobsFile = path.join(tmpDir, `jobs_${workerId}.json`);
    const outFile = path.join(tmpDir, `out_${workerId}.jsonl`);
    fs.writeFileSync(jobsFile, JSON.stringify(jobsChunk), "utf8");

    const proc = spawn(
      godotBin,
      [
        "--headless",
        "--path",
        PROJECT_ROOT,
        "scenes/sim_runner.tscn",
        "--",
        `--jobs-file=${jobsFile}`,
        `--out=${outFile}`,
      ],
      { stdio: ["ignore", "pipe", "pipe"] }
    );

    let stdout = "";
    let stderr = "";
    proc.stdout.on("data", (d) => (stdout += d.toString()));
    proc.stderr.on("data", (d) => (stderr += d.toString()));
    proc.on("error", reject);
    proc.on("close", (code) => {
      if (code !== 0) {
        reject(new Error(`Worker ${workerId} failed (exit ${code}):\n${stderr}\n${stdout}`));
        return;
      }
      resolve({ workerId, outFile, stdout: stdout.trim() });
    });
  });
}

// =========================================================================
// STATISTICAL HELPERS & AGGREGATION
// =========================================================================
const avg = (arr) => (arr.length ? arr.reduce((a, b) => a + b, 0) / arr.length : 0);
const median = (arr) => {
  if (!arr.length) return 0;
  const s = [...arr].sort((a, b) => a - b);
  const m = Math.floor(s.length / 2);
  return s.length % 2 ? s[m] : (s[m - 1] + s[m]) / 2;
};
const pct = (num, den) => (den > 0 ? (num / den) * 100 : 0);
const f1 = (x) => Number(x).toFixed(1);
const f2 = (x) => Number(x).toFixed(2);

function summarizeGroup(runs) {
  const n = runs.length;
  if (!n) return null;
  const wins = runs.filter((r) => r.victory);
  const reachedBoss = runs.filter((r) => r.reached_boss);
  const bossDeaths = reachedBoss.filter((r) => !r.victory);
  return {
    runs: n,
    wins: wins.length,
    winrate_pct: Number(f1(pct(wins.length, n))),
    reached_boss: reachedBoss.length,
    boss_reach_pct: Number(f1(pct(reachedBoss.length, n))),
    boss_kill_given_reach_pct: Number(f1(pct(wins.length, reachedBoss.length))),
    avg_wave: Number(f2(avg(runs.map((r) => r.wave_reached)))),
    median_wave: Number(f1(median(runs.map((r) => r.wave_reached)))),
    avg_level: Number(f1(avg(runs.map((r) => r.level)))),
    avg_spores: Math.round(avg(runs.map((r) => r.spores_earned))),
    avg_spores_left: Math.round(avg(runs.map((r) => r.spores_left))),
    avg_dmg_taken: Math.round(avg(runs.map((r) => r.damage_taken))),
    avg_max_hp: Math.round(avg(runs.map((r) => r.final_stats.max_hp))),
    avg_boss_time_win: wins.length ? Number(f1(avg(wins.map((r) => r.boss_time)))) : null,
    avg_boss_hp_left_loss: bossDeaths.length ? Number(f1(avg(bossDeaths.map((r) => r.boss_hp_pct_left * 100)))) : null,
  };
}

function analyzeRuns(runs, meta) {
  const core = runs.filter((r) => r.tag === "core_skill");
  const coreOrAll = core.length ? core : runs;

  // 1. By Skill (synergy)
  const bySkill = {};
  for (const sk of ["novice", "average", "optimal"]) {
    const sub = coreOrAll.filter((r) => r.skill === sk);
    if (sub.length) bySkill[sk] = summarizeGroup(sub);
  }

  // 2. By Character x Skill
  const byChar = {};
  for (const c of CHARACTERS) {
    byChar[c] = {};
    for (const sk of ["novice", "average", "optimal"]) {
      const sub = coreOrAll.filter((r) => r.character === c && r.skill === sk);
      if (sub.length) byChar[c][sk] = summarizeGroup(sub);
    }
    const allC = coreOrAll.filter((r) => r.character === c);
    if (allC.length) byChar[c].all = summarizeGroup(allC);
  }

  // 3. By Build Policy (average skill)
  const byBuild = {};
  for (const b of ["random", "synergy", "dps", "tank", "economy"]) {
    const sub = runs.filter((r) => r.skill === "average" && r.build === b);
    if (sub.length) byBuild[b] = summarizeGroup(sub);
  }

  // 4. Mono-Weapon Benchmark
  const byMonoWeapon = {};
  for (const w of WEAPONS) {
    const sub = runs.filter((r) => r.build === `mono:${w}`);
    if (sub.length) {
      const base = summarizeGroup(sub);
      const totalDmg = avg(sub.map((r) => Object.values(r.damage_by_weapon || {}).reduce((a, b) => a + b, 0)));
      const avgTime = avg(sub.map((r) => Math.max(1, r.time_played)));
      byMonoWeapon[w] = {
        ...base,
        avg_dps: Math.round(totalDmg / Math.max(1, avgTime)),
        avg_kills: Math.round(avg(sub.map((r) => r.kills))),
      };
    }
  }

  // 5. Weapon performance inside general (non-mono) runs
  const nonMono = runs.filter((r) => !String(r.build).startsWith("mono:") && r.skill !== "novice");
  const generalBaselineWave = avg(nonMono.map((r) => r.wave_reached));
  const generalBaselineWin = pct(nonMono.filter((r) => r.victory).length, nonMono.length);
  const weaponInGeneral = {};
  for (const w of WEAPONS) {
    const withW = nonMono.filter((r) => (r.final_weapons || []).some((fw) => fw.id === w));
    const dmgArr = withW.map((r) => Number((r.damage_by_weapon || {})[w] || 0));
    const wr = pct(withW.filter((r) => r.victory).length, withW.length);
    const aw = avg(withW.map((r) => r.wave_reached));
    weaponInGeneral[w] = {
      runs_with: withW.length,
      pick_pct: Number(f1(pct(withW.length, nonMono.length))),
      winrate_pct: Number(f1(wr)),
      winrate_delta: Number(f1(wr - generalBaselineWin)),
      avg_wave: Number(f2(aw)),
      wave_delta: Number(f2(aw - generalBaselineWave)),
      avg_damage: Math.round(avg(dmgArr)),
    };
  }

  // 6. Wave-by-Wave Death Funnel & Economy Curve (on average + optimal synergy runs)
  const funnelPool = coreOrAll.filter((r) => r.skill === "average" || r.skill === "optimal");
  const waveFunnel = [];
  for (let w = 1; w <= 10; w++) {
    const snaps = [];
    for (const r of funnelPool) {
      const s = (r.waves || []).find((x) => x.wave === w);
      if (s) snaps.push(s);
    }
    const entered = snaps.length;
    const survived = snaps.filter((s) => s.survived).length;
    const died = entered - survived;
    waveFunnel.push({
      wave: w,
      entered,
      died,
      death_pct_of_entered: Number(f1(pct(died, entered))),
      death_pct_of_all_runs: Number(f1(pct(died, funnelPool.length))),
      avg_min_hp_pct: Number(f1(avg(snaps.map((s) => s.min_hp_pct * 100)))),
      avg_dmg_taken: Number(f1(avg(snaps.map((s) => s.dmg_taken)))),
      median_spores_shop: Math.round(median(snaps.filter((s) => s.survived).map((s) => s.spores_entering_shop))),
      avg_weapons: Number(f2(avg(snaps.map((s) => s.weapons_count)))),
      avg_weapon_tier: Number(f2(avg(snaps.map((s) => s.avg_weapon_tier)))),
    });
  }

  // 7. Causes of Death & Damage Sources (all non-novice runs)
  const deathCounts = {};
  const dmgBySource = {};
  let totalDeaths = 0;
  let totalDmgTaken = 0;
  for (const r of funnelPool) {
    if (!r.victory && r.killed_by) {
      deathCounts[r.killed_by] = (deathCounts[r.killed_by] || 0) + 1;
      totalDeaths++;
    }
    for (const [src, val] of Object.entries(r.damage_taken_by_source || {})) {
      dmgBySource[src] = (dmgBySource[src] || 0) + Number(val);
      totalDmgTaken += Number(val);
    }
  }
  const topKillers = Object.entries(deathCounts)
    .sort((a, b) => b[1] - a[1])
    .map(([source, count]) => ({ source, count, pct_deaths: Number(f1(pct(count, totalDeaths))) }));
  const topDmgSources = Object.entries(dmgBySource)
    .sort((a, b) => b[1] - a[1])
    .map(([source, total]) => ({ source, total, pct_dmg: Number(f1(pct(total, totalDmgTaken))) }));

  // 8. Item Impact (on nonMono runs reaching Wave 4+, so late-game items aren't biased by early deaths)
  const itemPool = nonMono.filter((r) => r.wave_reached >= 4);
  const itemBaseWin = pct(itemPool.filter((r) => r.victory).length, itemPool.length);
  const itemBaseWave = avg(itemPool.map((r) => r.wave_reached));
  const itemMap = new Map();
  for (const r of itemPool) {
    for (const id of Object.keys(r.owned_items || {})) {
      if (!itemMap.has(id)) itemMap.set(id, []);
      itemMap.get(id).push(r);
    }
  }
  const itemImpact = [...itemMap.entries()]
    .map(([id, list]) => {
      const wr = pct(list.filter((r) => r.victory).length, list.length);
      const aw = avg(list.map((r) => r.wave_reached));
      return {
        id,
        runs_with: list.length,
        pick_pct: Number(f1(pct(list.length, itemPool.length))),
        winrate_pct: Number(f1(wr)),
        winrate_delta: Number(f1(wr - itemBaseWin)),
        avg_wave: Number(f2(aw)),
        wave_delta: Number(f2(aw - itemBaseWave)),
      };
    })
    .filter((x) => x.runs_with >= 10)
    .sort((a, b) => b.wave_delta - a.wave_delta);

  return {
    meta,
    overall: summarizeGroup(runs),
    by_skill: bySkill,
    by_character: byChar,
    by_build: byBuild,
    by_mono_weapon: byMonoWeapon,
    weapon_in_general: weaponInGeneral,
    wave_funnel: waveFunnel,
    top_killers: topKillers,
    top_damage_sources: topDmgSources,
    item_impact: itemImpact,
  };
}

function renderMarkdown(summary) {
  const lines = [];
  lines.push(`# Balance Simulation Report — Corridor Pit`);
  lines.push(``);
  lines.push(`- **Total runs**: ${summary.meta.total_runs} | **Workers**: ${summary.meta.workers} | **Elapsed**: ${summary.meta.elapsed_sec}s | **dt**: ${summary.meta.dt}s`);
  lines.push(`- **Overall**: Boss Reach **${summary.overall.boss_reach_pct}%** (${summary.overall.reached_boss}/${summary.overall.runs}) | Victory **${summary.overall.winrate_pct}%** (${summary.overall.wins}/${summary.overall.runs}) | Avg Wave **${summary.overall.avg_wave}**`);
  lines.push(``);

  lines.push(`## 1. Skill Tiers (Synergy Build, All 4 Characters)`);
  lines.push(`| Skill | Runs | Reach Boss % | Winrate % | Boss Kill (if reached) | Avg Wave | Median Wave | Avg Boss Time (Win) | Avg Boss HP Left (Loss) |`);
  lines.push(`|---|---:|---:|---:|---:|---:|---:|---:|---:|`);
  for (const [sk, d] of Object.entries(summary.by_skill)) {
    lines.push(`| ${sk} | ${d.runs} | ${d.boss_reach_pct}% | **${d.winrate_pct}%** | ${d.boss_kill_given_reach_pct}% | ${d.avg_wave} | ${d.median_wave} | ${d.avg_boss_time_win ?? "—"}s | ${d.avg_boss_hp_left_loss ?? "—"}% |`);
  }
  lines.push(``);

  lines.push(`## 2. Characters (Average vs Optimal Skill, Synergy Build)`);
  lines.push(`| Character | Avg Skill: Reach Boss | Avg Skill: Winrate | Avg Wave (Avg) | Optimal: Reach Boss | Optimal: Winrate | Avg Wave (Opt) | Avg Spores | Avg Max HP |`);
  lines.push(`|---|---:|---:|---:|---:|---:|---:|---:|---:|`);
  for (const c of CHARACTERS) {
    const a = summary.by_character[c]?.average;
    const o = summary.by_character[c]?.optimal;
    if (!a && !o) continue;
    lines.push(`| \`${c}\` | ${a ? a.boss_reach_pct + "%" : "—"} | **${a ? a.winrate_pct + "%" : "—"}** | ${a ? a.avg_wave : "—"} | ${o ? o.boss_reach_pct + "%" : "—"} | **${o ? o.winrate_pct + "%" : "—"}** | ${o ? o.avg_wave : "—"} | ${a ? a.avg_spores : "—"} | ${a ? a.avg_max_hp : "—"} |`);
  }
  lines.push(``);

  if (Object.keys(summary.by_build).length) {
    lines.push(`## 3. Build Policies (Average Skill, All 4 Characters)`);
    lines.push(`| Build Policy | Runs | Reach Boss % | Winrate % | Avg Wave | Avg Spores | Spores Left | Avg Max HP | Avg Dmg Taken |`);
    lines.push(`|---|---:|---:|---:|---:|---:|---:|---:|---:|`);
    for (const [b, d] of Object.entries(summary.by_build)) {
      lines.push(`| \`${b}\` | ${d.runs} | ${d.boss_reach_pct}% | **${d.winrate_pct}%** | ${d.avg_wave} | ${d.avg_spores} | ${d.avg_spores_left} | ${d.avg_max_hp} | ${d.avg_dmg_taken} |`);
    }
    lines.push(``);
  }

  if (Object.keys(summary.by_mono_weapon).length) {
    lines.push(`## 4. Mono-Weapon Benchmark (Average Skill, Evenly Across 4 Heroes)`);
    lines.push(`| Weapon | Runs | Reach Boss % | Winrate % | Avg Wave | Avg DPS | Avg Kills | Boss HP Left (Loss) |`);
    lines.push(`|---|---:|---:|---:|---:|---:|---:|---:|`);
    const sortedW = Object.entries(summary.by_mono_weapon).sort((a, b) => b[1].avg_wave - a[1].avg_wave);
    for (const [w, d] of sortedW) {
      lines.push(`| \`${w}\` | ${d.runs} | ${d.boss_reach_pct}% | **${d.winrate_pct}%** | ${d.avg_wave} | ${d.avg_dps} | ${d.avg_kills} | ${d.avg_boss_hp_left_loss ?? "—"}% |`);
    }
    lines.push(``);
  }

  lines.push(`## 5. Weapon Impact in General Runs (Non-Mono, Avg+Opt)`);
  lines.push(`| Weapon | Pick % | Winrate % | Winrate Δ | Avg Wave | Wave Δ | Avg Total Dmg |`);
  lines.push(`|---|---:|---:|---:|---:|---:|---:|`);
  for (const [w, d] of Object.entries(summary.weapon_in_general).sort((a, b) => b[1].wave_delta - a[1].wave_delta)) {
    const wd = d.wave_delta >= 0 ? `+${d.wave_delta}` : `${d.wave_delta}`;
    const wrd = d.winrate_delta >= 0 ? `+${d.winrate_delta}%` : `${d.winrate_delta}%`;
    lines.push(`| \`${w}\` | ${d.pick_pct}% | ${d.winrate_pct}% | ${wrd} | ${d.avg_wave} | ${wd} | ${d.avg_damage} |`);
  }
  lines.push(``);

  lines.push(`## 6. Wave-by-Wave Death Funnel & Economy Curve (Avg + Opt Synergy)`);
  lines.push(`| Wave | Entered | Died Here | Death % (of entered) | Avg Min HP % | Avg Dmg Taken | Median Spores → Shop | Avg Weapons | Avg Tier |`);
  lines.push(`|---:|---:|---:|---:|---:|---:|---:|---:|---:|`);
  for (const wf of summary.wave_funnel) {
    lines.push(`| ${wf.wave}${wf.wave === 10 ? " (Boss)" : ""} | ${wf.entered} | ${wf.died} | **${wf.death_pct_of_entered}%** | ${wf.avg_min_hp_pct}% | ${wf.avg_dmg_taken} | ${wf.median_spores_shop} | ${wf.avg_weapons} | ${wf.avg_weapon_tier} |`);
  }
  lines.push(``);

  lines.push(`## 7. Top Killers & Damage Sources (Avg + Opt Synergy)`);
  lines.push(`| Source | Killing Blows | % of Deaths | Total Damage Share |`);
  lines.push(`|---|---:|---:|---:|`);
  const dmgMap = Object.fromEntries(summary.top_damage_sources.map((x) => [x.source, x.pct_dmg]));
  for (const k of summary.top_killers.slice(0, 10)) {
    lines.push(`| \`${k.source}\` | ${k.count} | ${k.pct_deaths}% | ${dmgMap[k.source] ?? 0}% |`);
  }
  lines.push(``);

  if (summary.item_impact.length) {
    lines.push(`## 8. Item Impact Ranking (Wave 4+ Non-Mono Runs, Sorted by Wave Δ)`);
    lines.push(`| Item | Pick % (n) | Winrate % | Winrate Δ | Avg Wave | Wave Δ |`);
    lines.push(`|---|---:|---:|---:|---:|---:|`);
    for (const it of summary.item_impact) {
      const wd = it.wave_delta >= 0 ? `+${it.wave_delta}` : `${it.wave_delta}`;
      const wrd = it.winrate_delta >= 0 ? `+${it.winrate_delta}%` : `${it.winrate_delta}%`;
      lines.push(`| \`${it.id}\` | ${it.pick_pct}% (${it.runs_with}) | ${it.winrate_pct}% | ${wrd} | ${it.avg_wave} | ${wd} |`);
    }
    lines.push(``);
  }

  return lines.join("\n");
}

function runDiff(basePath, currPath) {
  const base = JSON.parse(fs.readFileSync(basePath, "utf8"));
  const curr = JSON.parse(fs.readFileSync(currPath, "utf8"));
  const fmtDelta = (a, b, suffix = "") => {
    const d = Number(b) - Number(a);
    const sign = d >= 0 ? "+" : "";
    return `${a}${suffix} -> ${b}${suffix} (${sign}${d.toFixed(1)}${suffix})`;
  };
  console.log(`\n=== BALANCE DIFF: ${path.basename(basePath)} vs ${path.basename(currPath)} ===\n`);
  console.log("Skills:");
  for (const sk of ["novice", "average", "optimal"]) {
    if (base.by_skill[sk] && curr.by_skill[sk]) {
      console.log(`  ${sk.padEnd(8)} Winrate: ${fmtDelta(base.by_skill[sk].winrate_pct, curr.by_skill[sk].winrate_pct, "%")} | BossReach: ${fmtDelta(base.by_skill[sk].boss_reach_pct, curr.by_skill[sk].boss_reach_pct, "%")} | AvgWave: ${fmtDelta(base.by_skill[sk].avg_wave, curr.by_skill[sk].avg_wave)}`);
    }
  }
  console.log("\nCharacters (average):");
  for (const c of CHARACTERS) {
    const a = base.by_character[c]?.average;
    const b = curr.by_character[c]?.average;
    if (a && b) {
      console.log(`  ${c.padEnd(16)} Winrate: ${fmtDelta(a.winrate_pct, b.winrate_pct, "%")} | AvgWave: ${fmtDelta(a.avg_wave, b.avg_wave)}`);
    }
  }
  console.log("\nMono-Weapons:");
  for (const w of WEAPONS) {
    const a = base.by_mono_weapon[w];
    const b = curr.by_mono_weapon[w];
    if (a && b) {
      console.log(`  ${w.padEnd(12)} Winrate: ${fmtDelta(a.winrate_pct, b.winrate_pct, "%")} | AvgWave: ${fmtDelta(a.avg_wave, b.avg_wave)} | DPS: ${fmtDelta(a.avg_dps, b.avg_dps)}`);
    }
  }
}

async function main() {
  const args = parseArgs(process.argv.slice(2));
  if (args.diff) {
    if (args._.length < 2) {
      console.error("Usage: node tools/balance_runner.mjs --diff <base_summary.json> <curr_summary.json>");
      process.exit(1);
    }
    runDiff(args._[0], args._[1]);
    return;
  }

  const godotBin = findGodotExecutable(args.godot);
  const jobs = buildJobs(args);
  const cpuCount = os.cpus().length;
  const workers = Math.max(1, Math.min(jobs.length, Number(args.workers || Math.min(12, Math.max(2, cpuCount - 2)))));

  fs.mkdirSync(RESULTS_DIR, { recursive: true });
  const stamp = String(args.name || new Date().toISOString().replace(/[:.]/g, "-").slice(0, 19));
  const tmpDir = path.join(RESULTS_DIR, `_tmp_${stamp}`);
  fs.mkdirSync(tmpDir, { recursive: true });

  console.log(`Starting balance suite: ${jobs.length} runs across ${workers} parallel Godot workers...`);
  console.log(`Godot: ${godotBin}`);

  // Distribute jobs round-robin so every worker gets a balanced mix of short/long runs
  const chunks = Array.from({ length: workers }, () => []);
  jobs.forEach((j, idx) => chunks[idx % workers].push(j));

  const t0 = Date.now();
  const workerResults = await Promise.all(
    chunks.map((chunk, i) => runWorker(godotBin, i, chunk, tmpDir))
  );
  const elapsedSec = Number(((Date.now() - t0) / 1000).toFixed(2));

  // Merge JSONL
  const runs = [];
  const mergedPath = path.join(RESULTS_DIR, `${stamp}_runs.jsonl`);
  const mergedLines = [];
  for (const wr of workerResults) {
    const content = fs.readFileSync(wr.outFile, "utf8");
    for (const line of content.split(/\r?\n/)) {
      if (!line.trim()) continue;
      mergedLines.push(line);
      runs.push(JSON.parse(line));
    }
  }
  fs.writeFileSync(mergedPath, mergedLines.join("\n") + "\n", "utf8");
  fs.rmSync(tmpDir, { recursive: true, force: true });

  const summary = analyzeRuns(runs, {
    suite: String(args.suite || "overview"),
    total_runs: runs.length,
    workers,
    dt: Number(args.dt || 0.05),
    elapsed_sec: elapsedSec,
    timestamp: new Date().toISOString(),
  });

  const summaryPath = path.join(RESULTS_DIR, `${stamp}_summary.json`);
  const reportPath = path.join(RESULTS_DIR, `${stamp}_report.md`);
  fs.writeFileSync(summaryPath, JSON.stringify(summary, null, 2), "utf8");
  const md = renderMarkdown(summary);
  fs.writeFileSync(reportPath, md, "utf8");

  console.log(`\nCompleted ${runs.length} runs in ${elapsedSec}s (${(runs.length / Math.max(0.1, elapsedSec)).toFixed(1)} runs/sec)!`);
  console.log(`Report : ${reportPath}`);
  console.log(`Summary: ${summaryPath}`);
  console.log(`Raw    : ${mergedPath}\n`);
  console.log(md);
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
