---
name: mac-pass
description: Run, on the operator's MacBook, every proof that a cloud session could not run, and write each result into docs/mac-pass.md. Use when asked to "/mac-pass", after iterations were built in the cloud.
---

# The Mac pass

Cloud sessions wrote the code, and GitHub's Mac compiled and tested it. Neither has the operator's battery, sensors,
services or disk. `docs/mac-pass.md` lists every proof that waits for them. You run each one here, on the MacBook.

```
main, green ─▶ make check here ─▶ each row: run, compare, write the result ─▶ pictures ─▶ report
```

**One heavy thing at a time**, and nothing heavy beside another build that runs on this Mac: before a row that
loads the Mac, such as `make peak`, read the load, and wait while it is well above what is usual for this Mac. The
usual load may stand above the cores.

## 1. Start

1. Read `AGENTS.md` and `.factory/brief.md`.
2. `git fetch origin`; `main` is clean and at `origin/main`. Anything else is the operator's: stop and say so.
3. `make check`, once. Red here and green on GitHub: that is the first finding. Repair it as in step 3 before any row.

## 2. Each row without a result

1. Read the point of *Done when* that the row names, in its plan.
2. Run the command. Keep its output in a scratch folder of your own, from `mktemp -d`.
3. Compare with *what it must show*, and write the result into the row: `yes` with the figure that shows it, or
   `no` with what came back. A figure of the operator's Mac is fine there; a name of the operator's software or
   folders is not: this repo is public.

Rows that start the app follow the rule of `AGENTS.md`: a data folder of their own, nothing installed, no prompt
answered, and what you started is stopped.

## 3. A row that says no

- The code is wrong, and the repair is small: write the test that shows it on a pretend Mac, see it fail, repair,
  `make check` green. Commit as `mac pass: <what now works>`, on a branch `mac-pass/<date>`.
- The plan's fact was wrong for this Mac: correct `docs/readings.md`, and the code that rested on it, the same way.
- It breaks a decision marked *operator*, or the repair is an iteration's worth: write the result, change nothing,
  and put the question in the report.

## 4. Pictures

`make pictures`, then for each picture its frame with `make frame` (what the frames stand for:
`design/SPEC.md`). Look at both. A difference in size, tokens, text
or positions is a row of its own in `docs/mac-pass.md`, with the two file names.

## 5. End

1. Every row has a result. Push the branch, wait for GitHub's run, merge into `main` as
   `mac pass: <how many rows>, <how many repaired>`, and push.
2. Report, one screen: the rows that said yes, as a count; each row that said no, with what came back and what you
   did; the questions for the operator; and what iteration 8 must look at.
