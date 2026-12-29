# Fleet

A Herdr tab for the `voice-coach` spaces on Gowtham's Mac. It only reads, apart from one switch for the iPhone. It answers three questions, in this order:

1. **What needs me?** Questions agents have asked, with the latest news and a link.
2. **What is going on?** One row per task. Agents sharing a ticket are one task, shown with its newest update. A third line appears only when the task is waiting or CI failed. Select a row for the rest.
3. **Who has the iPhone?** Anyone waiting is listed in order. **Other resources** gives simulators, cloud runs and build folders one line each, plus any warning. Select it to see who holds each one and who is waiting.

Tasks stay in ticket order, so rows don't move as updates arrive. **Unread replies** means an agent stopped and nobody has opened it since. That isn't proof the work is finished. Idle tasks, and helpers without a ticket, are listed by name under **Also open**.

## Where it comes from

| Shown | Source |
| --- | --- |
| Update | `fleet.update`, or the task branch's newest commit if that is newer |
| Needs you | `fleet.decide`, or Herdr reporting the agent as blocked |
| Waiting | The device queue, `fleet.wait` |
| Tests | `fleet.checks` |
| CI | GitHub checks for the PR's current head, with its SHA. The PR is the one the labels cite as `PR #123`, else the one from the task's branch |
| Next | `fleet.next` |
| Now | The agent's own status message, when its note is missing or older than this turn |
| Links | `fleet.link` or a path in the note, then the PR or failed run |

Agents describe their work with labels. Send only what changed, always with the time. `key=` clears a label.

Write for someone who hasn't read your terminal: one plain sentence about the result, with no commit hashes, terminal IDs or file paths. Put one clear question in `fleet.decide`, and clear it once it's answered. A closed row drops hashes and swaps terminal IDs for task names, but it can't fix jargon.

```sh
hc label "$HC_TERMINAL_ID" fleet.update="Trim keeps the last word." fleet.checks="64 passed" \
  fleet.next="Check it on the iPhone." fleet.decide= fleet.wait= fleet.at=$(date +%s)
```

- `fleet.link` takes a page in this GitHub repo or Linear, or a viewable file or folder in the main checkout's `build/design/` or `build/reviews/`.
- Secrets, emails, home folders and device IDs are hidden before display. Redaction is a safety net, so keep them out of labels.
- Terminal contents and chats are never read.
- All open Fleet tabs share one poll: the queue every 15 seconds, GitHub and Git every 60. While Herdr says its window is covered, that slows to 45 and 120, which keeps the data from going stale. Nothing is asked while no Fleet tab is selected. **Refresh** always asks.

## I'm using it

The switch on the **iPhone** card takes the phone for a person, or gives it back. The device queue stores it, so it is the same in both spaces and after a restart. `docs/device-queue.md` has the commands.

| Shown | Meaning |
| --- | --- |
| Not free yet | Asked for, but the named task is still finishing. No other agent can get it |
| You have it | No agent holds it, and none can get it |
| Anything else | The normal queue, including a separate pause |

- Turning it on never interrupts anyone. The agent holding the phone gets one message asking it to finish and release.
- Each press sends the state it was looking at. If that has changed, the queue refuses and Fleet shows the current state.
- After any press Fleet reads the queue again and shows only that. If the queue can't be read, the iPhone is **Unknown** and the switch is hidden. An older queue script has no switch.

## Change it

```sh
node --test tools/herdr/test-fleet.mjs
herdr-app check tools/herdr/fleet
cp tools/herdr/fleet/{brief,phone,poll,status,tasks}.js tools/herdr/fleet/*.svg tools/herdr/fleet/mod.json ~/.config/herdr-app/mods/fleet/
cp tools/herdr/fleet/main.js ~/.config/herdr-app/mods/fleet/
```

Copy the installed files somewhere outside `mods/` first. Herdr reloads the tab on save.
