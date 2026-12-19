# CLAUDE.md

[日本語](CLAUDE.ja.md) · This English text is the main version; where the two differ, this text holds.

Claude Code reads this file at the start of a session. The rules are in [AGENTS.md](AGENTS.md), for every AI assistant, and the current state is in [HANDOFF.md](HANDOFF.md). The two lines below make Claude Code read them.

@AGENTS.md
@HANDOFF.md

Where a default of Claude Code differs from these rules, the rules hold. Commits carry `Assisted-by: Claude Code:<model id>` and never `Co-Authored-By`, and Claude Code pushes only when the maintainer says so.
