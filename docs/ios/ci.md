# iPhone CI

Wait for both [pull request checks](../../.github/workflows/ci.yml) before merging.

- `shared` runs Swift 6.2 tests and VoiceCoachSelfTest on Linux.
- `ios` runs [the complete simulator suite](../../scripts/test-ios.sh) using Xcode 26.6 and a disposable iPhone 17. The Mac hosts Xcode. The frozen Mac app has no PR build or manual review step.

## Where did the time go?

**Before checkout** — A job with zero steps and no assigned runner can indicate [hosted runner contention](https://docs.github.com/en/actions/reference/runners/github-hosted-runners). Check GitHub’s annotations. The first attempt uses `macos-26-intel` to avoid the congested arm64 pool. Reruns use `macos-26` (Apple silicon). Both pin the same Xcode version. A different pool can still have a queue.

**During build and test** — Check the toolchain, runtime list, simulator creation and test timestamps. Every 30 seconds the script reports that the command is still running. Read the Xcode output for test progress and failures. CI enables Swift optimization for acoustic analysis while keeping Debug and testability. Local runs use the project's normal Debug settings. To reproduce the CI flags locally, run `GITHUB_ACTIONS=true ./scripts/test-ios.sh`.

**After a failure** — [Retry CI](../../.github/workflows/retry-ci.yml) requests up to five retries if the workflow failed and the only unfinished job is a cancelled `ios` job with no steps and no runner. A cancelled workflow, compiler error or failing test needs separate investigation. Check the attempt number before rerunning anything manually.
