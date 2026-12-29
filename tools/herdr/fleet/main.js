import { View, div } from "gpui-kit";
import { Switch, h_flex, v_flex } from "gpui-base";
import { agents, checking, exec, focused, home, notify, panes, run, spaces, terminals, theme, window } from "herdr";
import { age, issue, parse, roster, slots } from "./status.js";
import { brief, clean, localEvidence, parseBranches, parsePulls, stateName } from "./brief.js";
import { source } from "./poll.js";
import { phoneSwitch } from "./phone.js";

// Prefer main once PR #163 lands. During the staged rollout use the verified queue copy.
const tools = () => ["", "build/worktrees/gow-20-device-queue/"].map(prefix =>
  project() + "/" + prefix + "scripts/device-queue");
const project = () => home() + "/Desktop/voice-coach";
const pullFields = "number,url,state,headRefName,headRefOid,updatedAt,statusCheckRollup";
const branchFormat = ["%(refname:short)","%(objectname)","%(committerdate:unix)","%(contents:subject)"].join("%09");
// Shared by every open Fleet tab. A lock left by a closed tab expires.
const queueSource = source(30000, {error:"Checking queue…"});
const codeSource = source(45000, {pulls:{}, branches:new Map()});
// Milliseconds between requests. Covered is slower, but still inside the limits for calling data stale.
const pace = {now:{queue:0, code:0}, shown:{queue:14000, code:60000}, covered:{queue:45000, code:120000}};
const line = (s, c, size=13) => div().text_size(size).text_color(c).truncate().child(s);
const dot = c => div().size(7).rounded(4).bg(c).flex_none();
const row = () => h_flex().items_center().gap(10).flex_none();
const column = () => v_flex().flex_1().min_w(0).gap(3);
const chip = (s, c) => line(s,c,12).font_semibold().px(8).py(3).rounded(5).bg(c + "19").flex_none();
const button = (e, id, click, t) => e.id(id).cursor_pointer().hover(h => h.bg(t.hover)).on_click(click);
const box = t => v_flex().flex_none().bg(t.surface).rounded(12).border(1).border_color(t.border).p(6);
const heading = (label, meta, t) => row().px(10).h(44).justify_between()
  .child(line(label,t.foreground,16).font_semibold()).child(line(meta,t.muted,12));
const empty = (label,t) => line(label, t.muted).px(10).py(15);

// The first installed queue script. Undefined when there is none.
async function queue(args, timeout) {
  for (const path of tools())
    if ((await exec("/bin/test", ["-x",path], {timeout:2000})).code === 0) return exec(path, args, {timeout});
}

async function loadQueue() {
  try {
    const result = await queue(["status","--json"], 9000);
    return result ? parse(result, Date.now()) : {error:"Awaiting rollout"};
  } catch { return {error:"Queue unavailable"}; }
}

// Shared by every open Fleet tab, like the sources above.
const phone = phoneSwitch({
  write: (on, changes) => queue(["human", on ? "on" : "off", "--expect", String(changes), "--json"], 20000),
  async read() {
    await queueSource.run(Date.now(), 0, loadQueue, true);
    return queueSource.value.human;
  },
  send: (terminal, text) => exec(home() + "/.local/bin/hc", ["send",terminal,text], {timeout:15000})
});

// One GitHub request and one Git call cover every task.
async function loadCode() {
  const [pulls, branches] = await Promise.all([
    exec("gh", ["pr","list","--state","all","--limit","30","--json",pullFields], {cwd:project(), timeout:20000}).catch(() => null),
    exec("git", ["for-each-ref","refs/heads","--no-merged=main","--format="+branchFormat], {cwd:project(), timeout:9000}).catch(() => null)
  ]);
  return {pulls:parsePulls(pulls, Date.now()), branches:parseBranches(branches)};
}

// Local evidence opens only if it still resolves inside the two review folders.
export async function openFile(path) {
  try {
    const real = (await exec("/bin/realpath", [path], {timeout:2000})).stdout.trim();
    if (localEvidence(real, project())?.path === real &&
      (await exec("/usr/bin/open", [real], {timeout:9000})).code === 0) return;
  } catch {}
  notify({title:"Evidence not found", body:clean(path), level:"warning"});
}

export default class Fleet extends View {
  init(_, cx) {
    this.width = 900;
    this.filter = "";
    if (checking()) return;
    this.poll(cx);
    cx.timer.every(5000, cx => {
      if (!this.selected()) return;
      this.poll(cx);
      cx.notify();
    });
  }

  // Whether the selected tab is a Fleet. Herdr doesn't tell a tab's mod which pane it is in,
  // so hidden copies pass too. The shared sources are what keep it to one poll.
  selected() {
    return panes().some(p => p.mod === "fleet" && p.tab === focused()?.tab);
  }

  local() {
    const current = spaces().find(s => s.active);
    return current?.machine == null && current?.name === "voice-coach";
  }

  poll(cx, force) {
    if (checking() || !this.local() || (!force && !this.selected())) return;
    const now = Date.now(), screen = window();
    // Visibility only sets the pace. A wrong answer can delay an update, never stop it.
    let every = screen?.visible || screen?.active ? pace.shown : pace.covered;
    if (force) every = pace.now;
    for (const [from, wait, load] of [[queueSource,every.queue,loadQueue],[codeSource,every.code,loadCode]])
      if (from.due(now, wait)) cx.spawn(async cx => { if (await from.run(now,wait,load)) cx.notify(); });
  }

  entry(b, a, t, now, linked) {
    const color = b.state === "queued" ? t.accent : a.status === "idle" ? t.muted : t[a.status] || t.muted;
    const tones = {ask:t.blocked, bad:t.blocked, busy:t.working, good:t.ansi2 || t.done, next:t.accent, muted:t.muted, text:t.foreground};
    const state = row().gap(6);
    if (b.state === "blocked" || b.state === "queued") state.child(chip(stateName(b.state),color));
    else state.child(line(stateName(b.state),t.muted,12));
    if (a.since) state.child(line(age((now-a.since)/1000),t.muted,12));
    const body = v_flex().flex_none().gap(5).rounded(7).px(10).py(10)
      .child(row().child(dot(color))
        .child(line([b.name,b.ticket].filter(Boolean).join("   ·   "),t.muted,12).font_semibold().flex_1().min_w(0))
        .child(state));
    const details = v_flex().pl(17).gap(4);
    details.child(b.headline ? div().text_size(14).text_color(t.foreground).font_semibold().child(b.headline)
      : line("No update shared yet",t.muted,14));
    for (const r of b.rows) details.child(h_flex().items_start().gap(10)
      .child(line(r.label,t.muted,12).w(50).flex_none())
      .child(div().flex_1().min_w(0).text_size(13).text_color(tones[r.tone]).child(r.text)));
    const foot = row().child(line([b.stamp, a.program?.name || a.app, a.address, linked].filter(Boolean).join("   ·   "),
      t.muted,12).flex_1().min_w(0));
    for (const [i,l] of b.links.entries()) foot.child(button(line(l.label+" ↗",t.accent,12).flex_none().rounded(5).px(4),
      "link-"+a.address+"-"+i, (_,cx) => {
        cx.stop_propagation();
        if (l.path) cx.spawn(() => openFile(l.path)); else cx.open_url(l.url);
      }, t));
    body.child(details.child(foot));
    return button(body, "agent-"+a.address, () => run("agent.focus", {terminal:a.address}), t);
  }

  // A press names the state it wants and the one it was looking at, so an out-of-date tab changes nothing.
  phoneControl(human, t, now) {
    const color = human.state === "ready" ? t.ansi2 || t.done : t.working;
    const {text, bad} = phone.note(human, now);
    const words = column().child(line("I'm using it",t.foreground,14));
    if (text) words.child(line(text,bad ? t.blocked : t.muted,12));
    const track = h_flex().flex_none().items_center().w(36).h(20).p(2).rounded(10).bg(human.on ? color : t.dim || t.muted);
    if (human.on) track.justify_end();
    return Switch.new("iphone-switch").checked(human.on).disabled(phone.busy(now))
      .accessibility_label("I'm using the iPhone").cursor_pointer()
      .on_change((_,cx) => {
        cx.spawn(async cx => { await phone.set(human, Date.now()); cx.notify(); });
        cx.notify();
      })
      .child(row().px(10).py(8).pl(27).rounded(7).child(words).child(track.child(div().size(16).rounded(8).bg(t.surface))));
  }

  device(d, i, list, t) {
    const r = d.row;
    const warning = r && issue(r);
    let color = r ? t.working : t.muted;
    if (warning) color = t.blocked;
    else if (d.yours) color = t.ansi2 || t.done;
    else if (d.paused) color = t.muted;
    else if (d.waiting) color = t.accent;
    const time = r ? (d.waiting ? "Wait " + age(r.wait_seconds) :
      (r.adopted ? "Tracked " : "Run ") + age(r.run_seconds) + "   ·   Waited " + age(r.wait_seconds)) : "";
    const label = r ? [clean(r.ticket,40), clean(r.terminal,40), d.extra].filter(Boolean).join("   ·   ") : d.extra;
    const left = column().child(line(d.title,t.foreground,14).font_semibold());
    if (label) left.child(line(label,t.muted,12));
    const body = v_flex().gap(5).px(10).py(11).flex_none().rounded(7)
      .child(row().child(dot(color)).child(left).child(chip(d.state,color)));
    if (time) body.child(line(time,t.muted,12).pl(17));
    if (warning) body.child(line(warning,t.blocked,12).pl(17).font_semibold());
    const a = r && r.owner === "live" && list.find(a => a.address === r.terminal);
    return a ? button(body,"device-"+i, () => run("agent.focus",{terminal:a.address}),t) : body;
  }

  render(cx) {
    const t = theme(), now = Date.now();
    this.poll(cx);
    const all = spaces(), active = all.find(s => s.active);
    const list = roster(agents(), all);
    const meta = new Map(terminals().map(a => [a.address,a]));
    const snapshot = active?.machine == null && active?.name === "voice-coach"
      ? queueSource.value : {error:"Queue belongs to voice-coach"};
    const error = snapshot.error || (Math.abs(now-snapshot.time) > 60000 ? "Queue data is stale" : null);
    const devices = error ? [] : slots(snapshot);
    const links = new Map();
    for (const d of devices) if (d.row?.owner === "live" && !d.waiting) {
      const key = d.row.terminal;
      links.set(key, [links.get(key),"Using "+d.title].filter(Boolean).join(", "));
    }
    const branch = new Map(panes().map(p => [p.terminal,p.branch]));
    const {pulls, branches} = codeSource.value;
    const old = pulls.time && now-pulls.time > 180000;
    const local = this.local() && !old;
    const tasks = list.map(a => ({a, b:brief({agent:a, terminal:meta.get(a.address), branch:branch.get(a.address), now,
      groups:error ? [] : snapshot.groups, root:project(), pulls:local ? pulls : null, branches:local ? branches : null})}));

    const filters = row().gap(4);
    const compact = this.width < 530;
    for (const key of ["","blocked","queued","working","done","idle"]) {
      const count = tasks.filter(({b}) => !key || b.state === key).length;
      if (!count && key && key !== this.filter) continue;
      const selected = this.filter === key;
      const item = row().px(compact ? 6 : 10).h(30).gap(6).rounded(7);
      if (selected) item.bg(t.selected);
      if (key) item.child(dot(key === "queued" ? t.accent : t[key] || t.dim));
      if (!compact || selected || !key) item.child(line(key ? stateName(key) : "All",selected ? t.foreground : t.muted,13));
      item.child(line(String(count),selected ? t.foreground : t.muted,12).font_semibold());
      filters.child(button(item, "filter-"+key, (_,cx) => {this.filter = key; cx.notify();},t));
    }
    const showing = tasks.filter(({b}) => !this.filter || this.filter === b.state);
    const people = box(t).child(heading("Agents", pulls.error || (old ? "CI is out of date" : "Select to open"),t))
      .child(filters.mx(6).mb(8));
    for (const {a,b} of showing) people.child(this.entry(b,a,t,now,links.get(a.address)));
    if (!showing.length) people.child(empty("No matching agents",t));

    const wait = devices.filter(d => d.waiting).length;
    const queue = box(t).child(heading("Device queue",error ? "" : wait+" waiting",t));
    if (error) {
      queue.child(line(error,t.muted,13).px(10).py(8));
      for (const label of ["Simulators", "iPhone", "Cloud"]) {
        queue.child(row().px(10).h(44).justify_between().child(line(label,t.muted))
          .child(line("Unknown",t.muted,12)));
      }
    } else {
      for (const [i,d] of devices.entries()) {
        queue.child(this.device(d,i,list,t));
        if (d.phone && snapshot.human) queue.child(this.phoneControl(snapshot.human,t,now));
      }
    }
    const when = error ? "" : "Updated " + Math.max(0,Math.floor((now-snapshot.time)/1000)) + "s ago";
    queue.child(row().px(10).py(8).justify_between().child(line(when,t.muted,12))
      .child(button(line(queueSource.busy(now) ? "Checking…" : "Refresh", t.accent, 13).font_semibold().rounded(5).px(6).py(5),
        "refresh",(_,cx) => {this.poll(cx,true); cx.notify();}, t)));

    const wide = this.width >= 870;
    const content = wide ? h_flex().items_start().child(column().child(people))
      .child(v_flex().w(Math.min(410,this.width*0.36)).flex_none().child(queue))
      : v_flex().child(queue).child(people);
    return v_flex().id("root").size_full().bg(t.canvas).text_color(t.foreground)
      .on_size_change((size,cx) => {this.width = size.width; cx.notify();})
      .child(v_flex().id("scroll").size_full().overflow_y_scrollbar().items_center()
        .child(v_flex().w_full().max_w(1260).flex_none().gap(18).p(compact ? 10 : 26)
          .child(row().gap(14).child(line("Fleet",t.foreground,26).font_bold())
            .child(line(active?.name || "Herdr",t.muted,15)))
          .child(content.w_full().flex_none().gap(18))));
  }
}
