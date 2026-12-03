# ADR-0168 — Nested component override paths and per-instance appearance

- Status: Accepted by the owner 2026-12-01 3:47 PM EST (E1 §A and §B designs, all recommendations: D-141-0..4, D-APP-0..4). Model built by lane E2M on 2026-12-01 as an unverified candidate (nothing compiled on the Windows PC; awaiting Codex verification on the Mac). Inspector breadcrumb / Layers rows and the instance Fill / Border / Effects sections: lane E2U.
- Date: 2026-12-01
- Decision source: OD-141 (LANE-V owner decisions 2026-11-26 7:40 PM EST; design `_quick-scratch/handoff/phaseE/E1.md` §A); owner default 2026-12-01 3:20 PM EST "component instances get per-instance Fill/Border/Effects overrides with Reset to original" (design E1 §B).
- Requirements: SF-0903-002, SF-0905-003, SF-0905-007, SF-0901-003/007 (nesting budget), SF-0309 (schema).
- Builds on: ADR-0018 (definitions, amended), ADR-0029 (variants), OD-034 (instances inside definitions), OD-018 (slots), OD-019 (retained conflicts).
- Schema: document schema 29 (one shared bump with OD-167, OD-080 A, OD-142); clipboard envelope v9.

## Decision 1 — nested override paths (OD-141)
- Key: `component.path.v1.<s1>/<s2>/…/<sn>.<typed key>` on any component copy (page, site chrome graph or inside a definition — D-141-2 B).
  `s1` is a component instance node of the copy's definition, each next step an instance node of the definition the previous step links to;
  1 ≤ n ≤ `CanonicalComponentGraph.maximumNestingDepth − 1` (7); canonical lowercase UUIDs separated by `/`.
- Typed key = the suffix of the one-level key `component.instance.v1.<typed key>`: `text.<id>`, `visibility.<id>`, `choice.<id>`,
  `media.<id>`, `action.<id>`, `slot.<id>`, `variant.<axisID>` (inner copy's variant choice, D-141-3 A) and `appearance.<styleKey>`.
  Values follow the one-level key's rules; authored only. First build: a path slot state may only be `empty` (supplying contents to an inner
  slot needs path membership of supplied roots, not built).
- Precedence (approved): page path value → value authored on the inner copy inside the outer definition → inner default. Implemented by one
  push-down rule at expansion (`CanonicalComponentPaths.pushDown`): before an inner copy expands, every path value of the outer copy whose
  first step is that copy is written onto it one level shorter (a one-level key when one step remains), replacing its own value. Canvas,
  Preview, export, Check Website and Detach share it (`ComponentGraphResolver.expandNested` and `projected`).
- A path that stops resolving is retained, validates, draws nothing and is listed by `CanonicalComponentPaths.conflicts` (OD-019); reset is
  an ordinary property removal.
- Budget: one-level values, path values and appearance groups share `CanonicalComponentOverrides.maximumOverridesPerInstance` (128).
- Copy paths: `ComponentDefinitionGraphCopy.remap` rewrites steps and typed IDs through its maps (`CanonicalComponentPaths.remappedKey`).

## Decision 2 — per-instance appearance (D-APP-1 A, D-APP-2 A, D-APP-3 A, D-APP-4 A)
- Key: `component.instance.v1.appearance.<styleKey>`; the value is exactly what the definition root stores under `<styleKey>`. Path form
  `component.path.v1.<path>.appearance.<styleKey>`.
- Groups (atomic; a group with any key replaces the root's whole group, after the variant): Fill (`style.opacity`, `style.fill.layers.v1*`,
  `style.flow.v1.*`, `style.glass.v1.*`, fill token; legacy `style.fill` is replaced but never stored), Border & Corners
  (`style.box.v1.border.*`, `style.box.v1.radius.uniform`, border token), Shadow & Effects (`style.box.v1.shadow.*`, outer-shadow token).
  Excluded: inner spacing / content box, clipping, typography, reusable styles, image fill.
- Validation: each group is checked by the existing root validators on a probe node (a Frame at node level; the definition root's kind at
  expansion — a group the root cannot show is kept and not drawn).
- Reset to original: `CanonicalInstanceAppearance.resetCommand(group:instance:pageID:)` — one batch, one undo entry. An edit back to the
  definition's values is a reset (`editCommand`). Default state only; hover/pressed stay in Styles & States.

## Consequences
- Documents without the new keys export byte-identical output; schema ≤ 28 files carrying them are malformed; clipboard v ≤ 8 refuses them.
- Remaining (not built in wave E2): path membership for supplied inner slots; `validateTransition` refusal of silent retargeting of a step;
  Inspector resolution with an "authored in outer definition" source (derive from `innerInstance(at:from:definitions:)`); colour-token remap of
  appearance values on cross-project paste and library import; token in-use counting for appearance values.
