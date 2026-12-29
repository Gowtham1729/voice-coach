// Agents sharing a ticket are one task. That, not the agent, is what a person follows.
const model = /^(opus|sonnet|haiku|fable|claude|gpt|codex|gemini|grok)\b[\s\w.-]*$/i;
const parts = name => name.split(/\s+·\s+/).filter(p => p && !model.test(p));

// The short form of an update: no commit hashes, and tasks instead of terminal addresses.
// Opening a task shows the text as it was written.
export function plain(text, names) {
  return text.replace(/\s+(?:(?:at|on|from|to)\s+)?(?=[a-f]*\d)(?=\d*[a-f])[a-f0-9]{7,40}\b/g, "")
    .replace(/\bt\d[0-9a-z]*\b/g, address => names.get(address) || address);
}

function commonName(members) {
  const count = new Map();
  for (const { b } of members) {
    const name = parts(b.name)[0] || b.name;
    count.set(name, (count.get(name) || 0) + 1);
  }
  return [...count].sort((x,y) => y[1] - x[1] || x[0].localeCompare(y[0]))[0][0];
}

function section(task) {
  if (task.asks.length) return "needs";
  if (!task.ticket) return "quiet"; // Helpers such as the orchestrator, not work to follow.
  const states = task.members.map(m => m.b.state);
  if (states.some(s => s === "working" || s === "queued")) return "moving";
  return states.includes("done") ? "replied" : "quiet";
}

// Sections keep ticket order, so rows don't jump about as agents post updates.
export function tasks(list) {
  const groups = new Map();
  for (const m of list) {
    const key = m.b.ticket || m.a.address;
    groups.set(key, [...(groups.get(key) || []), m]);
  }
  const result = { needs:[], moving:[], replied:[], quiet:[] };
  for (const [key, members] of groups) {
    members.sort((x,y) => (y.b.time || 0) - (x.b.time || 0));
    const ticket = members[0].b.ticket;
    const name = ticket ? commonName(members) : parts(members[0].b.name).join(" · ") || members[0].b.name;
    for (const m of members) m.role = parts(m.b.name).filter(p => p !== name).join(" · ");
    const troubles = members.flatMap(m => m.b.rows.filter(r => r.tone === "bad" || r.label === "Waiting"));
    const task = { key, ticket, name, members, lead:members[0].b, asks:members.filter(m => m.b.ask),
      trouble:troubles.find(r => r.tone === "bad") || troubles[0] };
    result[section(task)].push(task);
  }
  const number = task => Number(task.ticket?.match(/\d+/)?.[0] ?? Infinity);
  for (const rows of Object.values(result)) rows.sort((x,y) => number(x) - number(y) || x.name.localeCompare(y.name));
  return result;
}
