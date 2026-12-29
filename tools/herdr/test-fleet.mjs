import {test} from "node:test";
import {registerHooks} from "node:module";
import {strict as assert} from "node:assert";
import {age, issue, machines, order, parse, roster, slots, states} from "./fleet/status.js";
import {source} from "./fleet/poll.js";
import {plain, tasks} from "./fleet/tasks.js";
import {brief, checks, clean, evidence, localEvidence, parseBranches, parsePulls, pull} from "./fleet/brief.js";
const now = Date.now();
const row = (t, slot, place) => ({ticket:"GOW-1",terminal:t,slot,place,flags:[],owner:"live",
  run_seconds:slot ? 122 : null, wait_seconds:503});
function mock() {
  const sim = {kind:"sim",capacity:2,in_use:2,open:true,holders:[row("t1","sim-1"),row("t2","sim-2")],
    queue:[row("t3",null,1),row("t4",null,2)]};
  const phone = {kind:"iphone",capacity:1,open:false,in_use:0,holders:[],queue:[]};
  return {schema_version:1,generated_at:new Date(now).toISOString(),queue:"ready",
    resources:[sim,phone,{...phone,kind:"cloud",capacity:null},{...phone,kind:"path",open:true}],
    phone:{revision:"a".repeat(40)}};
}
const read = (data,code=0) => parse({code,stdout:JSON.stringify(data)}, now);
test("space scoped, attention first, replies are not task completion",()=>{
  const list = ["idle","done","blocked","working"].map((status,i)=>({space:"ios",status,address:"t"+i}));
  assert.deepEqual(roster([...list,{space:"other",status:"working"}],[{id:"ios",name:"voice-coach",active:true}]).map(a=>states[a.status]),
    ["Needs you","Working","Replied","Idle"]);
});
test("two holders and waiters retain position, run and wait clocks",()=>{
  const rows = slots(read(mock()));
  assert.deepEqual(rows.slice(0,4).map(d=>d.row.terminal),["t1","t2","t3","t4"]);
  assert.deepEqual(rows.filter(d=>d.waiting).map(d=>d.title),["Simulator · #1","Simulator · #2"]);
  assert.equal(age(rows[0].row.run_seconds),"2m");
  assert.equal(age(rows[0].row.wait_seconds),"8m");
  assert.equal(age(null),"—");
});
test("no available slots inferred from paused or missing capacity",()=>{
  const rows=slots(read(mock()));
  assert.deepEqual(rows.slice(4).map(d=>d.state),["Paused","Unconfigured","No holds"]);
  assert.equal(rows[4].extra,"Build aaaaaaa");
  assert.equal(rows.some(d=>d.state==="Available"),false);
});
test("old and quarantined requests still hold their slots",()=>{
  const data=mock();
  Object.assign(data.resources[0].holders[1],{owner:"gone",flags:["quarantined","old","future_flag"]});
  const d=slots(read(data))[1];
  assert.equal(d.state,"In use");
  assert.match(issue(d.row),/slot held.*future_flag/);
});
test("offline, unsupported, partial and stale snapshots cannot say available",()=>{
  const data=mock();
  for (const x of [null,{}, {code:0,stdout:"bad"}]) assert.ok(parse(x,now).error);
  for (const bad of [{schema_version:2},{queue:"not_created"},{queue:"unavailable"},
      {resources:[]},{generated_at:new Date(now-61000).toISOString()}]) assert.ok(read({...data,...bad}).error);
  assert.ok(read(data,3).error);
  data.resources[0].in_use=0;
  assert.ok(read(data).error);
});
test("idle slots are visible only when confirmed open",()=>{
  const data=mock();
  Object.assign(data.resources[0],{in_use:0,holders:[],queue:[]});
  assert.equal(slots(read(data)).filter(r=>r.state==="Available").length,2);
  data.resources[0].open=false;
  assert.equal(slots(read(data)).filter(r=>r.state==="Available").length,0);
});
test("both local project spaces, excluding disconnected machines and other projects",()=>{
  const spaces = [{id:"a",name:"ios",active:true}, {id:"b",name:"ios"},
    {id:"c",name:"ios",machine:"remote"}, {id:"d",name:"docs"}];
  assert.deepEqual(roster(spaces.map(s=>({space:s.id,status:"working"})),spaces).map(a=>a.space),["a","b"]);
});

// Briefs. Every name, hash and secret below is made up.
const at = Math.floor(now/1000) - 600;
const sha = "a095bc8" + "0".repeat(33);
const agent = more => ({address:"t3",tab_name:"Titles · Opus 5.6 · GOW-1",status:"working",since:(at-60)*1000,...more});
const noted = (labels,report) => ({labels:Object.fromEntries(Object.entries({at,...labels}).map(([k,v])=>["fleet."+k,String(v)])),report});
const check = (name,status,conclusion,more) => ({name,status,conclusion,startedAt:new Date(now-720000).toISOString(),
  completedAt:conclusion ? new Date(now-180000).toISOString() : "0001-01-01T00:00:00Z",
  detailsUrl:"https://github.com/Gowtham1729/voice-coach/actions/runs/1/job/2",...more});
const pr = more => ({number:157,url:"https://github.com/Gowtham1729/voice-coach/pull/157",state:"OPEN",headRefName:"fix/titles",
  headRefOid:sha,updatedAt:new Date(now-60000).toISOString(),statusCheckRollup:[check("shared","COMPLETED","SUCCESS"),check("ios","IN_PROGRESS","")],...more});
const make = more => brief({agent:agent(),terminal:noted({}),now,pulls:{list:[pr()]},...more});
const get = (b,label) => b.rows.find(r=>r.label===label)?.text;

test("a brief leads with what changed and invents nothing without a source",()=>{
  const b = make({terminal:noted({update:"Typing preview ready.",next:"Check it on the iPhone."})});
  assert.equal(b.headline,"Typing preview ready.");
  assert.deepEqual([b.name,b.ticket,b.time],["Titles · Opus 5.6","GOW-1",at]);
  assert.deepEqual(b.rows.map(r=>r.label),["Next"]);
  const none = make({terminal:undefined});
  assert.deepEqual([none.headline,none.time,none.rows,none.links],["",null,[],[]]);
});
test("CI belongs to the exact commit, passed and failed kept apart",()=>{
  const cited = noted({update:"39 passed on PR #157 at a095bc8."});
  let b = make({terminal:cited});
  assert.equal(get(b,"CI"),"ios running 12m · shared passed at a095bc8");
  assert.equal(b.links[0].label,"PR #157 · 3m");
  b = make({terminal:cited,pulls:{list:[pr({headRefOid:"b".repeat(39)+"1",statusCheckRollup:[check("ios","COMPLETED","FAILURE"),check("shared","QUEUED","")]})]}});
  assert.equal(get(b,"CI"),"ios failed · shared queued at bbbbbbb · note was for a095bc8");
  assert.match(b.links[0].label,/^Failed run/);
  assert.equal(checks(pr({statusCheckRollup:[]}),now).text,"No checks reported at a095bc8");
  assert.equal(checks(pr({statusCheckRollup:[check("ios","COMPLETED","CANCELLED")]}),now).tone,"bad");
  assert.equal(checks(pr({state:"MERGED"}),now).text,"PR #157 merged at a095bc8");
});
test("a PR is matched by citation or branch, never by a guess",()=>{
  const list = [pr(),pr({number:9,headRefName:"feat/x",state:"MERGED"}),pr({number:12,headRefName:"feat/x"})];
  assert.equal(pull(list,"See PR #157","feat/x").number,157);
  assert.equal(pull(list,"","feat/x").number,12);
  assert.equal(pull(list,"PR #400","feat/x"),undefined);
  assert.equal(pull(list,"GOW-157 has 157 cases","main"),undefined);
  assert.ok(parsePulls({code:1,stdout:""},now).error);
  assert.ok(parsePulls({code:0,stdout:"{}"},now).error);
});
test("queued work says what it waits for and differs from working",()=>{
  const {groups} = read(mock());
  const b = make({groups});
  assert.equal(b.state,"queued");
  assert.equal(get(b,"Waiting"),"Simulator #1 in line · held by GOW-1 t1, GOW-1 t2 · 8m");
  assert.equal(make({groups,agent:agent({address:"t1"})}).state,"working");
  assert.equal(make({groups,agent:agent({status:"blocked"})}).state,"blocked");
  groups[0].open = false;
  assert.match(get(make({groups}),"Waiting"),/queue paused/);
});
test("a decision shows only when an agent asks or Herdr reports it blocked",()=>{
  const b = make({terminal:noted({decide:"Keep the old title?"})});
  assert.deepEqual([b.ask,b.asked],["Keep the old title?",at]);
  assert.equal(make({agent:agent({status:"blocked"})}).ask,"Waiting for your answer");
  assert.equal(make({agent:agent({status:"blocked"}),terminal:noted({},{msg:"Allow this command?"})}).ask,"Allow this command?");
  assert.equal(make({agent:agent({status:"done"}),terminal:noted({update:"Done."})}).ask,"");
});
test("turns and commits date a note without anyone updating it",()=>{
  const terminal = noted({update:"Old news."},{msg:"Running tests"});
  let b = make({terminal,agent:agent({since:(at+300)*1000})});
  assert.equal(get(b,"Now"),"Running tests");
  const branches = parseBranches({code:0,stdout:["fix/titles",sha,at+480,"GOW-1 Type the title in place"].join("\t")+"\n"});
  b = make({terminal,branch:"fix/titles",branches});
  assert.deepEqual([b.headline,b.time],["Type the title in place",at+480]);
  assert.deepEqual([get(b,"Commit"),get(b,"Earlier")],["a095bc8","Old news."]);
  assert.equal(make({terminal,branch:"main",branches}).headline,"Old news.");
  for (const bad of ["",now,"soon"]) assert.equal(make({terminal:noted({update:"Hi",at:bad})}).time,null);
});
test("secrets, emails, home folders and device IDs never reach the screen",()=>{
  const b = make({terminal:noted({update:"Mail a.b@example.com with ghp_"+"a1".repeat(12)+" in /Users/someone/x",
    next:"token=abcdef123456 on 00008150-000A1B2C3D4E5F60",checks:"Bearer abc123def456 at https://u:p@example.com/a?key=1"},
    {msg:"x"})});
  assert.equal(b.headline,"Mail [email] with [secret] in ~/x");
  assert.equal(get(b,"Next"),"token [secret] on [id]");
  assert.equal(get(b,"Tests"),"Bearer [secret] at https://example.com/a");
  assert.equal(clean("a\n\u202eb  c"),"a b c");
  assert.equal(clean("On main at "+sha),"On main at "+sha);
  assert.equal(clean("x".repeat(500)).length,220);
  assert.equal(evidence("https://github.com/Gowtham1729/voice-coach/pull/1?token=1"),"https://github.com/Gowtham1729/voice-coach/pull/1");
  for (const bad of ["javascript:alert(1)","https://github.com/other/repo/pull/1","file:///etc/passwd",
    "https://github.com/Gowtham1729/voice-coach/../../x",null]) assert.equal(evidence(bad),null);
});
test("local evidence opens only viewable files in the two review folders",()=>{
  const root = "/Users/someone/project";
  const good = localEvidence("build/reviews/titles/index.html",root);
  assert.deepEqual(good,{path:root+"/build/reviews/titles/index.html",label:"titles/index.html"});
  assert.equal(localEvidence(root+"/build/design/share-sheet/",root).path,root+"/build/design/share-sheet");
  for (const bad of ["build/worktrees/x/a.html","build/reviews/../../.ssh","/etc/passwd","build/reviews/a.command",
    "build/reviews/Fake.app","build/reviews/Fake.app/Contents","build/reviews/.env","build/reviews",
    "/Users/other/build/reviews/a.png",null]) assert.equal(localEvidence(bad,root),null,String(bad));
  let b = make({root,terminal:noted({update:"Screens are in build/design/share-sheet/a.png.",link:"build/reviews/x.app"})});
  assert.deepEqual(b.links.map(l=>l.label),["share-sheet/a.png · 10m"]);
  b = make({root,terminal:noted({update:"PR #157",link:"build/reviews/titles"})});
  assert.deepEqual(b.links.map(l=>l.label),["titles · 10m","PR #157 · 3m"]);
});

const member = (address,tab_name,status,labels={}) => {
  const a = {address,tab_name,status,since:now};
  return {a,b:brief({agent:a,terminal:noted(labels),now,groups:[],pulls:null})};
};
test("agents on one ticket are one task, named without models or roles",()=>{
  const {moving,needs,replied,quiet} = tasks([
    member("t9","Ichido · Orchestrator","working",{update:"Checking."}),
    member("t4","Ask AI · Coaching · GOW-14","done",{update:"Older.",at:at-60}),
    member("t5","Ask AI · Review · GOW-14","working",{update:"Newer."}),
    member("t1","Titles · Opus 5.6 · GOW-2","working"),
    member("t6","Details · Opus 5.6 · GOW-15","working",{update:"Builds."}),
    member("t7","Details · Design · GOW-15","done",{update:"Drawn.",decide:"Approve the design?"}),
    member("t8","Clip · GOW-18","done"),member("t3","Voice · GOW-16","idle")]);
  // Ticket order, so a new update doesn't move a row.
  assert.deepEqual(moving.map(t=>[t.name,t.members.length,t.lead.headline]),[["Titles",1,""],["Ask AI",2,"Newer."]]);
  assert.deepEqual(moving[1].members.map(m=>m.role),["Review","Coaching"]);
  assert.deepEqual(needs.map(t=>[t.name,t.asks.map(m=>m.b.ask)]),[["Details",["Approve the design?"]]]);
  assert.deepEqual([replied.map(t=>t.name),quiet.map(t=>t.name)],[["Clip"],["Voice","Ichido · Orchestrator"]]);
});
test("a closed row hides hashes and names tasks instead of terminals",()=>{
  const names = new Map([["t2p","Direct iPhone UI"]]);
  assert.equal(plain("Signed a095bc8 code. Merged at a095bc8.",names),"Signed code. Merged.");
  assert.equal(plain("After t2p and t9z, 1234567 samples and defaced walls",names),"After Direct iPhone UI and t9z, 1234567 samples and defaced walls");
  assert.equal(plain("",names),"");
});
test("a helper without a ticket still surfaces when it needs an answer",()=>{
  const {needs,quiet} = tasks([member("t9","Ichido · Orchestrator","blocked")]);
  assert.deepEqual([needs.length,quiet.length],[1,0]);
});
test("a row warns about a failure before a wait",()=>{
  const waits = member("t1","Titles · GOW-2","working",{wait:"The iPhone"});
  assert.equal(tasks([waits]).moving[0].trouble.short,"Waiting: The iPhone");
  const failed = {a:{address:"t2"},b:make({agent:agent({tab_name:"Titles · GOW-2"}),terminal:noted({update:"PR #157"}),
    pulls:{list:[pr({statusCheckRollup:[check("ios","COMPLETED","FAILURE")]})]}})};
  assert.equal(tasks([waits,failed]).moving[0].trouble.short,"CI failed on PR #157");
});
test("machines are one line each and never look free when paused or held",()=>{
  const data = mock(), text = () => machines(slots(read(data))).map(m=>m.name+": "+m.text);
  assert.deepEqual(text(),["Simulators: 2 of 2 in use · 2 waiting","Cloud runs: Not set up","Build folders: None in use"]);
  Object.assign(data.resources[0],{in_use:0,holders:[],queue:[]});
  Object.assign(data.resources[2],{capacity:1,open:true});
  assert.deepEqual(text().slice(0,2),["Simulators: Free","Cloud runs: Free"]);
  data.resources[0].open = false;
  assert.equal(text()[0],"Simulators: Paused");
  Object.assign(data.resources[0],{in_use:1,holders:[{...row("t1","sim-1"),owner:"gone",flags:["quarantined"]}]});
  assert.equal(text()[0],"Simulators: 1 of 2 in use · Paused");
  assert.deepEqual(machines(slots(read(data)))[0].problems,["GOW-1: Owner left · slot held"]);
});
test("each resource says who holds it, then who waits and in what order",()=>{
  const data = mock(), list = n => machines(slots(read(data)))[n].people.map(p=>[p.label,p.row.terminal,p.time]);
  assert.deepEqual(list(0),[["Simulator 1","t1","2m"],["Simulator 2","t2","2m"],["Next","t3","waiting 8m"],["2nd","t4","waiting 8m"]]);
  Object.assign(data.resources[2],{capacity:1,open:true,in_use:1,holders:[row("t5","cloud-1")],queue:[row("t6",null,1)]});
  assert.deepEqual(list(1),[["Cloud 1","t5","2m"],["Next","t6","waiting 8m"]]);
  // The queue numbers these 1 to 3, but t9 waits for nobody else's folder.
  const folder = (t,slot,place,path) => ({...row(t,slot,place),path});
  Object.assign(data.resources[3],{capacity:1,in_use:2,holders:[folder("t1","path:/w/a/.build",null,"/w/a/.build"),folder("t2","path:/w/b",null,"/w/b")],
    queue:[folder("t7",null,1,"/w/a/.build"),folder("t8",null,2,"/w/a"),folder("t9",null,3,"/w/b")]});
  assert.deepEqual(list(2).map(p=>p.slice(0,2)),[["a","t1"],["b","t2"],["Next · a","t7"],["2nd · a","t8"],["Next · b","t9"]]);
  assert.deepEqual([1,2,3,4,11,12,13,21,112].map(order),["Next","2nd","3rd","4th","11th","12th","13th","21st","112th"]);
});

// The real view, twice, against a fake Herdr.
function el() {
  let id;
  const e = new Proxy({}, {get:(_,k)=>(...args)=>{
    if (k === "id") id = args[0];
    if (k === "on_click" || k === "on_change") world.clicks[id] = args[0];
    if (k === "child" && typeof args[0] === "string") world.text.push(args[0]);
    return e;
  }});
  return e;
}
const world = globalThis.fleetWorld = {calls:[],runs:[],clicks:{},text:[],agents:[],visible:true,tab:"A",
  panes:[{pane:"pa",mod:"fleet",tab:"A"},{pane:"pb",mod:"fleet",tab:"B"},{pane:"pc",terminal:"t1",tab:"C"}]};
const fakes = {
  "gpui-kit":"export class View{}; export const div=()=>globalThis.fleetWorld.el(), svg=div;",
  "gpui-base":"const e=()=>globalThis.fleetWorld.el(); export const h_flex=e, v_flex=e, Switch={new:id=>e().id(id)};",
  herdr:`const w=globalThis.fleetWorld; export const agents=()=>w.agents, checking=()=>false, focused=()=>({tab:w.tab}),
    home=()=>"/h", notify=()=>{}, panes=()=>w.panes, run=(c,a)=>{w.runs.push([c,a]);}, terminals=()=>w.terminals||[], theme=()=>({}),
    spaces=()=>[{id:"1",name:"voice-coach",machine:null,active:w.tab==="A"},{id:"2",name:"voice-coach",machine:null,active:w.tab!=="A"}],
    window=()=>({visible:w.visible,active:false}), exec=(c,a)=>{w.calls.push(c); return new Promise(r=>setImmediate(()=>r(w.answer(c,a))));};`
};
world.el = el;
world.answer = c => ({code:0,stdout:c==="gh" ? "[]" : c==="git" ? "" : JSON.stringify({...mock(),generated_at:new Date().toISOString()})});
registerHooks({resolve:(id,ctx,next)=>fakes[id] ? {url:"data:text/javascript,"+encodeURIComponent(fakes[id]),shortCircuit:true} : next(id,ctx)});

const openTwo = async (restart="") => {
  const {default:Fleet} = await import("./fleet/main.js"+restart);
  const jobs = [];
  const copies = [1,2].map(()=>{
    const view = new Fleet(), copy = {view};
    copy.cx = {notify:()=>{}, spawn:f=>{jobs.push(f(copy.cx));}, timer:{every:(_,f)=>{copy.tick=f;}}};
    return copy;
  });
  const settle = async () => {while (jobs.length) await Promise.all(jobs.splice(0));};
  const each = async f => {copies.forEach(f); await settle();};
  await each(c=>{c.view.init(null,c.cx); c.view.render(c.cx);});
  return {
    render:() => {world.text = []; return each(c=>c.view.render(c.cx));},
    // Five-second ticks in both copies, as Herdr runs them.
    async wait(clock, seconds, check=()=>{}) {
      for (let i=0; i<seconds/5; i++) {
        clock.tick(5000);
        world.text = [];
        copies.forEach(c=>c.view.render(c.cx));
        check(world.text.join("\n"));
        await each(c=>c.tick(c.cx));
      }
    },
    async click(id) {world.clicks[id]({},{...copies[0].cx,stop_propagation(){}}); await settle();}
  };
};
const count = c => world.calls.filter(x=>x===c || (c==="queue" && x.endsWith("device-queue"))).length;
const asked = () => [count("queue"),count("gh"),count("git")];

test("two spaces and a hidden tab share one poll",async t=>{
  t.mock.timers.enable({apis:["Date"],now:Date.now()});
  Object.assign(world,{calls:[],visible:true,tab:"A"});
  const fleet = await openTwo();
  assert.deepEqual(asked(),[1,1,1]);
  await fleet.wait(t.mock.timers,60);
  assert.deepEqual(asked(),[5,2,2]);
  // The other space shows the shared result at once.
  Object.assign(world,{tab:"B",calls:[]});
  await fleet.render();
  assert.deepEqual(asked(),[0,0,0]);
  // No Fleet tab selected: nothing is asked, on screen or not.
  for (const visible of [true,false]) {
    Object.assign(world,{tab:"C",visible});
    await fleet.wait(t.mock.timers,300);
  }
  assert.equal(world.calls.length,0);
  // Selecting it again asks at once.
  world.tab = "B";
  await fleet.render();
  assert.deepEqual(asked(),[1,1,1]);
});
test("a selected Fleet stays current when Herdr reports it hidden, and Refresh always asks",async t=>{
  t.mock.timers.enable({apis:["Date"],now:Date.now()+1e7});
  const answer = world.answer;
  let ios = check("ios","IN_PROGRESS","");
  world.answer = c => c==="gh" ? {code:0,stdout:JSON.stringify([pr({statusCheckRollup:[ios]})])} : answer(c);
  Object.assign(world,{calls:[],visible:false,tab:"A",agents:[{...agent(),space:"1"}],terminals:[{address:"t3",...noted({update:"PR #157"})}]});
  const fleet = await openTwo();
  await fleet.wait(t.mock.timers,360,text=>assert.doesNotMatch(text,/stale|out of date/));
  // Six minutes in two copies: about one queue read per 45 seconds and one CI read per two minutes.
  assert.deepEqual(asked(),[9,4,4]);
  await fleet.render();
  assert.doesNotMatch(world.text.join(),/ios|CI failed/);
  await fleet.click("task-GOW-1");
  await fleet.render();
  assert.match(world.text.join(),/ios running/);
  // The failure shows after one press, whatever the window reports.
  ios = check("ios","COMPLETED","FAILURE");
  world.calls = [];
  t.mock.timers.tick(1000);
  await fleet.click("refresh");
  assert.deepEqual(asked(),[1,1,1]);
  await fleet.render();
  assert.match(world.text.join(),/ios failed at a095bc8/);
  await fleet.click("task-GOW-1");
  await fleet.render();
  assert.match(world.text.join(),/CI failed on PR #157/);
  // Back in view, the normal pace returns on the next tick.
  await fleet.wait(t.mock.timers,20);
  Object.assign(world,{calls:[],visible:true});
  await fleet.wait(t.mock.timers,5);
  assert.equal(count("queue"),1);
  Object.assign(world,{answer,agents:[],terminals:[]});
});
test("a decision leads the page and its button opens the agent that asked",async t=>{
  t.mock.timers.enable({apis:["Date"],now:Date.now()+1.5e7});
  Object.assign(world,{calls:[],runs:[],visible:true,tab:"A",
    agents:[{...agent({address:"t7",tab_name:"Details · Design · GOW-15",status:"done"}),space:"1"},{...agent({address:"t6",tab_name:"Details · GOW-15"}),space:"1"}],
    terminals:[{address:"t7",...noted({update:"One cue.",decide:"Approve the design?"})},{address:"t6",...noted({update:"Builds.",next:"Test it."})}]});
  const fleet = await openTwo();
  await fleet.render();
  assert.match(world.text.join("\n"),/^1 thing needs you\n(Open agent\n)?Approve the design\?\nOne cue\./m);
  assert.doesNotMatch(world.text.join("\n"),/Test it\./);
  await fleet.click("ask-t7");
  assert.deepEqual(world.runs,[["agent.focus",{terminal:"t7"}]]);
  await fleet.click("task-GOW-15");
  await fleet.render();
  assert.match(world.text.join("\n"),/Builds\.[^]*Test it\./);
  world.agents[1].status = "blocked";
  await fleet.render();
  assert.match(world.text.join("\n"),/^2 things need you/m);
  Object.assign(world,{agents:[],terminals:[]});
  await fleet.render();
  assert.match(world.text.join("\n"),/Nothing needs you/);
});
test("a busy simulator and a second phone waiter show on demand and in order",async t=>{
  t.mock.timers.enable({apis:["Date"],now:Date.now()+1.8e7});
  const data = mock();
  Object.assign(data.resources[0],{in_use:1,holders:[{...row("t1","sim-1"),owner:"gone",flags:["quarantined"]}],queue:[row("t2",null,1)]});
  Object.assign(data.resources[1],{open:true,in_use:1,holders:[row("t3","iphone-1")],queue:[row("t4",null,1),row("t5",null,2)]});
  const named = (address,tab_name) => ({...agent({address,tab_name}),space:"1"});
  const answer = world.answer;
  t.after(()=>{Object.assign(world,{answer,agents:[]});});
  Object.assign(world,{visible:true,tab:"A",terminals:[],
    answer:(c,a)=>c === "gh" || c === "git" ? answer(c,a) : {code:0,stdout:JSON.stringify({...data,generated_at:new Date().toISOString()})},
    agents:[named("t1","Titles · GOW-1"),named("t2","Clip · GOW-2"),named("t3","Ask AI · GOW-3"),named("t4","Audio · GOW-4"),named("t5","Voice · GOW-5")]});
  const fleet = await openTwo(), shown = async () => {await fleet.render(); return world.text.join("\n");};
  let text = await shown();
  assert.match(phoneCard(text),/Ask AI · 2m\nNext: Audio · waiting 8m\n2nd: Voice · waiting 8m\n/);
  assert.match(text,/Simulators\n1 of 2 in use · 1 waiting\nGOW-1: Owner left · slot held/);
  assert.doesNotMatch(text,/Simulator 1|Next · Clip/);
  await fleet.click("task-machines");
  text = await shown();
  assert.match(text,/Simulators\n1 of 2 in use · 1 waiting\nSimulator 1 · Titles\n2m\nNext · Clip\nwaiting 8m\nGOW-1: Owner left · slot held/);
  await fleet.click("task-machines");
  assert.doesNotMatch(await shown(),/Simulator 1/);
});
test("a link that resolves outside the review folders is not opened",async()=>{
  const {openFile} = await import("./fleet/main.js"), path = "/h/Desktop/voice-coach/build/reviews/a.png";
  const answer = world.answer;
  for (const [real,opened] of [[path,true],["/h/secrets/a.png",false],["",false]]) {
    world.calls = [];
    world.answer = () => ({code:0,stdout:real+"\n"});
    await openFile(path);
    assert.equal(world.calls.includes("/usr/bin/open"),opened);
  }
  world.answer = answer;
});
test("a request cut off by a closed tab doesn't block the next one",async()=>{
  const s = source(100,"first");
  s.run(1000,10,()=>new Promise(()=>{}));
  assert.equal(await s.run(1050,0,async()=>"early"),false);
  assert.equal(await s.run(1200,10,async()=>"next"),true);
  assert.equal(s.value,"next");
});

// Gowtham's switch, against a made-up queue that follows the `human` contract.
function phoneQueue(holder) {
  const q = {on:false,changes:0,holder,writes:[],sent:[],old:false,broken:false,sendCode:0,
    use:() => ({state:!q.on ? "off" : q.holder ? "finishing" : "ready",changes:q.changes,changed_at:q.changes ? new Date().toISOString() : null,
      requested_at:null,waiting_for:q.on && q.holder ? {id:q.holder.id,ticket:q.holder.ticket,terminal:q.holder.terminal} : null}),
    set(on,expect=q.changes) {
      if (expect !== q.changes) return {code:6,stdout:JSON.stringify({...q.use(),changed:false})};
      const changed = q.on !== on;
      if (changed) {q.on = on; q.changes++;}
      return {code:0,stdout:JSON.stringify({...q.use(),changed})};
    },
    status() {
      const data = {...mock(),generated_at:new Date().toISOString()};
      Object.assign(data.resources[1],{open:!q.paused,holders:q.holder ? [q.holder] : [],in_use:q.holder ? 1 : 0});
      if (!q.old) data.human_use = q.use();
      return {code:q.broken ? 3 : 0,stdout:JSON.stringify(data)};
    },
    answer(c,args) {
      if (c === "gh") return {code:0,stdout:"[]"};
      if (c.endsWith("/hc")) {q.sent.push(args); return {code:q.sendCode,stdout:""};}
      if (!c.endsWith("device-queue")) return {code:0,stdout:""};
      if (args[0] === "status") return q.status();
      q.writes.push(args.slice(1).join(" "));
      return q.write ? q.write(args) : q.set(args[1]==="on",Number(args[3]));
    }};
  return q;
}
const phoneCard = text => text.slice(text.indexOf("iPhone\n")).split("\nOther resources")[0];
const held = more => ({...row("t5","iphone-1"),id:19,ticket:"GOW-23",...more});
let later = 2e7;
async function withPhone(t, holder, setup={}) {
  t.mock.timers.enable({apis:["Date"],now:Date.now()+(later+=1e7)});
  const q = Object.assign(phoneQueue(holder),setup), before = world.answer;
  t.after(()=>{world.answer = before;});
  Object.assign(world,{calls:[],clicks:{},visible:true,tab:"A",answer:q.answer});
  const fleet = await openTwo();
  await fleet.render();
  return {q,fleet,shown:async()=>{await fleet.render(); return world.text.join("\n");},press:()=>fleet.click("iphone-switch"),
    pass:s=>t.mock.timers.tick(s*1000)};
}
test("one press asks for the iPhone, names who is finishing and never calls it free early",async t=>{
  const {q,fleet,shown,press} = await withPhone(t,held());
  assert.match(await shown(),/I'm using it/);
  await press();
  assert.deepEqual(q.writes,["on --expect 0 --json"]);
  let text = await shown();
  assert.match(phoneCard(text),/^iPhone\nNot free yet\nGOW-23 is finishing/);
  assert.doesNotMatch(phoneCard(text),/You have it|Free|handback_requested/);
  // One message to the holder, and none from polling.
  assert.equal(q.sent.length,1);
  assert.deepEqual(q.sent[0].slice(0,2),["send","t5"]);
  await fleet.wait(t.mock.timers,120);
  assert.equal(q.sent.length,1);
  q.holder = null;
  await fleet.wait(t.mock.timers,20);
  assert.match(await shown(),/You have it[^]*Agents wait until you turn this off/);
  // Another space, and then a fresh Herdr, show the same thing without writing.
  world.tab = "B";
  assert.match(await shown(),/You have it/);
  const restarted = await openTwo("?restarted");
  await restarted.render();
  assert.match(world.text.join("\n"),/You have it/);
  assert.equal(q.writes.length,1);
  await press();
  assert.equal(q.writes[1],"off --expect 1 --json");
  await restarted.render();
  text = world.text.join("\n");
  assert.match(phoneCard(text),/^iPhone\nFree\nLast recorded build aaaaaaa/);
  assert.equal(q.sent.length,1);
});
test("returning it leaves a separate pause in place",async t=>{
  const {q,shown,press} = await withPhone(t,null,{paused:true});
  await press();
  assert.match(await shown(),/You have it/);
  await press();
  assert.equal(q.on,false);
  assert.match(phoneCard(await shown()),/^iPhone\nPaused\n/);
});
test("a double press or a second tab can't flip it back",async t=>{
  const {q,shown,press} = await withPhone(t,held());
  const first = world.clicks["iphone-switch"];
  await Promise.all([press(),press(),press()]);
  assert.deepEqual([q.on,q.changes,q.writes.length,q.sent.length],[true,1,1,1]);
  // The same out-of-date control, pressed again after the change.
  world.clicks["iphone-switch"] = first;
  await press();
  assert.deepEqual([q.on,q.changes,q.sent.length],[true,1,1]);
  assert.doesNotMatch(await shown(),/Not confirmed|somewhere else/);
  // Opposite presses at once: the first counts, the other does nothing.
  const returning = press();
  world.clicks["iphone-switch"] = first;
  await Promise.all([returning,press()]);
  assert.deepEqual([q.on,q.changes,q.writes.length],[false,2,3]);
  assert.doesNotMatch(await shown(),/Not confirmed|somewhere else/);
});
test("an old tab returning hold A can't end hold B or bring A back",async t=>{
  const {q,fleet,shown,press} = await withPhone(t,null);
  const asksA = world.clicks["iphone-switch"];
  await press();
  await fleet.render();
  const returnsA = world.clicks["iphone-switch"];
  q.set(false); q.set(true);
  world.clicks["iphone-switch"] = returnsA;
  await press();
  assert.deepEqual([q.on,q.changes],[true,3]);
  assert.match(await shown(),/You have it[^]*Changed somewhere else/);
  q.set(false);
  world.clicks["iphone-switch"] = asksA;
  await press();
  assert.deepEqual([q.on,q.changes],[false,4]);
  assert.deepEqual(q.writes,["on --expect 0 --json","off --expect 1 --json","on --expect 0 --json"]);
});
test("a status answer from before the press can't undo what it shows",async t=>{
  const {q,fleet,shown,press,pass} = await withPhone(t,null);
  let answerLate;
  const early = q.status(), answer = world.answer;
  world.answer = (c,a) => a?.[0]==="status" && !answerLate ? new Promise(r=>{answerLate = ()=>r(early);}) : answer(c,a);
  pass(20);
  fleet.render();
  while (!answerLate) await new Promise(setImmediate);
  const pressed = press();
  while (!q.on) await new Promise(setImmediate);
  await new Promise(r=>setTimeout(r,20));
  answerLate();
  await pressed;
  assert.match(await shown(),/You have it/);
});
test("a failed, timed-out or unreadable request is never shown as done",async t=>{
  const {q,shown,press,pass} = await withPhone(t,held());
  q.write = () => ({code:3,stdout:""});
  await press();
  let text = await shown();
  assert.match(text,/In use[^]*Not confirmed. Try again./);
  pass(61);
  assert.doesNotMatch(await shown(),/Not confirmed/);
  // Stored, but the answer was lost. Status decides, and nobody is messaged on a guess.
  q.write = a => {q.set(a[1]==="on",Number(a[3])); return Promise.reject(new Error("timed out"));};
  await press();
  text = await shown();
  assert.match(phoneCard(text),/GOW-23 is finishing/);
  assert.doesNotMatch(text,/Not confirmed/);
  assert.equal(q.sent.length,0);
  // A repeat that changed nothing isn't a new request.
  await press();
  await shown();
  q.write = a => {const {code,stdout} = q.set(a[1]==="on",Number(a[3])); return {code,stdout:JSON.stringify({...JSON.parse(stdout),changed:false})};};
  await press();
  assert.match(phoneCard(await shown()),/GOW-23 is finishing/);
  assert.equal(q.sent.length,0);
  q.broken = true;
  await press();
  text = await shown();
  assert.match(phoneCard(text),/^iPhone\nUnknown\nQueue unavailable/);
  assert.doesNotMatch(text,/I'm using it|Free|You have it|Simulators/);
});
test("only a live holder with a valid address is messaged, and a missed message shows",async t=>{
  for (const [holder,sent] of [[held({owner:"gone",flags:["quarantined","handback_requested"]}),0],[held({terminal:"t5; ls"}),0],[held({ticket:"--force"}),0],[null,0],[held(),1]]) {
    await t.test(String(sent)+" "+(holder?.terminal||"none"),async t=>{
      const {q,shown,press} = await withPhone(t,holder,{sendCode:1});
      await press();
      assert.equal(q.sent.length,sent);
      const text = await shown();
      if (holder?.owner === "gone") assert.match(text,/is finishing[^]*Owner left · slot held/);
      if (holder) assert.doesNotMatch(phoneCard(text),/You have it|Free/);
      assert.equal(/may not have seen/.test(text),sent===1);
    });
  }
});
test("an old queue script has no switch, and a contradictory answer is unknown",async t=>{
  const {shown} = await withPhone(t,null,{old:true});
  assert.doesNotMatch(await shown(),/I'm using it/);
  const base = {state:"off",waiting_for:null,changes:2,changed_at:null}, from = {id:19,ticket:"GOW-23",terminal:"t5"};
  const parsed = (use,holder) => {
    const data = mock();
    Object.assign(data.resources[1],{open:true,holders:holder ? [holder] : [],in_use:holder ? 1 : 0});
    return read({...data,human_use:{...base,...use}});
  };
  assert.equal(parsed({}).human.on,false);
  assert.equal(parsed({state:"finishing",waiting_for:from},held()).human.holder.id,19);
  for (const [use,holder] of [[{state:"ready"},held()],[{state:"finishing",waiting_for:from}],[{state:"finishing"},held()],
    [{state:"finishing",waiting_for:{...from,id:20}},held()],[{state:null}],[{state:"later"}],[{changes:undefined}],[{changes:"2"}]])
    assert.ok(parsed(use,holder).error,JSON.stringify(use));
});
test("someone in line for the iPhone is told a person is next",()=>{
  const data = mock();
  Object.assign(data.resources[1],{open:true,queue:[row("t3",null,1)]});
  data.human_use = {state:"ready",waiting_for:null,changes:1};
  data.resources[0].queue = [];
  assert.match(get(make({groups:read(data).groups}),"Waiting"),/^iPhone #1 in line · you have it/);
});
