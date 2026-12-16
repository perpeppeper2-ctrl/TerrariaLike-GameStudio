# ADR-0006: 1.0 Release Scope and Multiplayer Deferral

- **Status:** Accepted — approved by user `(ok)` at the Phase 1 gate (2026-12-16)
- **Date:** 2026-12-16
- **Decision owner:** Game Director + Technical Architect
- **Related:** `docs/GDD.md`, `docs/ROADMAP.md`, `docs/ACCEPTANCE_CRITERIA.md`, `docs/TECHNICAL_SPEC.md`

## Context

The long-term brief includes an expansive vision (multiplayer/PvP/guilds, trading, dedicated servers, 136 bosses, automation/factories, vehicles, space, extra dimensions, dynamic economy/city-building, etc.). Delivering that in the first release alongside core sandbox survival would make quality, testing, performance, and save integrity unachievable. A clear 1.0 boundary is required.

## Options considered

### Offline single-player 1.0 with explicit expansion backlog (chosen)

- 1.0 scope: PC + Android; Survival Adventure + Creative Mode; finite seeded worlds (Standard/Large), 5 biomes, 20 regular enemies, 5 bosses, 6 NPCs, gear/crafting/farming/fishing/cooking/alchemy/building, main + side + notice quests, English + Thai, accessibility, robust 4-slot local saves, performance targets.
- Deferred to post-1.0: all multiplayer/online features, full 136-boss roster, automation, vehicles/space, extra dimensions, full economy/city sim, mods, etc. (full list in GDD §2/§12 and ACCEPTANCE_CRITERIA §3).
- Architecture keeps simulation/presentation separated, seeds/versions deterministic, and content data-driven/stable-ID based so future expansion (and potentially authoritative-server multiplayer) is feasible without implementing speculative network code now.

### Include online multiplayer/PvP in 1.0

- Requires identity/accounts, authoritative server or trust model, replication, latency handling, anti-cheat, moderation, account/security/data handling, much larger test matrix, and backend operations; conflicts with offline-first scope and cannot be verified in this environment/roadmap without risking the core single-player release.
- Even client-hosted multiplayer would require protocol design, validation, cheat mitigation, and dedicated testing not planned in Phases 2–8.

## Decision

**1.0 is offline single-player only** on PC and Android. No networking, accounts, telemetry, cloud saves, or multiplayer code ships in 1.0; `networking/` remains a documented boundary only. **No multiplayer feature is accepted in 1.0.** Revisiting online play requires a new ADR and explicit user/scope approval; any future online design must use server-authoritative validation (never trust client state), input validation/rate limits, secure identity/session handling, and a tested anti-cheat/moderation plan before shipping.

## Consequences

- Positive: achievable scope, testable deterministic simulation, no backend/security/account burden in 1.0, simpler certification/privacy story, save/local-first reliability.
- Negative: no co-op/PvP in 1.0; some players expecting multiplayer must wait; future multiplayer may require refactoring simulation/state replication, though the separation keeps that path open.
- Long-term 136-boss target is documented as backlog, not a 1.0 claim. Adding any boss beyond the 5 launch bosses requires approved scope change and full design/implementation/testing.

## Revisit triggers

- After a stable 1.0 release, user/stakeholders explicitly request multiplayer and approve a dedicated design/ADR/phase plan.
- A future scope decision changes the 1.0 release boundary; this ADR must be superseded before any online code is merged.
