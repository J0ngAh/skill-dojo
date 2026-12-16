# Security

## Reporting a problem

Please report privately through GitHub: open the repository's **Security** tab and choose **Report a
vulnerability**. Do not open a public issue or pull request for a security problem.

Say which skill, what you found, how to reproduce it, and what it would let someone do.

## In scope

- A skill, or a script it calls, that can leak a key or token, or send it somewhere it is not needed.
- A reviewer or helper that can write, run commands or leave read-only mode when the skill says it is read-only:
  for `spar`, any way past `spar/spar-policy.toml` or a check in `spar/gemini.sh`.
- Text an agent reads while running a skill (a brief, a reply, a PR comment) that can make it act.
- Hidden instructions in a skill: invisible characters, encoded text, or text that reads differently to an agent
  than to a person.

## Out of scope

- Bugs in the agents and CLIs the skills call (Claude Code, Codex, Gemini CLI, `gh`): report those to their makers.
- A setup that ignores the README, such as a shared or production key in `.gemini/.env`.
