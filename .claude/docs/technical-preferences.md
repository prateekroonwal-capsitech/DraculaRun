# Technical Preferences

<!-- project.yaml at the repo root is the machine-readable source of truth for
     engine, specialists, naming, performance, platform, and testing.framework.
     This file is the human-readable LEGACY FALLBACK: agents and skills resolve
     each key from project.yaml first and fall back here only when the
     project.yaml key is absent. /setup-engine dual-writes both.
     Forbidden patterns and allowed libraries are NOT migrated — they live only
     in this file. Populated by /setup-engine; updated as decisions are made. -->

## Engine & Language

- **Engine**: Godot 4.7
- **Language**: GDScript
- **Rendering**: Mobile (project.godot `renderer/rendering_method="mobile"`)
- **Physics**: Jolt (Godot 4.7 default 3D)

## Input & Platform

<!-- Written by /setup-engine. Read by /ux-design, /ux-review, /test-setup, /team-ui, and /dev-story -->
<!-- to scope interaction specs, test helpers, and implementation to the correct input methods. -->

- **Target Platforms**: Mobile (Android, portrait 1080×1920); desktop only for testing
- **Input Methods**: Touch (mouse + Q/E/R/F keys for desktop testing)
- **Primary Input**: Touch (tap/drag to move, sun dial or slider)
- **Gamepad Support**: None
- **Touch Support**: Full
- **Platform Notes**: Safe-area insets (SafeAreaMargin), Android Back opens exit confirm, buttons ≥120 px on the 1080-wide canvas, no runtime-generated visuals

## Naming Conventions

- **Classes**: PascalCase (`class_name ShadowLevel`)
- **Variables**: snake_case
- **Signals/Events**: snake_case past tense (`level_completed`)
- **Files**: PascalCase matching the class (`ShadowRunFeature.gd`) — this project's existing convention, not the GDScript default
- **Scenes/Prefabs**: PascalCase (`Level01.tscn`, `ShadowRunHUD.tscn`); props snake_case (`barrel_hide.tscn`)
- **Constants**: UPPER_SNAKE_CASE

## Performance Budgets

- **Target Framerate**: 60 fps on a mid-range Android phone (not yet measured on hardware)
- **Frame Budget**: 16.6 ms; shade grid ≈3 ms while the sun moves (`rays_per_frame`)
- **Draw Calls**: [TO BE CONFIGURED]
- **Memory Ceiling**: [TO BE CONFIGURED]

## Testing

- **Framework**: Headless test scenes in `game/scenes/test/` and `level/LevelValidatorRunner.tscn` (exit 0 = pass); no gdUnit4
- **Minimum Coverage**: [TO BE CONFIGURED]
- **Required Tests**: Balance formulas, gameplay systems, networking (if applicable)

## Forbidden Patterns

<!-- Add patterns that should never appear in this project's codebase -->
- New project autoloads (only `ServiceRegistry`), `/root/...` service paths, raw `FileAccess` saves
- Runtime-generated visuals (screenshots, procedural textures) for UI/menu art — use static files in `game/assets/`

## Allowed Libraries / Addons

<!-- Add approved third-party dependencies here -->
- [None configured yet — add as dependencies are approved]

## Architecture Decisions Log

<!-- Quick reference linking to full ADRs in docs/architecture/ -->
- [No ADRs yet — use /architecture-decision to create one]

## Engine Specialists

<!-- Written by /setup-engine when engine is configured. -->
<!-- Read by /code-review, /architecture-decision, /architecture-review, and team skills -->
<!-- to know which specialist to spawn for engine-specific validation. -->

- **Primary**: godot-specialist
- **Language/Code Specialist**: godot-gdscript-specialist
- **Shader Specialist**: godot-shader-specialist
- **UI Specialist**: godot-specialist
- **Additional Specialists**: godot-gdextension-specialist (native code only)
- **Routing Notes**: Architecture rules in `docs/DEVELOPER_CHEATSHEET.md` (one autoload, injected services, saves via SaveManager)

### File Extension Routing

<!-- Skills use this table to select the right specialist per file type. -->
<!-- If a row says [TO BE CONFIGURED], fall back to Primary for that file type. -->

| File Extension / Type | Specialist to Spawn |
|-----------------------|---------------------|
| Game code (primary language) | godot-gdscript-specialist |
| Shader / material files | godot-shader-specialist |
| UI / screen files | godot-specialist |
| Scene / prefab / level files | godot-specialist |
| Native extension / plugin files | godot-gdextension-specialist |
| General architecture review | Primary |
