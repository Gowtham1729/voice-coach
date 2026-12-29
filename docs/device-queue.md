# Device queue

`scripts/device-queue` keeps one line per shared resource for every worktree on this Mac. It only keeps the list. It never boots, installs, stops or deletes anything, and no build or test script calls it.

| Resource | Room for |
| --- | --- |
| `sim` | 2 local simulators, one per request |
| `iphone` | 1 connected iPhone. Needs `--rev` |
| `cloud` | Whatever the coordinator sets. Separate from the Mac's own slots, and nothing is dispatched |
| `path:<folder>` | 1 per shared build or output folder. Links and letter case are resolved, and a folder conflicts with anything inside it |

## Workers

Run these in your own Herdr terminal. Use the copy in the main checkout if your branch doesn't have it. Every copy uses the same queue.

```sh
scripts/device-queue status
scripts/device-queue request GOW-20 sim --wait
scripts/device-queue request GOW-20 iphone --rev HEAD --wait
scripts/device-queue installed <token> --rev HEAD   # right after installing on the iPhone
scripts/device-queue release <token>
scripts/device-queue cancel GOW-20 sim              # leave the line
scripts/device-queue log                            # finished requests, wait and run time apart
```

- **Exit code 0 from `request` means the slot is yours.** 75 means queued, 124 means `--timeout` passed, 4 means the request ended and 3 means the tool couldn't be sure. So `request … && install` is safe.
- No approval is needed. The first in line gets the slot.
- Without `--wait`, `request` returns at once and keeps your place while you do other work. Run the same command again to check. You can also leave `--wait` running in the background. It sleeps until something changes.
- Repeating a request never makes a second one. It shows the token again, so a lost token or a restarted agent is fine in the same terminal.
- A new `--rev` on a queued iPhone request keeps your place.
- Keep your token to yourself. Don't put it in messages, tickets or files. If you lose it, repeat your `request`.
- **Codex agents** add `--pass-file <path>` to `request` and `cancel`. Codex runs commands outside your terminal, so the tool can't see who you are. The coordinator sends each Codex terminal the path of its private file once. Don't open, copy or share the file.
- **Before each install, launch or test,** run `check`. Exit code 0 means go on. 5 means a person asked for the iPhone, so start nothing new, finish safely and release. Anything else means don't start.

  ```sh
  scripts/device-queue check GOW-20 iphone
  ```

  You keep the iPhone until you release it, so a request that arrives just after a check is safe.
- `check` also shows a human use change number. If it differs from your last preflight, a person may have used the phone. Run the preflight again and confirm that the app is in its normal sample state. The recorded build doesn't prove that.
- To avoid two agents waiting for each other, take resources in this order: folder, cloud, simulator, iPhone.
- Release only when your builds, runs and device use have stopped. If you release the iPhone without `installed`, its build shows as unknown.

## A person takes the iPhone

Fleet does this with a switch. The same commands work in any terminal on this Mac. Agents never run them on their own.

```sh
scripts/device-queue status                       # shows "human use: … (change 4)"
scripts/device-queue human on --expect 4          # take it
scripts/device-queue human off --expect 5         # return it
```

- `--expect` is the change number you saw. If it has moved on, nothing changes and the exit code is 6. So an old window can't undo a newer request.
- **Exit code 0 means stored, not that the phone is free.** While `status` says an agent is finishing, wait. When it says a person has it, the phone is yours.
- No agent gets the iPhone while this is on, even with an older copy of the script. Everyone keeps their place, and other resources carry on.
- The agent using the phone isn't interrupted. If its terminal ended, the coordinator checks and clears it as usual.
- Returning it lets the first in line have it, unless the coordinator paused the iPhone. Pausing is separate, and neither changes the other.
- The build shown is the last one an agent recorded. You may have installed another.

## Coordinator

Only the orchestrator runs these.

```sh
scripts/device-queue pause sim "reason"             # holders keep their slots
scripts/device-queue open sim
scripts/device-queue capacity cloud 2
scripts/device-queue adopt GOW-18 iphone --terminal t2k --rev <commit>
scripts/device-queue pass t27                       # prints the path of t27's private file
scripts/device-queue revoke 12 --reason "simulator checked and free" --stopped
```

**First rollout.** A new queue starts paused, so nothing is granted next to work that's already running. Requests can line up meanwhile.

1. List who really uses each simulator, the iPhone and shared folders.
2. `adopt` each of them. The owner gets its token by running its own `request` command. An adoption that doesn't fit is refused. Wait for that owner to finish instead.
3. If a person or a program outside Herdr is using something, leave that resource paused.
4. Check `status`, then `open` each resource. It stays paused if there are more holders than room.

**Codex terminals, including the coordinator's own.** These commands don't need to know who runs them, so a Codex coordinator can start here.

1. Check the terminal with `hc get <address>`. Don't trust `HC_TERMINAL_ID` in a Codex shell. It can name an older terminal.
2. Run `pass <address>`. It works only for a live terminal. It writes a file only you can read and prints its path, never what's inside.
3. Send that path to the same address with `hc send`, so only the agent there gets it. Keep your own path.

```sh
scripts/device-queue request GOW-12 sim --wait --pass-file <path>
```

The file works as long as that terminal lives. Running `pass` again replaces it, and slots and places are kept. Requests made with it are granted automatically like any other.

**Adding human use to a queue that's already running.** Replace the script. That changes nothing in the queue. The first `human on` adds one table and one trigger in the same step as the request. Requests, tokens and order stay as they are, and older copies keep working. While it's on, an older copy leaves everyone queued, and its `adopt` fails for the iPhone.

**Going back to the older script.** Run `human off` first, because the older script can't. Then put the older script back. Leave the table and trigger, which do nothing while it's off. If you went back too early, run `human off` from a copy that has it.

**Stuck slots.** `status` marks these. Nothing is ever taken away because of its age.

| Mark | What to do |
| --- | --- |
| `OLD` | Running over 1 hour or waiting over 30 minutes. Ask the owner |
| `OWNER IDLE` | The agent hasn't worked for 10 minutes. Ask whether it still needs the slot |
| `TOKEN NOT COLLECTED` | The slot is ready, but its owner hasn't come back for it. Tell the owner |
| `QUARANTINED` | The terminal ended while holding the slot. Its build, cloud run or device use may still be going. Check that, then `revoke … --stopped` |
| `OWNER UNCONFIRMED` | Herdr can't say. A holder keeps its slot, and nobody passes a queued owner. `revoke` a queued request if it won't come back |

`revoke` doesn't stop anything. The old token stops working, but the old owner isn't told.

## Reading it from another program

`scripts/device-queue status --json` prints a snapshot with `schema_version` 1. It opens the queue read-only and never creates, changes, grants or wakes anything. Exit code 3 means `queue` is `unavailable`.

- `resources` always lists `sim`, `iphone`, `cloud` and `path`, each with `capacity` (null when not set, per folder for `path`), `in_use`, `open`, `note`, `holders` and `queue`.
- Each holder or queued request has `id`, `slot` (such as `sim-1`, steady while held), `ticket`, `terminal`, `state`, `place`, `revision`, `path`, `asked_at`, `granted_at`, `wait_seconds`, `run_seconds`, `old`, `stuck`, `flags`, `owner`, `activity`, `activity_seconds` and `adopted`.
- `flags` can hold `old`, `quarantined`, `owner_unconfirmed`, `owner_idle`, `token_not_collected` and `handback_requested`. The last one doesn't count as `stuck`.
- When `queue` is `not_created`, the four resources are still listed with `in_use` 0 and `open` false. When it is `unavailable`, `in_use`, `open` and `capacity` are null, because the real use isn't known.
- `human_use` has `state`, `requested_at`, `waiting_for` (`id`, `ticket` and `terminal`), `changes` and `changed_at`. `state` is `off`, `finishing` while an agent still holds the iPhone, `ready` when nobody does, or null when `unavailable`. It comes from the same read as `holders`. If the field is missing, the script is too old to switch it.
- `changes` goes up by one each time and is never reset. If `changed_at` is later than `phone.recorded_at`, treat the build as history.
- `human on|off --expect <changes> --json` prints the same object plus `changed`, which is true only for the call that made the change. It prints it for exit codes 0 and 6. After any other result, read `status --json` again.
- `phone.revision` is null when the iPhone's build is unknown.

New fields can appear in version 1. Any other change raises the version. Tokens, passes, their hashes, command lines and chat are never included.

## How it stays safe

State is one SQLite file in `~/.local/state/ichido-device-queue/`, readable only by you. Every change is one transaction, so a killed command leaves either the old state or the new one, and the next command finishes granting.

An owner is a Herdr address plus the time that terminal was created, so a reused address is a different owner. The tool also checks that it really runs inside that terminal, or that it was given that terminal's pass.

If the file is damaged or newer than the script, the tool stops and leaves it alone. To start over, pause work, move the folder aside and repeat the first rollout.

Test changes with `scripts/test-device-queue.py`. It uses competing processes, a fake `hc` and temporary state, and never the real queue.
