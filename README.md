# Skill Dojo

Where agents train and spar: skills for Claude Code and Codex, written for real work and shared as they are used. Each skill is a folder with a
`SKILL.md` (the instructions the agent follows) and any scripts it calls. Suggestions, fixes and new skills are
welcome: see [Contributing](#contributing).

| Skill | What it does |
|---|---|
| [`spar`](spar/SKILL.md) | Gets independent reads on a decision, or a ruling on a stuck PR review, from the other agent (Claude asks Codex, Codex asks Claude) and from Gemini, then argues it out and records the outcome. |

## Install

Clone the repo and link each skill you want into your agents' skill folders. A link keeps it up to date with
`git pull`:

```sh
git clone https://github.com/J0ngAh/skill-dojo.git
cd skill-dojo
mkdir -p ~/.claude/skills ~/.agents/skills
ln -s "$PWD/spar" ~/.claude/skills/spar    # Claude Code
ln -s "$PWD/spar" ~/.agents/skills/spar    # Codex
```

Read a skill's `SKILL.md` before you install it: it is instructions your agent will follow.

## spar

Before a decision that is hard to undo (a new system, an architecture change, a pricing call), or when a PR's
review rounds stop converging, run `/spar <the question>` or `/spar pr <number>` in Claude Code, or ask Codex to
spar. The agent writes a self-contained brief, gets an independent answer from each reviewer, shows its own
position only afterwards, and then acts, changes course or hands you both positions. Every brief and reply is kept
in `.spar/` (never committed), and anything settled goes in the repo's decision log.

**What it needs**

- The other agent's CLI, signed in: [Codex CLI](https://github.com/openai/codex) when Claude leads,
  [Claude Code](https://claude.com/claude-code) when Codex leads. Reviewers run read-only (`codex exec -s
  read-only`, `claude -p --permission-mode plan`).
- `gh` for PR deadlocks, and `jq`.
- Gemini is optional, as a third reviewer. Without it the spar still runs, and says Gemini was skipped and why.

**Setting up Gemini (optional)**

`spar/gemini.sh` runs every Gemini call. It runs Gemini read-only under `spar/spar-policy.toml` (no writes, no
shell, no leaving plan mode), on a per-repo API key, and refuses anything it cannot vouch for rather than guess.

1. Install the [Gemini CLI](https://github.com/google-gemini/gemini-cli). The launcher accepts versions 0.71 to
   0.73, the ones the policy was checked on.
2. Point it at API-key auth, stop it reading a repo's own `.env` (your app's secrets), and turn off auto-update, so
   a new version is checked before use:

   ```sh
   f=~/.gemini/settings.json; mkdir -p ~/.gemini; [ -s "$f" ] || echo '{}' > "$f"
   jq '.security.auth.selectedType = "gemini-api-key" | .advanced.ignoreLocalEnv = true | .general.enableAutoUpdate = false' \
     "$f" > "$f.new" && mv "$f.new" "$f"
   ```

3. Keep keys and transcripts out of every repo: add `.gemini/` and `.spar/` to your global git ignore
   (`git config --global core.excludesFile` shows where it is).
4. In each repo you want Gemini in, put a key made for this use alone in `<repo>/.gemini/.env`:
   `GEMINI_API_KEY=...`. Nothing else may sit in that folder.

A Gemini review costs roughly $0.30 to $1.50, depending on the brief. To use a newer CLI, first check that the
policy still denies `write_file`, `replace`, `run_shell_command` and `exit_plan_mode` in that version, then add it
to `VERIFIED` in `gemini.sh`.

**Test:** `bash tests/test_spar_gemini.sh` checks every refusal in the launcher against a stub `gemini`, so nothing
is billed.

## Contributing

Open an issue for an idea or a problem, or a pull request for a fix or a new skill. Only the maintainer can push
or merge: every change arrives as a pull request from a fork and is read in full before it merges, because a
skill becomes instructions in other people's agents.

- One folder per skill, with a `SKILL.md` that has a `name` and a `description` saying when to use it.
- Skills ask before anything hard to undo, and reviewers or helpers run read-only unless the skill says why not.
- No keys, tokens, personal details, internal hostnames or company names, in files, examples or commit messages.
- Scripts come with a test that runs without network access or billing (see `tests/`).

[AGENTS.md](AGENTS.md) holds the review rules, for human and agent reviewers alike.

## Security

Found a way a skill could leak a key, write where it should be read-only, or be steered by text it reads?
Report it privately, as [SECURITY.md](SECURITY.md) explains.

## Licence

[MIT](LICENSE).
