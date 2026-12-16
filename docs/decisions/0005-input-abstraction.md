# ADR-0005: Input Abstraction — Device-Independent `InputIntent`

- **Status:** Accepted — approved by user `(ok)` at the Phase 1 gate (2026-12-16)
- **Date:** 2026-12-16
- **Decision owner:** Technical Architect + Gameplay Programmer
- **Related:** `docs/UI_UX_SPEC.md`, `docs/ARCHITECTURE.md`, `docs/TECHNICAL_SPEC.md`

## Context

The game targets keyboard/mouse, controller, and Android touch. Gameplay code must behave identically across devices and be testable headlessly without synthesizing raw OS events for every system. Options: gameplay reads Godot `Input`/InputMap actions directly; each device has its own controller layer; a single `InputIntent` snapshot built by `InputRouter`.

## Options considered

### `InputIntent` snapshot via `InputRouter` (chosen)

- `InputRouter` maps keyboard/mouse, controller, and touch UI controls into one typed snapshot per tick (`move_x`, pressed/held flags, hotbar select, aim pointer/axis, menu flags).
- Gameplay systems (`PlayerController`, `InteractionService` consumers) read only `InputIntent`; tests can feed deterministic intents without a display/device.
- Rebinding/touch layouts live in the router/settings, not scattered through gameplay scripts.
- UI screens still use native Godot Control input/events for accessibility and focus navigation.

### Direct `Input`/InputMap in gameplay scripts

- Less initial code, but device-specific branches spread across gameplay; headless tests need `Input.parse_input_event` hacks and action-map setup; rebinding/touch customization becomes fragile.
- Mixing UI and gameplay input in the same scripts increases coupling.

### Per-device controller classes

- Flexible but duplicates common logic and invites divergent behavior; harder to test and maintain.

## Decision

Adopt a single `InputRouter` node that translates keyboard/mouse, controller, and touch into an `InputIntent` snapshot on gameplay ticks. Gameplay code must not read raw device events/actions. UI screens consume native UI input. Default bindings, rebinding, hold/toggle options, touch layout customization, and aim modes are stored through `SettingsStore`. Exact `InputIntent` fields are documented in `docs/ARCHITECTURE.md` and `docs/UI_UX_SPEC.md`.

## Consequences

- Positive: device parity, testability, centralized rebinding/accessibility, clean separation of UI and gameplay input.
- Negative: one additional translation layer and careful handling of edge cases (touch multi-touch, controller hot-plug, text input focus, pause/inventory toggles, pointer aim while UI is open).
- Mitigations: integration tests feed synthetic intents/events; device/layout tests in Phase 6/8.

## Revisit triggers

- A required platform/device input cannot be represented by the intent fields.
- UI/gameplay focus handling conflicts require a revised input architecture.
