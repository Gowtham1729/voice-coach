import { source } from "./poll.js";

const terminal = /^t[0-9a-z]+$/, ticket = /^[A-Z]+-\d+$/;

// The "I'm using it" switch. The queue decides and remembers; this only asks, then reads back.
// One request at a time, however many Fleet tabs are open.
export function phoneSwitch({ write, read, send }) {
  const request = source(60000, {});
  let want = false, seen = 0;

  // Once per real change. `changed` is false for a repeat and unknown after a timeout, so neither sends.
  async function tell(reply, human) {
    const { holder, changes } = human;
    const asked = want && reply?.changed === true && reply.changes === changes;
    if (!asked || human.state !== "finishing") return {};
    if (holder.owner !== "live" || !terminal.test(holder.terminal) || !ticket.test(holder.ticket)) return {};
    const text = "Gowtham asked for the iPhone back. Finish your current " + holder.ticket +
      " run safely, start nothing new on the phone, then release it in the device queue.";
    const sent = await send(holder.terminal, text).catch(() => null);
    return sent?.code === 0 ? {} : { unsent:changes };
  }

  async function change() {
    let reply = null;
    try {
      // `seen` makes the queue refuse if anyone changed it since this was on screen.
      const result = await write(want, seen);
      if (result?.code === 0) reply = JSON.parse(result.stdout);
    } catch {}
    const human = await read();
    if (human?.on === want) return tell(reply, human);
    const moved = human && human.changes !== seen;
    return { failed:want, at:Date.now(), text:moved ? "Changed somewhere else. Nothing done." : "Not confirmed. Try again." };
  }

  return {
    busy: now => request.busy(now),
    // `human` is what the pressed control was showing.
    async set(human, now) {
      if (!request.due(now, 0)) return;
      want = !human.on;
      seen = human.changes;
      await request.run(now, 0, change);
    },
    note(human, now) {
      const { failed, at, text, unsent } = request.value;
      if (request.busy(now)) return { text:want ? "Asking…" : "Returning…" };
      // Goes away if the change turns out to have worked, or after a minute.
      if (failed === !human.on && now - at < 60000) return { text, bad:true };
      if (human.state === "off") return {};
      if (human.state === "ready") return { text:"Agents wait until you turn this off" };
      const who = human.holder.ticket + " · " + human.holder.terminal;
      if (unsent === human.changes) return { text:who + " may not have seen your request", bad:true };
      return { text:"Not free yet. " + who + " is finishing" };
    }
  };
}
