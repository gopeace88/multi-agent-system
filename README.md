# MAS — Multi-Agent System for Claude Code

A Claude Code plugin that runs a full 6-phase SDLC pipeline (PM → Architect → Developer → QA → DevOps → Reflect) for any goal you give it, and improves its own skill files after every run.

---

## How It Works

Each `/mas <goal>` invocation runs six phases in sequence, with a user confirmation checkpoint between phases:

| Phase | Agent | Output |
|-------|-------|--------|
| 1 | PM | `context/prd.md` — product requirements |
| 2 | Architect | `context/design.md` — architecture design |
| 3 | Developer | `context/implementation.md` — code, tests-first (TDD) |
| 4 | QA | `context/qa-report.md` — test results (retries up to 3x) |
| 5 | DevOps | git commit of verified code |
| 6 | Reflect | edits skill files based on what went wrong this run |

Agents communicate only through files in `context/`. No information passes through memory or inline text between phases.

### Self-Improvement (Phase 6)

MAS improves itself — after each run, it analyzes failures and edits its own skill files. Phase 6 reads `context/run.log` and all output files, identifies which agent instructions were ambiguous or missing, makes targeted edits to the relevant `~/.claude/skills/mas-*/SKILL.md` files, and commits the changes with an `improve:` prefix. Only skill files with evidence of a problem are touched.

---

## Install

```bash
git clone <repo-url> ~/00.Projects/multi-agent-system
cd ~/00.Projects/multi-agent-system
bash install.sh
```

The installer:
- Creates symlinks from `skills/*/` into `~/.claude/skills/`
- Prints the exact JSON snippet to add to `~/.claude/settings.json`
- Is idempotent — safe to re-run after pulling updates

After running, open `~/.claude/settings.json` and merge in the hook JSON printed by the installer.

---

## Usage

```
/mas Build a REST API for a todo list with SQLite storage
```

MAS announces each agent before invoking it, shows a summary at each checkpoint, and asks for confirmation before proceeding. If QA fails three times, it stops and surfaces the full failure output.

---

## Project Structure

| Path | Description |
|------|-------------|
| `skills/mas/SKILL.md` | Orchestrator — runs the 6-phase pipeline |
| `skills/mas-pm/SKILL.md` | PM agent — writes PRD from goal |
| `skills/mas-architect/SKILL.md` | Architect agent — writes design from PRD |
| `skills/mas-developer/SKILL.md` | Developer agent — implements with TDD |
| `skills/mas-qa/SKILL.md` | QA agent — runs tests, writes report |
| `skills/mas-devops/SKILL.md` | DevOps agent — commits verified code |
| `hooks/` | Claude Code hook scripts |
| `context/` | Per-run outputs (created at runtime) |
| `install.sh` | Symlink installer |

---

## Meta

Built with Superpowers. Next version built by MAS itself.
