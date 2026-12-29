# Trying Ichido on a real iPhone

`scripts/device-ui.sh` drives the installed Ichido with XCUITest, so an agent can check a screen on the connected iPhone without iPhone Mirroring. **It never sends anything.** It opens Sample practices only, and it never installs, changes or removes Ichido.

The runner is a separate project, `ios/DeviceUI/IchidoDeviceUI.xcodeproj`. It finds Ichido by its bundle ID, so the app needs no test code and CI doesn't build it. It installs one extra app on the iPhone, `IchidoDeviceUI-Runner`.

## Run it

Reserve the build folder and then the iPhone in the device queue, and keep both until you finish. Release the iPhone only after the last step.

```sh
export DEVICE_QUEUE=<path to scripts/device-queue>             # only if your branch lacks it
scripts/device-ui.sh build <UDID>
scripts/device-ui.sh check <UDID> --ticket <ticket> --rev <commit>    # read-only
scripts/device-ui.sh run <UDID> test2AskAICancelsTwice --ticket <ticket> --rev <commit> --change <number>
```

| Test | What it proves |
| --- | --- |
| `test1OpensSamplePractices` | The banner and the synthetic practice are on screen |
| `test2AskAICancelsTwice` | Moving the review → Recording 2 → the exact question in **Review question**, then **Ask AI** opened and closed. All of it twice, from a new sample library |

Each `run` is one attempt. **Read the result before you run again.** A pass means Xcode’s result bundle holds exactly that test, once, passed. The output names the runner’s commit and the Ichido commit you gave.

- `SETUP BLOCKED` (exit 2) means no test ran. It says nothing about Ichido.
- `TEST FAILED` (exit 1) means the test ran. Its `BLOCKED` line gives the step.

**Review question** proves the full text. The iOS sheet may show a shortened preview, and the output says which one it saw.

`run` refuses to start on an iPhone unless:

- The queue’s own `check` says this terminal holds the iPhone for the same `--rev`. The queue records what its holder said is installed. It can’t read the build from the iPhone.
- `--change` is the number the last `check` printed. A new number means a person took the iPhone, so check again and confirm that Ichido is in Sample practices.
- Nobody has asked for the iPhone back. If someone has, start nothing and release it. A test that is already running finishes first, in one to two minutes.
- You may end the open copy of Ichido, because starting a test ends it. Either Ichido is closed, or one of these applies.

**Your own idle sample.** Add `--own-sample`. The owner has cleared this case for good, so don’t ask again, even if the screen is on. With it **you state** that Sample practices is idle and nobody has used it since your last run, and that nothing is being recorded, saved or picked. The script checks that the iPhone, queue grant, terminal, full commit, change number and process are the ones your last passing run left. After a failed run, a release, a handback or a new process, it refuses.

**Any other running Ichido.** Ask whoever used it. If they say it can close, add `--replace-pid <PID>` with the PID from `check`. Add `--attended` if they also agreed while the screen is on. An idle screen doesn’t show whether someone is recording or writing, and `--attended` alone clears nothing.

## What a person has to do

- **Unlock the iPhone** if `check` says it is locked.
- **Allow UI automation.** iOS can ask for the passcode a few seconds after a run starts and gives up after about 15 seconds. Ask the person to hold the iPhone first. Agents never answer this or any other prompt.

## Rules for new tests

- Every tap goes through `SampleApp.tap`, which checks for the orange **Sample practices** banner and for open prompts. Add a control to `SampleApp.Control` only if it can’t record, play, copy, share or pick an app.
- Look for one known label at a time. Never print `debugDescription`, list the iOS share sheet or save a screenshot. The sheet can show personal apps and people.
- Print results with `evidence`. The script keeps those lines and the pass or fail, then deletes the log and result bundle. The test plan keeps no screenshots or recordings and never retries.
- A test that sends something doesn’t belong here. It needs its own approval and its own target.

## Signing

Builds use the team in the project and a development profile already on the Mac. The script never passes `-allowProvisioningUpdates`, so it can’t change the Apple account. If signing fails, stop and ask.
