# ADR-0172 — Regular, native smoke and full verification

**Status** Accepted. **Requirements** SF-0201-002/008, SF-1605-008,
SF-1902-007/008. **Decision** OD-031 follow-up.

Routine pull requests and pushes to main run repository checks, the
complete regular target and one curated native smoke job. Dispatch SiteForge
CI manually on the exact candidate ref for major native UI changes. Version
tag pushes (`v*`) and manual dispatches run repository checks, the complete
regular target and all eight broad native shards. The separate unsigned alpha
workflow retains its full gate. The local major-change and pre-commit gate
continues to use Full Verification.

The profiles share the full UI timing manifest and the smoke catalog in
`scripts/ci-ui-smoke.txt`. Every built UI selector must appear exactly once
in the full manifest, even for routine CI. Each smoke entry must be an exact
current member of that manifest and cannot use an owner-only skip. CI resolves
the profile once from its event and passes it to the shard plan and all
receipts. The aggregate requires the matching SHA and profile, exact jobs and
per-method outcomes. Missing and extra results, timeouts and unapproved skips
fail the gate. The three existing owner-only exceptions remain full-only.

SiteForge Testing's Regular Tests and UI Tests use the active scope. UI Smoke
Tests reads the same source-fingerprint-bound catalog and resolves every
method against fresh build products. Full Verification runs both complete
targets and the repository checks. The existing collector, independent
results, progress, pause/resume and cancellation stay in use.

The launch readiness vocabulary and pure pointer-translation arithmetic now
run in the regular target against the same helpers used by real native
journeys. The broad inventory retains all native journeys, including actual
window placement, keyboard and accessibility, application-to-Safari handoff
and the larger editing/export workflows. Routine smoke retains keyboard launch
at Welcome, practical-minimum shell, keyboard-accessible document commands,
authored canvas input and Preview refresh.
