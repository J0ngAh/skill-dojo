---
name: spar
description: Get independent reads from the other agent (Claude asks Codex, Codex asks Claude) and from Gemini, then argue it out. Use before a new or materially changed system, architecture, product or pricing decision, when a PR has reached 3 Codex review rounds without a clean result, or when asked to spar.
argument-hint: <the question or decision, or "pr <number>" for a review deadlock>
allowed-tools: Bash(codex exec:*), Bash(claude -p:*), Bash(~/.claude/skills/spar/gemini.sh:*), Bash(~/.agents/skills/spar/gemini.sh:*), Bash(gh:*), Bash(git:*), Bash(mkdir:*), Bash(cat:*), Bash(date:*), Read, Write, Edit, Grep, Glob
---

Get the other agent's independent read on the accompanying request. One file serves both agents
(Claude via `~/.claude/skills/spar`, Codex via `~/.agents/skills/spar`, both symlinks to this
folder: see the README); only step 2 differs by who is running it.

There are two modes. **Decision** (the default): a choice that has not been made yet. **Deadlock**
(`pr <number>`): a PR where review rounds are not converging and someone has to rule.

## 1. Write the brief, don't forward the question

The other agent sees the repo and nothing else: not this conversation, not what was just ruled
out, not why. A bare question gets a confident answer to the wrong question. Write a
self-contained brief to a scratch file.

**Decision mode.** Include:

- the actual decision and what turns on it
- the constraints that are already fixed (and are not up for debate)
- what has already been tried or ruled out, and the evidence; cite the decision-log row if there is one
- the options on the table, described neutrally
- where to look: the files, tables, logs or commands that bear on it

Leave your own position out of this brief. It goes in step 3. An agent that reads your answer
first mostly grades it; you want its answer, not its marking.

**Deadlock mode.** Collect the open threads with `gh` (the finding, the code at the PR head, the
reply it got). For each one give the finding verbatim, the file and lines, and the reply verbatim.
Both positions are already public, so include them. Say which commit is the head.

**For Gemini, inline what it can't fetch.** It reads files but cannot run commands or read `.git`,
so put any diff, log, `gh` output or test result the question turns on into the brief itself.

**Ask for the reply in this shape**, so it can be acted on and compared:

- Decision mode: `RECOMMENDATION` (one paragraph), `EVIDENCE` (file:line or command output per
  claim, or the word "unverified"), `RISKS` (what breaks if this is wrong), `WOULD CHANGE MY MIND`
  (the specific evidence).
- Deadlock mode, per finding: `VALID` (must be fixed in this PR), `INVALID` (with the reason), or
  `OUT OF SCOPE` (real, but not this PR's job), each with evidence.

Tell it to check claims against the code rather than reason from the description, to skip style
points, and to disagree if it disagrees. A reviewer who agrees quickly has added nothing.

Start every brief, including the second one, with: "You are the reviewer in an existing spar. Answer
this brief directly. Do not invoke the spar skill, and do not call `claude`, `codex` or `gemini`." The skill
is installed for both agents, so without that line the reviewer can start a spar of its own.

Pipe the brief in from the file; never build a long prompt inline in the shell.

## 2. Run it: read-only, from the repo or worktree the question is about

- **You are Claude**, ask Codex:
  `codex exec -C <dir> -s read-only -m gpt-6.3-astra -c model_reasoning_effort="xhigh" -o <scratch>/reply-1.txt - < <scratch>/brief-1.txt`
  (`gpt-6.3-astra` works on Codex CLI 0.177.1; use your strongest Codex model).
- **You are Codex**, ask Claude:
  `cd <dir> && claude -p --permission-mode plan < <scratch>/brief-1.txt > <scratch>/reply-1.txt`
- **Either way, also ask Gemini**, in parallel with the same brief, through the launcher next to
  this file:
  `~/.claude/skills/spar/gemini.sh <dir> <scratch>/brief-1.txt <scratch>/gemini-1.txt`
  (Codex: `~/.agents/skills/spar/gemini.sh`, the same file). Never call `gemini` directly: the launcher
  holds every check that keeps the key and the account right. It runs Gemini 4 Neon read-only (a
  policy removes its write, shell and exit-plan-mode tools) on the repo's own spar-only key in the
  git-ignored `.gemini/.env` at the root of the main checkout, which the user adds (one key per repo, so each
  bills to that repo's own account). It refuses a nearer or symlinked key, any other file in a `.gemini/`, a worktree outside
  the main checkout, unset Gemini settings, and a CLI version the policy hasn't been tested on. Never read the key file.
  - **Exit 3, skipped**: its stderr says why (no key, settings, a stray `.gemini/`). Carry on with the
    other agent and pass the reason to the user in your result. For a missing key, add what it's for: "Gemini
    4 Neon as a read-only third reviewer in `/spar`, about $0.30-1.50 a call", and which account.
  - **Any other non-zero exit, or a reply that is cut off or lacks the asked-for sections** (in deadlock
    mode, a ruling per finding): Gemini failed. Carry on with the other agent but say so in your result
    and the transcript ("Gemini: failed, <why>"), distinct from "Gemini: skipped (<why>)": a broken
    Gemini setup must not pass silently.
- **The other agent's CLI is missing, the call fails (including a sandbox or network refusal), or
  the reply is empty, cut off or lacks the asked-for sections**: no spar happened, whatever Gemini said. Do not act on the decision; stop and
  say so in your result. Never record an empty reply as a spar.

Each call is a fresh session. Do not resume an earlier one: a reviewer that has already ruled
tends to defend its ruling.

If it needs more than about ten minutes, that's the wrong question. Narrow it.

## 3. Decision mode only: now show your hand

Read the replies. If they reach your own conclusion by their own routes and raise nothing new,
the spar is done; say so and skip to step 4.

Otherwise send a second brief to each reviewer you disagree with or that raised something new,
again as a fresh call (`brief-2.txt`, `reply-2.txt`; `gemini-brief-2.txt`, `gemini-2.txt` for
Gemini): the first
brief, its reply verbatim, then what you think, the strongest case against your view, and exactly
where you disagree with its reply and on what evidence. Ask it to hold or move on each point and
to end with `VERDICT: AGREE`, `DISAGREE` or `PARTLY`, plus what would settle what remains.

Two calls per reviewer is the ceiling. There is no third.

## 4. Argue it out, then act or escalate

Report what each reviewer said, then your own response: where each is right, where it's wrong,
and what you're doing. Do not defer to one because it's a second opinion, and do not dismiss it
because you already had a plan. If it caught something real, say so plainly and change course.
Counting heads settles nothing: two voices agreeing does not outvote a third that has evidence.

- **Settled** (you agree, or you were persuaded, or it was): act on it.
- **Deadlock mode**: Gemini is the neutral judge here (Codex raised the findings). Fix a finding
  that both rule `VALID`, or that one rules `VALID` with correctness, security or data-loss evidence
  you have checked at the PR head. A split on scope or judgment goes in the PR description as a
  follow-up, and one that touches a hard rule goes to the user. Fix those in one final push and answer
  the other threads with the reasoning. That push gets one more Codex review (a single extra round) so the
  summary covers the head; then stop. Anything it still raises goes in the PR description as a
  follow-up. Do not start another round to chase a clean result.
- **Still split on something that matters**: stop. Do not act. Give the user both positions in a few
  lines each, the evidence each rests on, and what would settle it. Two agents disagreeing after
  an honest argument is a finding, not a failure.

## 5. Save the transcript locally, and the decision in the committed log

**Transcript, always, never committed.** Write it to `.spar/` at the root of the repo's main
checkout, never in a temporary worktree:

- Find the root: `ROOT=$(dirname "$(git rev-parse --path-format=absolute --git-common-dir)")`.
- Create `$ROOT/.spar/` if it is missing. If `git -C "$ROOT" check-ignore -q .spar` fails, add
  the line `.spar/` to `$(git rev-parse --path-format=absolute --git-common-dir)/info/exclude`.

Write `.spar/YYYY-MM-DD-<slug>.md` (if that name is taken, add `-2`, `-3` and so on; never overwrite
a transcript), even when the spar settled nothing: that a question was
asked and dropped is itself worth the audit. Four parts, in order:

1. A title that is the question, then a line: date · mode · who led · who reviewed (each reviewer,
   or why Gemini is missing) · read-only.
2. **Outcome** in one or two sentences (settled, changed course, or escalated), and a link to the
   decision-log row if there is one.
3. Every brief you sent and every reply from each reviewer, verbatim. Do not summarise them: the point of the file
   is the working, and a summary of an argument is just the winner's version of it.
4. Your response: what you took, what you rejected and why.

**Decision log, committed.** If the spar settled something that will outlive this session, add a
row to the right log, following that log's existing columns: the decision, why, the strongest
objection, and what evidence would change it, with the transcript's file name.

- The repo's `docs/spec.md` decision log, in the same commit as any code it goes with. Company-wide
  decisions can go in a decision log your organisation keeps for them.
  A repo with no `docs/spec.md` uses `docs/decisions.md` (create it with a one-line header).

The row is the committed record, which every machine and agent can see; the transcript is the
local working material behind it. Write the row, don't paste the transcript into it. Before a new
spar, read the relevant log and cite any row that already bears on the question.
