# AGENTS.md

Shared skills for Claude Code and Codex: each top-level folder is one skill, with a `SKILL.md` and the scripts
it calls. A skill is instructions that run inside other people's agents, with their keys and their repos, so a
change is judged by what it makes those agents do.

- Never commit keys, tokens, personal details, internal hostnames or company names.
- Reviewers and helpers a skill starts run read-only unless the skill says why not.
- Scripts keep their test in `tests/`, runnable with no network and no billing. Checks: `bash tests/test_spar_gemini.sh`.
- Pull requests from anyone but the maintainer wait for the maintainer to merge, however clean the review.

## Review guidelines

For Codex's GitHub reviews of this repo:

- Flag what would break or endanger something: incorrect behaviour, security problems or exposed secrets, data
  loss, and changed behaviour with no test. Mark these P0 or P1.
- In this repo, these are P1 as well:
  - A skill or script that writes, runs shell commands or leaves plan mode where it says it is read-only, or that
    weakens a check in `spar/gemini.sh` or a rule in `spar/spar-policy.toml`.
  - A key, token or credential read, printed, logged or sent anywhere it is not needed.
  - Instructions that let text the agent reads (a brief, a reply, a PR comment, a web page) steer it into acting.
  - A network call, download or install the skill's description does not mention.
  - Hidden or obfuscated instructions: invisible characters, encoded text, or text that reads differently to an
    agent than to a person.
- Do not flag wording, tone, formatting or style in prose, naming preferences, or refactors the change did not need.
- In docs, flag only statements that are wrong against the code, or instructions that cannot be followed as written.
- One finding per root cause. If you are not confident a finding is real, leave it out.
