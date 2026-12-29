import { View, div, svg } from "gpui-kit";
import { Switch, h_flex, v_flex } from "gpui-base";
import { agents, checking, exec, focused, home, notify, panes, run, spaces, terminals, theme, window } from "herdr";
import { age, issue, machines, order, parse, roster, slots } from "./status.js";
import { brief, clean, localEvidence, parseBranches, parsePulls } from "./brief.js";
import { plain, tasks } from "./tasks.js";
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
// One line that cuts off, and a paragraph that wraps.
const line = (s, c, size=13) => div().text_size(size).text_color(c).truncate().child(s);
const prose = (s, c, size=14) => div().text_size(size).text_color(c).line_height(1.4).child(s);
const row = () => h_flex().items_center().gap(10).flex_none();
const column = () => v_flex().flex_1().min_w(0);
const button = (e, id, click, t) => e.id(id).cursor_pointer().hover(h => h.bg(t.hover)).on_click(click);
const card = t => v_flex().flex_none().bg(t.surface).rounded(12).border(1).border_color(t.border);
const label = (s, t) => line(s,t.muted,12).font_semibold();
const many = (n, thing) => n + " " + thing + (n === 1 ? "" : "s");
const ago = (time, now) => time ? age(now / 1000 - time) + " ago" : "";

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
    this.open = new Set();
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

  link(l, id, t, text = l.label) {
    return button(line(text + " ↗",t.accent,13).flex_none().rounded(6).px(6).py(4), id, (_,cx) => {
      cx.stop_propagation();
      if (l.path) cx.spawn(() => openFile(l.path)); else cx.open_url(l.url);
    }, t);
  }

  openAgent(a, id, t) {
    return button(line("Open agent",t.foreground,13).flex_none().rounded(6).px(10).py(4).border(1).border_color(t.input || t.border), id, (_,cx) => {
      cx.stop_propagation();
      run("agent.focus", {terminal:a.address});
    }, t);
  }

  // Everything else about a task, one block per agent.
  details(task, t, now) {
    const tones = {bad:t.blocked, busy:t.working, good:t.ansi2 || t.done, muted:t.muted};
    const all = v_flex().gap(16).pt(12);
    for (const {a,b,role} of task.members) {
      if (b.ask && !b.rows.length && b.links.length < 2) continue; // The question above already says it all.
      const who = [role || a.program?.name || a.app, ago(b.time,now)].filter(Boolean).join(" · ");
      const block = v_flex().gap(6).child(row().child(line(who,t.muted,13).flex_1().min_w(0)).child(this.openAgent(a,"open-"+a.address,t)));
      const above = task.asks.length ? b.ask : b === task.lead;
      if (b.headline && !above) block.child(prose(b.headline,t.foreground,13));
      for (const r of b.rows) block.child(h_flex().items_start().gap(10)
        .child(line(r.label,t.muted,13).w(56).flex_none().line_height(1.4))
        .child(prose(r.text,tones[r.tone] || t.foreground,13).flex_1().min_w(0)));
      if (b.links.length) {
        const links = h_flex().flex_wrap().ml(-6).gap(4);
        for (const [i,l] of b.links.entries()) links.child(this.link(l,"link-"+a.address+"-"+i,t));
        block.child(links);
      }
      all.child(block);
    }
    return all;
  }

  task(task, names, t, now) {
    const open = this.open.has(task.key), text = task.lead.headline;
    const meta = [task.members.length > 1 && many(task.members.length,"agent"), ago(task.lead.time,now)].filter(Boolean).join(" · ");
    const body = v_flex().gap(4).px(14).py(13).rounded(10)
      .child(row().child(line(task.name,t.foreground,15).font_semibold().flex_1().min_w(0))
        .child(line(meta,t.muted,12).flex_none()).child(this.chevron(open,t)))
      .child(prose((open ? text : plain(text,names)) || "No update shared yet",text ? t.foreground + "b8" : t.muted).pr(26));
    if (task.trouble && !open) body.child(line(plain(task.trouble.short,names),
      task.trouble.tone === "bad" ? t.blocked : t.working,13).pr(26));
    if (open) body.child(this.details(task,t,now));
    return this.toggle(body,task,t);
  }

  chevron(open, t) {
    return svg("mods/fleet/chevron" + (open ? "-open" : "") + ".svg").size(14).text_color(t.muted).flex_none();
  }

  toggle(e, {key}, t) {
    return button(e, "task-"+key, (_,cx) => {
      if (!this.open.delete(key)) this.open.add(key);
      cx.notify();
    }, t);
  }

  // The question comes first. Whose it is comes second.
  ask(task, t, now) {
    const open = this.open.has(task.key), body = v_flex().gap(14).px(13).py(15);
    for (const {a,b,role} of task.asks) {
      const actions = h_flex().flex_wrap().items_center().gap(6).pt(6).child(this.openAgent(a,"ask-"+a.address,t));
      if (b.links[0]) actions.child(this.link(b.links[0],"ask-link-"+a.address,t,b.links[0].name));
      body.child(v_flex().gap(4)
        .child(row().items_start().child(prose(b.ask,t.foreground,15).font_semibold().flex_1().min_w(0)).child(this.chevron(open,t)))
        .child(prose(b.headline,t.foreground + "b8"))
        .child(line([task.name,role,b.asked && "asked " + ago(b.asked,now)].filter(Boolean).join(" · "),t.muted,12))
        .child(actions));
    }
    if (open) body.child(this.details(task,t,now));
    return this.toggle(card(t).border_color(t.blocked + "66"),task,t).child(body);
  }

  // A press names the state it wants and the one it was looking at, so an out-of-date tab changes nothing.
  phoneControl(human, t, now) {
    const {text, bad} = phone.note(human, now);
    const words = column().gap(2).child(line("I'm using it",t.foreground,14));
    if (text) words.child(prose(text,bad ? t.blocked : t.muted,12));
    const track = h_flex().flex_none().items_center().w(38).h(22).p(2).rounded(11).bg(t.input || t.muted);
    if (human.on) track.justify_end().bg(human.state === "ready" ? t.ansi2 || t.done : t.working);
    return Switch.new("iphone-switch").checked(human.on).disabled(phone.busy(now))
      .accessibility_label("I'm using the iPhone").cursor_pointer()
      .on_change((_,cx) => {
        cx.spawn(async cx => { await phone.set(human, Date.now()); cx.notify(); });
        cx.notify();
      })
      .child(row().px(16).py(12).child(words).child(track.child(div().size(18).rounded(9).bg("#ffffff"))));
  }

  phoneCard(snapshot, error, devices, who, t, now) {
    const good = t.ansi2 || t.done;
    const top = v_flex().gap(4).p(16), box = card(t);
    const state = (text, color) => top.child(row().child(line("iPhone",t.foreground,15).font_semibold().flex_1().min_w(0))
      .child(line(text,color,13).font_semibold().flex_none()));
    if (error) return box.child(state("Unknown",t.muted).child(prose(error,t.muted,13)).child(this.footer("",t,now)));
    const [d, ...rest] = devices.filter(d => d.kind === "iphone"), human = snapshot.human;
    if (d.yours) state("You have it",good);
    else if (human?.on) state("Not free yet",t.working);
    else if (d.row) state("In use",t.working);
    else if (d.state === "Available") state("Free",good);
    else state(d.state,t.muted);
    if (d.row) {
      const holder = who(d.row) + (human?.on ? " is finishing" : "") + " · " + age(d.row.run_seconds);
      top.child(prose(holder,t.foreground));
      if (issue(d.row)) top.child(prose(issue(d.row),t.blocked,13));
      if (d.paused) top.child(line("Queue paused",t.muted));
    }
    for (const {row:r} of rest) top.child(line(order(r.place) + ": " + who(r) + " · waiting " + age(r.wait_seconds),t.muted));
    top.child(line(d.extra,t.muted,12));
    box.child(top);
    if (human) box.child(div().h(1).bg(t.border)).child(this.phoneControl(human,t,now));
    return box;
  }

  machineCard(snapshot, devices, who, t, now) {
    const open = this.open.has("machines"), box = card(t).p(16).gap(10);
    const head = row().child(line("Other resources",t.foreground,15).flex_1().min_w(0)).child(this.chevron(open,t));
    box.child(this.toggle(head.mx(-6).px(6).py(4).my(-4).rounded(6),{key:"machines"},t));
    for (const m of machines(devices)) {
      const group = v_flex().gap(4).child(row().child(line(m.name,t.muted).flex_1().min_w(0)).child(line(m.text,t.foreground).flex_none()));
      if (open) for (const p of m.people) group.child(row().pl(10)
        .child(prose(p.label + " · " + who(p.row),t.muted,12).flex_1().min_w(0)).child(line(p.time,t.muted,12).flex_none()));
      for (const text of m.problems) group.child(prose(text,t.blocked,12));
      box.child(group);
    }
    return box.child(this.footer("Updated " + Math.max(0,Math.floor((now-snapshot.time)/1000)) + "s ago",t,now));
  }

  footer(text, t, now) {
    return row().child(line(text,t.muted,12).flex_1().min_w(0))
      .child(button(line(queueSource.busy(now) ? "Checking…" : "Refresh",t.accent,12).rounded(5).px(6).py(3).mr(-6),
        "refresh",(_,cx) => {this.poll(cx,true); cx.notify();}, t));
  }

  render(cx) {
    const t = theme(), now = Date.now();
    this.poll(cx);
    const all = spaces(), active = all.find(s => s.active);
    const meta = new Map(terminals().map(a => [a.address,a]));
    const snapshot = active?.machine == null && active?.name === "voice-coach"
      ? queueSource.value : {error:"Queue belongs to voice-coach"};
    const error = snapshot.error || (Math.abs(now-snapshot.time) > 60000 ? "Queue data is stale" : null);
    const devices = error ? [] : slots(snapshot);
    const branch = new Map(panes().map(p => [p.terminal,p.branch]));
    const {pulls, branches} = codeSource.value;
    const old = pulls.time && now-pulls.time > 180000;
    const local = this.local() && !old;
    const work = tasks(roster(agents(), all).map(a => ({a, b:brief({agent:a, terminal:meta.get(a.address), branch:branch.get(a.address), now,
      groups:error ? [] : snapshot.groups, root:project(), pulls:local ? pulls : null, branches:local ? branches : null})})));
    const names = new Map(Object.values(work).flat().flatMap(task => task.members.map(m => [m.a.address,task.name])));

    const count = work.needs.flatMap(task => task.asks).length;
    const main = v_flex().gap(26).child(prose(count ? many(count,"thing") + (count === 1 ? " needs you" : " need you")
      : "Nothing needs you",t.foreground,24).font_semibold().px(14));
    if (count) {
      const asks = v_flex().gap(10);
      for (const task of work.needs) asks.child(this.ask(task,t,now));
      main.child(asks);
    }
    for (const [title,list] of [["In progress",work.moving],["Unread replies",work.replied]]) {
      if (!list.length) continue;
      const rows = v_flex().child(label(title + " · " + list.length,t).px(14).pb(4));
      for (const task of list) rows.child(this.task(task,names,t,now));
      main.child(rows);
    }
    if (work.quiet.length) {
      const quiet = h_flex().flex_wrap().px(8).gap(2);
      for (const task of work.quiet) quiet.child(button(line(task.name,t.muted).rounded(6).px(6).py(4),"quiet-"+task.key,
        () => run("agent.focus",{terminal:task.members[0].a.address}),t));
      main.child(v_flex().gap(4).child(label("Also open",t).px(14)).child(quiet));
    }

    const stale = pulls.error || (old ? "CI is out of date" : "");
    const who = r => names.get(r.terminal) || clean(r.ticket,40);
    const phoneBox = this.phoneCard(snapshot,error,devices,who,t,now);
    const more = v_flex().gap(12);
    if (!error) more.child(this.machineCard(snapshot,devices,who,t,now));
    if (stale) more.child(prose(stale,t.working,12).px(16));
    const content = this.width >= 820
      ? h_flex().items_start().gap(36).child(column().child(main)).child(v_flex().w(300).flex_none().gap(12).child(phoneBox).child(more))
      : v_flex().gap(24).child(phoneBox).child(main).child(more);
    return v_flex().id("root").size_full().bg(t.canvas).text_color(t.foreground)
      .on_size_change((size,cx) => {this.width = size.width; cx.notify();})
      .child(v_flex().id("scroll").size_full().overflow_y_scrollbar().items_center()
        .child(content.w_full().max_w(1120).flex_none().p(this.width < 530 ? 12 : 32)));
  }
}
