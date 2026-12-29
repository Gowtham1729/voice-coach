// Turns Herdr's agent state, labels, the device queue, Git and GitHub into one short brief per task.
// Every line needs a source. With no source the line is left out, never guessed.
import { age, labels, states } from "./status.js";

const secrets = [
  [/(\bhttps?:\/\/)[^\s/@]+@/gi, "$1"],
  [/(\bhttps?:\/\/[^\s?#]+)[?#]\S*/gi, "$1"],
  [/[\w.+-]+@[\w-]+(?:\.[\w-]+)+/g, "[email]"],
  [/\b(?:sk|rk|pk)[-_][\w-]{12,}|\bgh[oprsu]_\w{16,}|\bgithub_pat_\w{16,}|\bxox[a-z]-[\w-]{10,}|\bAKIA[A-Z0-9]{12,}|\blin_\w{16,}|\bAIza[\w-]{20,}|\beyJ[\w-]{8,}\.[\w.-]+/g, "[secret]"],
  [/\b(bearer|(?:api|access|secret|private)[-_ ]?key|token|passwo?r?d|secret)(["']?\s*[:=]\s*|\s+(?=[\w+/.-]*\d))["']?[^\s"',;]{6,}/gi, "$1 [secret]"],
  [/\b[0-9A-F]{8}-(?:[0-9A-F]{16}|[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{4}-[0-9A-F]{12})\b/gi, "[id]"],
  [/\b(?=[\w+-]*[a-z])(?=[\w+-]*[A-Z])(?=[\w+-]*\d)[\w+-]{32,}={0,2}/g, "[secret]"],
  [/(?:\/Users|\/home)\/[^\s/]+/g, "~"]
];

export function clean(value, max = 220) {
  if (typeof value !== "string") return "";
  let text = value.replace(/[\u0000-\u001f\u007f-\u009f\u200b-\u200f\u2028-\u202e\u2066-\u2069]+/g, " ");
  for (const [find, put] of secrets) text = text.replace(find, put);
  text = text.replace(/\s+/g, " ").trim();
  return text.length > max ? text.slice(0, max - 1).trimEnd() + "…" : text;
}

// Evidence opens in the browser, so only the two places this project keeps it.
export function evidence(url) {
  const match = /^https:\/\/(github\.com\/Gowtham1729\/voice-coach|linear\.app)\/[\w./-]+(?=$|[?#])/.exec(url || "");
  return match && !match[0].includes("..") ? match[0] : null;
}

// A file or folder in the main checkout's two review folders. `open` runs apps and scripts, so only
// plain folders and files that are for looking at.
export function localEvidence(text, root) {
  if (typeof text !== "string" || !root) return null;
  const path = text.startsWith(root + "/") ? text.slice(root.length + 1) : text;
  if (!/^build\/(?:design|reviews)(?:\/[\w][\w.-]*)+\/?$/.test(path) || path.includes("..")) return null;
  const parts = path.split("/").filter(Boolean), last = parts.at(-1);
  if (parts.slice(0,-1).some(p => /\.\w+$/.test(p))) return null;
  if (last.includes(".") && !/\.(?:html|md|txt|pdf|png|jpe?g|gif|webp|svg|mp4|mov)$/i.test(last)) return null;
  return { path:root + "/" + parts.join("/"), label:clean(parts.slice(2).slice(-2).join("/"), 44) };
}

const hex = s => typeof s === "string" && /^[a-f0-9]{40}$/i.test(s);
const failed = { FAILURE:"failed", ERROR:"failed", TIMED_OUT:"timed out", STARTUP_FAILURE:"didn't start",
  ACTION_REQUIRED:"needs approval", CANCELLED:"cancelled", STALE:"went stale" };

export function parsePulls(result, now) {
  if (!result || result.code !== 0) return { error:"CI unavailable" };
  let data;
  try { data = JSON.parse(result.stdout); } catch { return { error:"CI unavailable" }; }
  if (!Array.isArray(data)) return { error:"CI unavailable" };
  return { time:now, list:data.filter(p => Number.isInteger(p?.number) && hex(p.headRefOid)) };
}

// `git for-each-ref`: branches with commits that main doesn't have.
export function parseBranches(result) {
  const map = new Map();
  if (!result || result.code !== 0) return map;
  for (const text of result.stdout.split("\n")) {
    const [name, sha, time, ...subject] = text.split("\t");
    if (hex(sha) && Number(time)) map.set(name, { sha, time:Number(time), subject:subject.join(" ") });
  }
  return map;
}

export function pull(list, note, branch) {
  const cited = /(?:\bPR\s*#?|\/pull\/)(\d+)\b/i.exec(note)?.[1];
  if (cited) return list.find(p => p.number === Number(cited));
  const mine = branch && branch !== "main" ? list.filter(p => p.headRefName === branch) : [];
  return mine.find(p => p.state === "OPEN") || mine[0];
}

// The checks GitHub reports for the PR's current head, and only for that commit.
export function checks(p, now) {
  const sha = p.headRefOid.slice(0,7);
  if (p.state === "MERGED" || p.state === "CLOSED")
    return { text:"PR #" + p.number + " " + p.state.toLowerCase() + " at " + sha, tone:"muted" };
  const parts = { bad:[], running:[], queued:[], passed:[], skipped:[] };
  let url = null, last = 0;
  for (const c of p.statusCheckRollup || []) {
    const name = clean(c.name || c.context, 40) || "check";
    const end = c.conclusion || (c.status ? "" : c.state) || "";
    const start = Date.parse(c.startedAt), done = Date.parse(c.completedAt);
    const time = start > 0 ? " " + age((now - start) / 1000) : "";
    if (end === "SUCCESS") parts.passed.push(name);
    else if (end === "SKIPPED" || end === "NEUTRAL") parts.skipped.push(name);
    else if (failed[end]) {
      parts.bad.push(name + " " + failed[end]);
      url ||= evidence(c.detailsUrl || c.targetUrl);
    } else if (c.status === "IN_PROGRESS") parts.running.push(name + " running" + time);
    else parts.queued.push(name + " queued");
    if (done > 0) last = Math.max(last, done);
  }
  const text = [...parts.bad, ...parts.running, ...parts.queued,
    parts.passed.length ? parts.passed.join(", ") + " passed" : "",
    parts.skipped.length ? parts.skipped.join(", ") + " skipped" : ""].filter(Boolean).join(" · ");
  let tone = "muted";
  if (parts.bad.length) tone = "bad";
  else if (parts.running.length || parts.queued.length) tone = "busy";
  else if (parts.passed.length) tone = "good";
  return { text:(text || "No checks reported") + " at " + sha, tone, url, last };
}

export function waiting(groups, address) {
  const rows = [];
  for (const g of groups || []) for (const r of g.queue) {
    if (r.terminal !== address || r.owner !== "live") continue;
    const holders = g.kind === "path" ? g.holders.filter(h => h.path === r.path) : g.holders;
    const who = holders.map(h => clean([h.ticket, h.terminal].filter(Boolean).join(" "), 40)).join(", ");
    let why = who && "held by " + who;
    if (!g.open || g.capacity == null) why = "queue paused";
    if (g.human?.on) why = who ? "held by " + who + ", then you" : "you have it";
    const what = { sim:"a simulator", iphone:"the iPhone", cloud:"a cloud run", path:"a build folder" }[g.kind];
    rows.push({ short:"Waiting for " + what + " · " + age(r.wait_seconds), text:[labels[g.kind] + " #" + r.place + " in line", why, age(r.wait_seconds)].filter(Boolean).join(" · ") });
  }
  return rows;
}

export function title(a) {
  const task = clean(a.tab_name || a.pane_name || a.address, 90);
  const ticket = task.match(/\bGOW-\d+\b/)?.[0];
  const name = ticket ? task.replace(ticket, "").replace(/^[ ·—-]+|[ ·—-]+$/g, "") : task;
  return { ticket, name:name || task };
}

export function brief({ agent, terminal, branch, groups, pulls, branches, root, now }) {
  const field = key => clean(terminal?.labels?.["fleet." + key]);
  const raw = Number(terminal?.labels?.["fleet.at"]);
  // Epoch seconds. A time in the future or in milliseconds is a mistake, not a fresh note.
  const at = raw > 0 && raw <= now / 1000 + 60 ? raw : null;
  const note = field("update"), next = field("next"), ask = field("decide");
  const message = clean(terminal?.report?.msg);
  const live = agent.status === "working" ? message : "";
  // Agents stamp their own notes. A turn or commit that started later shows a note is out of date.
  const old = Boolean(at) && agent.status === "working" && (agent.since || 0) / 1000 > at + 60;
  const commit = branch && branch !== "main" ? branches?.get(branch) : null;
  const committed = commit && (!note || !at || commit.time > at + 60);
  const queued = waiting(groups, agent.address);
  const blocked = agent.status === "blocked";
  const rows = [];
  // `short` is the line shown before a task is opened.
  const add = (label, text, tone = "text", short = label + ": " + text) => { if (text) rows.push({ label, text, tone, short }); };

  for (const w of queued) add("Waiting", w.text, "busy", w.short);
  add("Waiting", field("wait"), "busy");
  add("Tests", field("checks"));
  const pr = pull(pulls?.list || [], [note, next, field("link")].join(" "), branch);
  const ci = pr && checks(pr, now);
  if (ci) {
    const cited = pr.state === "OPEN" && note.includes("" + pr.number) &&
      note.match(/\b(?=[a-f]*\d)(?=\d*[a-f])[a-f0-9]{7,40}\b/)?.[0];
    const local = pr.state === "OPEN" && pr.headRefName === branch && commit?.sha;
    let moved = "";
    if (cited && !pr.headRefOid.startsWith(cited)) moved = " · note was for " + cited.slice(0,7);
    else if (local && local !== pr.headRefOid) moved = " · local branch is at " + local.slice(0,7);
    add("CI", ci.text + moved, ci.tone, "CI failed on PR #" + pr.number);
  }
  add("Next", next, "next");
  if (committed) add("Commit", commit.sha.slice(0,7));
  if (committed && note) add("Earlier", note, "muted");
  if (live && (!note || old)) add("Now", live, "muted");

  const given = terminal?.labels?.["fleet.link"], custom = evidence(given);
  const mentioned = [terminal?.labels?.["fleet.update"], terminal?.labels?.["fleet.next"]].join(" ")
    .match(/(?:^|[\s(])((?:\/[^\s]*\/)?build\/(?:design|reviews)\/[\w./-]*[\w/])/)?.[1];
  const file = localEvidence(given, root) || localEvidence(mentioned, root);
  const links = [];
  const link = (to, name, time) =>
    links.push({ ...to, name, label:name + (time > 0 ? " · " + age(now / 1000 - time) : "") });
  if (file) link({ path:file.path }, file.label, at);
  else if (custom) link({ url:custom }, custom.match(/\/pull\/(\d+)$/) ? "PR #" + custom.split("/").at(-1) : "Evidence", at);
  const page = ci?.url || evidence(pr?.url);
  if (page && page !== custom) link({ url:page }, ci.url ? "Failed run" : "PR #" + pr.number,
    ci.last ? ci.last / 1000 : Date.parse(pr.updatedAt) / 1000);
  let stamp = "";
  if (committed) stamp = age(now / 1000 - commit.time) + " ago";
  else if (note && !at) stamp = "Note has no time";
  else if (note) stamp = age(now / 1000 - at) + " ago" + (old ? " · before this turn" : "");
  return {
    ...title(agent),
    state: blocked ? "blocked" : queued.length ? "queued" : agent.status,
    ask: ask || (blocked ? message || "Waiting for your answer" : ""),
    asked: ask ? at : (agent.since || 0) / 1000 || null,
    headline: committed ? clean(commit.subject).replace(/^GOW-\d+[\s:·-]*/, "") : note,
    time: committed ? commit.time : note && at,
    stamp,
    rows,
    links
  };
}

export const stateName = key => key === "queued" ? "Queued" : states[key] || "Unknown";
