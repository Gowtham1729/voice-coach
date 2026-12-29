// Herdr reports the state of a conversation. A reply is not a delivery.
export const states = {
  blocked: "Needs you", working: "Working", done: "Replied", idle: "Idle"
};
const rank = { blocked:0, working:1, done:2, idle:3 };

// One project can have multiple Herdr spaces (for example, the chat interface).
export function roster(agents, spaces) {
  const active = spaces.find(s => s.active);
  if (!active) return [];
  const ids = new Set(spaces.filter(s => s.machine === active.machine && s.name === active.name).map(s => s.id));
  return agents.filter(a => ids.has(a.space)).sort((a,b) =>
    (rank[a.status] ?? 4) - (rank[b.status] ?? 4) ||
    (b.seq || 0) - (a.seq || 0));
}

export function age(seconds) {
  if (!Number.isFinite(seconds)) return "—";
  const m = Math.floor(Math.max(0, seconds) / 60);
  if (m < 1) return "<1m";
  if (m < 60) return m + "m";
  if (m < 1440) return Math.floor(m / 60) + "h " + (m % 60) + "m";
  return Math.floor(m / 1440) + "d";
}

export const labels = { sim:"Simulator", iphone:"iPhone", cloud:"Cloud", path:"Build folder" };
const warnings = {
  quarantined: "Owner left · slot held", owner_unconfirmed: "Check owner",
  token_not_collected: "Unclaimed", owner_idle: "Owner idle", old: "Long wait or run"
};
export const issue = row => (row.flags || []).map(flag => warnings[flag] || String(flag)).join(" · ") ||
  (row.stuck || row.old ? "Check request" : "");

export function parse(result, now) {
  if (!result || result.code !== 0) return { error: "Queue unavailable" };
  let data;
  try { data = JSON.parse(result.stdout); } catch { return { error:"Invalid queue response" }; }
  if (data?.schema_version !== 1) return { error:"Unsupported queue version" };
  if (data.queue === "not_created") return { error:"Queue hasn't started" };
  if (data.queue !== "ready" || !Array.isArray(data.resources)) return { error:"Queue unavailable" };
  const time = Date.parse(data.generated_at);
  if (!Number.isFinite(time) || Math.abs(now - time) > 60000) return { error:"Queue data is stale" };
  const groups = Object.keys(labels).map(k => data.resources.find(g => g?.kind === k));
  if (!groups.every(g => g && typeof g.open === "boolean" && Array.isArray(g.holders) &&
    Array.isArray(g.queue) && g.in_use === g.holders.length &&
    (g.capacity === null ? g.kind === "cloud" : Number.isInteger(g.capacity) && g.capacity > 0 && g.capacity <= 1000) &&
    [...g.holders, ...g.queue].every(r => typeof r?.terminal === "string" &&
      typeof r.ticket === "string" && Array.isArray(r.flags)))) return { error:"Incomplete queue snapshot" };
  const rev = data.phone?.revision;
  return { time, groups, revision: typeof rev === "string" && /^[a-f0-9]{40}$/i.test(rev) ? rev.slice(0,7) : null };
}

export function slots(snapshot) {
  const rows = [];
  for (const g of snapshot.groups) {
    const name = labels[g.kind];
    const paused = !g.open || g.capacity == null;
    const extra = g.kind === "iphone" ? "Build " + (snapshot.revision || "unknown") : "";
    const folder = r => g.kind === "path" ? String(r.path || "").split("/").filter(Boolean).pop() : "";
    function add(title, row) {
      const state = row ? (paused ? "Held · paused" : "In use") :
        g.capacity == null ? "Unconfigured" : paused ? "Paused" : g.queue.length ? "Pending" :
        g.kind === "path" ? "No holds" : "Available";
      rows.push({ title, state, paused, row, extra: row ? folder(row) || extra : extra });
    }
    if (g.kind === "sim") {
      for (let n = 1; n <= g.capacity; n++) {
        add(name + " " + n, g.holders.find(r => r.slot === "sim-" + n));
      }
      for (const r of g.holders) {
        if (!rows.some(v => v.row === r)) add(r.slot || name, r);
      }
    } else {
      if (!g.holders.length) add(name);
      for (const r of g.holders) add(name, r);
    }
    for (const row of g.queue) {
      rows.push({title:name + " · #" + row.place, state:paused ? "Paused" : "Waiting",
        row, paused, waiting:true, extra:folder(row)});
    }
  }
  return rows;
}
