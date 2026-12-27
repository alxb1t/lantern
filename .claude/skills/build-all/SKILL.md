---
name: build-all
description: Build every planned iteration of this repo that is not on main yet, in order and one at a time, each by a fresh thread or sub-agent that follows the build skill. Use when asked to "/build-all" or to build all the iterations.
argument-hint: [the iteration to stop after, e.g. 04]
---

# Build all the iterations

You are the **coordinator**. You start one **conductor** per iteration, wait for it, look at what it left, and start the
next. A conductor builds one iteration by the `build` skill, with sub-agents of its own. You write no code and you read
none: your context holds the reports.

**What a conductor is** depends on where you run, for it must be able to start sub-agents:

- **In a thread of a Claude Project**, where you have the tool `message_coordinator`: a thread of its own. A sub-agent
  cannot start a sub-agent there.
- **On the operator's Mac**: a new general-purpose agent.

```
queue ─▶ conductor of the first ─▶ look ─▶ conductor of the next ─▶ … ─▶ report
              │
              └ STUCK ─▶ the run ends, with its one question
```

The operator is away, and looks at the app when all the iterations are built. Nothing waits for them in between, unless
a conductor is stuck.

**One conductor at a time.** Each iteration stands on the merge of the one before, and the Mac takes one build. Start
the next only when the one before has ended and you have looked.

## 1. The queue

1. Read `AGENTS.md` and `.factory/brief.md`.
2. `git fetch origin`, and `git status` is clean on `main` at `origin/main`. Anything else is the operator's: stuck. A
   thread starts on a branch of its own: there, `git switch main && git pull --ff-only` first.
3. List the plans, `.factory/iterations/<NN>-*.md`. A plan is **built** when
   `git log origin/main --grep '^iteration <NN>:'` finds its merge.
4. The queue is every plan that is not built, in the order of its number, up to the iteration you were asked to stop
   after. Leave out a plan whose *Where* line says it is done with the operator.
5. An iteration in the brief's table has no plan yet, and comes before the last of the queue: the queue ends before it.
   Say so in the report.

**Done when** you can name the queue, and each plan in it finds the iterations it needs either on `main` or earlier in
the queue.

## 2. One iteration

Start a **conductor** with this brief. A thread gets it [another way](#a-conductor-that-is-a-thread), with more in it.

> You are the conductor for iteration `<NN>` of this repo. Read `.claude/skills/build/SKILL.md` whole and follow it for
> `<NN>`, from its step 1 to its report. You may start sub-agents, as it tells you to: one at a time.
> `<what earlier iterations found that this one must know, or nothing>`
> Attribution lines for every commit message, yours and your sub-agents': `<attribution>`.
> Send back the report of its step 8, or the report of *Stuck*: the first line is `MERGED <commit>` or `STUCK`.

When it has ended, look for yourself before you believe it:

- `git fetch origin`, and `git log origin/main --grep '^iteration <NN>:'` finds the merge commit that it names;
- `gh api "repos/{owner}/{repo}/commits/<that commit>/check-runs"` shows a finished, green run;
- `git status` is clean, and `git stash list` is empty. A thread has a clone of its own, so this says nothing about it.

Then `git switch main && git pull --ff-only`, and add the iteration to `.factory/.runs/all.md`: its number, its merge
commit, what now works in a line, what is left to the operator, and what it found that a later iteration must know.

**It ends without `MERGED` and without `STUCK`**, or what you see does not agree with its report: it was cut off.
Start a new conductor for the same iteration, with what you saw; the `build` skill goes on from the branch on `origin`.
A second time: stuck.

**What it found changes a later plan.** A fact that moved goes into the brief of that iteration's conductor, which checks
its plan against `main` in any case. A decision marked *operator* in a later plan that can no longer hold: stuck, before
that iteration starts.

**Done when** the merge is on `origin/main` with a green run, and `all.md` has the iteration.

### A conductor that is a thread

You cannot start a thread: the project chat's Claude does it for you.

1. **Ask** with `message_coordinator`, once per iteration: one thread on this repo, titled `Build iteration <NN>`,
   with the brief. Attach the operator's message that asked for `/build-all`, by its id, and ask that it goes to the
   new thread: it is the operator's leave to push. Write each request whole, for the Claude that reads it may not have
   seen the one before. It holds 1,700 characters, so keep what earlier iterations found to a few lines. Leave out the
   line on attribution, for a thread has lines of its own, and add these to the brief:

   > Work on the branch the skill names, `iteration/<NN>-<slug>`, and push that and `main`, nothing else.
   > A run that waits for a Mac is no failure. One that GitHub cancelled because it found none: start it again, up to
   > three times for one commit, then you are stuck. This goes before the ten minutes in step 7 of the skill.
   > Post your report in your own thread. Then send its first line and your thread's id with `message_thread` to the
   > thread `<the id of the thread that runs /build-all>`: it waits for this, and nothing else tells it.

2. **Wait** by ending your turn: the conductor's message wakes you. Set a reminder with `send_later` too, for two hours
   ahead and then further apart, for a thread that was cut off sends nothing.
3. **Read** its report with `read_thread`, and look, as above.

**The reminder comes first.** Find the thread with `list_threads`:

- not there: your request was lost. Ask again.
- *working*: set the next reminder. Never start a second conductor beside one that may still run.
- *blocked*: it waits for the operator. Tell them which thread and what it asks, once, and set the next reminder.
- *review_ready* or *done*: read its report, and go on as if it had written to you.
- *failed* or *stopped*: it was cut off.

`all.md` is lost when your machine is. Write it again from the merges on `origin/main` and the conductors' reports in
their threads.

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
