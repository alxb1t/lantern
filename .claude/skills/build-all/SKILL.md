---
name: build-all
description: Build every planned iteration of this repo that is not on main yet, in order and one at a time, each by a fresh sub-agent that follows the build skill. Use when asked to "/build-all" or to build all the iterations.
argument-hint: [the iteration to stop after, e.g. 04]
---

# Build all the iterations

You are the **coordinator**. You start one **conductor** per iteration, wait for it, look at what it left, and start the
next. A conductor builds one iteration by the `build` skill, with sub-agents of its own. You write no code and you read
none: your context holds the reports.

```
queue ─▶ conductor of the first ─▶ look ─▶ conductor of the next ─▶ … ─▶ report
              │
              └ STUCK ─▶ the run ends, with its one question
```

The operator is away, and looks at the app when all the iterations are built. Nothing waits for them in between, unless
a conductor is stuck.

**One conductor at a time.** This Mac takes one build. Start the next only when the one before has ended and you have
looked.

## 1. The queue

1. Read `AGENTS.md` and `.factory/brief.md`.
2. `git fetch origin`, and `git status` is clean on `main` at `origin/main`. Anything else is the operator's: stuck.
3. List the plans, `.factory/iterations/<NN>-*.md`. A plan is **built** when
   `git log origin/main --grep '^iteration <NN>:'` finds its merge.
4. The queue is every plan that is not built, in the order of its number, up to the iteration you were asked to stop
   after. Leave out a plan whose *Where* line says it is done with the operator.
5. An iteration in the brief's table has no plan yet, and comes before the last of the queue: the queue ends before it.
   Say so in the report.

**Done when** you can name the queue, and each plan in it finds the iterations it needs either on `main` or earlier in
the queue.

## 2. One iteration

Start a **conductor**, a new general-purpose agent, with this brief:

> You are the conductor for iteration `<NN>` of this repo. Read `.claude/skills/build/SKILL.md` whole and follow it for
> `<NN>`, from its step 1 to its report. You may start sub-agents, as it tells you to: one at a time.
> `<what earlier iterations found that this one must know, or nothing>`
> Attribution lines for every commit message, yours and your sub-agents': `<attribution>`.
> Send back the report of its step 8, or the report of *Stuck*: the first line is `MERGED <commit>` or `STUCK`.

When it returns, look for yourself before you believe it:

- `git fetch origin`, and `git log origin/main --grep '^iteration <NN>:'` finds the merge commit that it names;
- `gh api "repos/{owner}/{repo}/commits/<that commit>/check-runs"` shows a finished, green run;
- `git status` is clean, and `git stash list` is empty.

Then `git switch main && git pull --ff-only`, and add the iteration to `.factory/.runs/all.md`: its number, its merge
commit, what now works in a line, what is left to the operator, and what it found that a later iteration must know.

**It returns without `MERGED` and without `STUCK`**, or what you see does not agree with its report: it was cut off.
Start a new conductor for the same iteration, with what you saw; the `build` skill goes on from the branch on `origin`.
A second time: stuck.

**What it found changes a later plan.** A fact that moved goes into the brief of that iteration's conductor, which checks
its plan against `main` in any case. A decision marked *operator* in a later plan that can no longer hold: stuck, before
that iteration starts.

**Done when** the merge is on `origin/main` with a green run, and `all.md` has the iteration.

## 3. Report

When the queue is empty, one screen for a person who did not watch:

- each iteration built, with its merge commit and what now works, as a command to see it;
- what is left to the operator, gathered from every iteration, in the order to do it;
- findings refused, with the reason;
- what comes next: the iterations with no plan yet, and the one that is done with the operator.

## Stuck

A conductor is stuck, or you are. The run ends there: no later iteration starts.

1. `main` stays as it is. The stuck iteration's branch is on `origin`, pushed by its conductor.
2. Report: the iterations built, with their merge commits; where the run stopped; the conductor's report of *Stuck*, whole;
   and the one question to answer. Say how to go on once it is answered: `/build <NN>` for that iteration, then
   `/build-all`.
