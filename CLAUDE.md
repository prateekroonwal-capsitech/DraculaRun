# Shadow Run (DraculaRun)

Read `CONTEXT.md` first: it is the handoff file (what the game is, what was done, what is next). Update its Changelog and TODO when you finish a task.

**Work queue:** section 9 of `CONTEXT.md` is the only to-do list. Start a round only when the user says so, run its checks, tick it there, and commit each task on its own.

**Commits and PRs:** never add a `Co-Authored-By: Claude ...` trailer, a "Generated with Claude Code" line, or any Claude name to commit messages, pushes or PR descriptions.

## Technology Stack

- **Engine**: Godot 4.7
- **Language**: GDScript
- **Build System**: SCons (engine), Godot Export Templates
- **Asset Pipeline**: Godot Import System + custom resource pipeline

Engine, specialists, naming and commands for the Claude-Code-Game-Studios skills live in `project.yaml` (primary) and `.claude/docs/technical-preferences.md` (mirror).

## Engine Version Reference

<!-- ENGINE-REFERENCE-IMPORT: the line under this comment is engine-specific,
     and there is none until an engine is set. /setup-engine, the grow's record
     step and /project-settings (engine.name) write
     @docs/engine-reference/<engine>/VERSION.md here for the chosen engine. Skills
     that need the pinned version read that file on demand either way. -->
@docs/engine-reference/godot/VERSION.md
