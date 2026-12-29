# Fleet

A read-only Herdr tab for the `voice-coach` spaces on Gowtham's Mac. Each task leads with what changed, then shows only the lines that have a source.

| Line | Source |
| --- | --- |
| What changed | `fleet.update`, or the task branch's newest commit if that is newer |
| Decide | `fleet.decide`, or Herdr reporting the agent as blocked |
| Waiting | The device queue, `fleet.wait` |
| Tests | `fleet.checks` |
| CI | GitHub checks for the PR's current head, with its SHA. The PR is the one the labels cite as `PR #123`, else the one from the task's branch |
| Next | `fleet.next` |
| Now | The agent's own status message, when its note is missing or older than this turn |
| Links | `fleet.link` or a path in the note, then the PR or failed run |

Agents describe their work with labels. Send only what changed, always with the time. `key=` clears a label.

```sh
hc label "$HC_TERMINAL_ID" fleet.update="Trim keeps the last word." fleet.checks="64 passed" \
  fleet.next="Check it on the iPhone." fleet.decide= fleet.wait= fleet.at=$(date +%s)
```

- `fleet.link` takes a page in this GitHub repo or Linear, or a viewable file or folder in the main checkout's `build/design/` or `build/reviews/`.
- Secrets, emails, home folders and device IDs are hidden before display. Redaction is a safety net, so keep them out of labels.
- Terminal contents and chats are never read.
- All open Fleet tabs share one poll: the queue every 15 seconds, GitHub and Git every 60. While Herdr says its window is covered, that slows to 45 and 120, which keeps the data from going stale. Nothing is asked while no Fleet tab is selected. **Refresh** always asks.

## Change it

```sh
node --test tools/herdr/test-fleet.mjs
herdr-app check tools/herdr/fleet
cp tools/herdr/fleet/{brief,poll,status,main}.js tools/herdr/fleet/mod.json ~/.config/herdr-app/mods/fleet/
```

Copy the installed files somewhere outside `mods/` first. Herdr reloads the tab on save.
