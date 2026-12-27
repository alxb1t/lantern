---
name: cloud-trial
description: Find out what a cloud session can do for this repo's build, by trying each thing once. Use when asked to "/cloud-trial", before the iterations are built in the cloud.
---

# Cloud trial

The iterations are to be built by cloud sessions, with GitHub's Mac runner as the compiler. This trial tries each
thing that build relies on, once, and reports what came back. You build nothing of the app.

Read `AGENTS.md` first, its section *In a cloud session* above all.

Try each row. A row that fails is a result, not a reason to stop: write down the command and what it printed, and go on.

| | try | how |
|---|---|---|
| 1 | what this machine is | `uname -a`; is `swift` found; is `gh` found; who you are, `id -u` |
| 2 | a frame of the design as a picture | `make frame NAME=popover-normal.dark`, then look at the picture it names |
| 3 | a push | a branch `trial/cloud` from `origin/main`; add one comment line to `docs/probes/Sources/look/main.swift`; commit; `git push origin trial/cloud` |
| 4 | the runs on that push | the push starts two workflows, `check` and `probe`. Poll `gh api "repos/{owner}/{repo}/commits/<sha>/check-runs"` once a minute until both have finished. Note for each how long it waited and how long it ran |
| 5 | a run that GitHub cancelled without a runner | when row 4 shows one: `gh api -X POST "repos/{owner}/{repo}/actions/runs/<run>/rerun"`. Does it start again? |
| 6 | a job's log | `gh api "repos/{owner}/{repo}/actions/jobs/<job>/logs"` for the job `look`: find the line that begins with `picture:` |
| 7 | a picture from the runner | the artifact `look` of the `probe` run: list with `gh api "repos/{owner}/{repo}/actions/runs/<run>/artifacts"`, fetch with `gh api "repos/{owner}/{repo}/actions/artifacts/<id>/zip" > look.zip`, unzip, and look at `look.png`. Say what it shows |
| 8 | a sub-agent that starts a sub-agent | start a general-purpose agent with the brief: "Start one general-purpose agent, ask it to answer PONG, and send back what it answered." |
| 9 | a second session beside you | if you are the coordinator of a Claude Project: start one thread, ask it to run `git log --oneline -1` in this repo and send back the line |
| 10 | a push to `main` | do not push. Say only whether `git push --dry-run origin HEAD:main` is refused |
| 11 | Swift on this machine | install the toolchain for Linux into your home folder, as `https://www.swift.org/install/linux/` says; then `swift build` and `swift test` at the repo's root. Note how long the install took and what each command printed. A download the network refuses: say which address. With it, a builder would compile the part with no looks in seconds, without a run on GitHub |

**Report**, one screen: a table of the eleven rows, each with *yes*, *no* or *not tried*, and the line of output that
shows it. Then the three longest waits you saw, and anything that surprised you.

Leave `main` as it is. The branch `trial/cloud` stays on `origin`: a cloud session cannot delete a branch, and the
operator removes it.
