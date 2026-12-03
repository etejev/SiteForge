# ADR-0166: Central workspace command registry

- Status: Accepted — owner approval 2026-11-26 8:17 PM EST (LANE-V-OWNER-DECISIONS, "Central command registry") and
  2026-12-01 3:47 PM EST (backlog designs E1–E4: all recommendations approved; D-REG-a/b/c = A). Recorded as **OD-166**.
  Built by lane E1U on 2026-12-01 (Windows, not compiled); **unverified until Codex builds and runs the selectors below**.
- Requirements: every SF-xxxx-006 ("Equivalent commands and contextual menus MUST use the central command registry and
  consistent validation"), SF-0306-002 (nudge undo coalescing), SF-0803/0804/0805-006 (sheets reachable by keyboard).
- Related: ADR-0014 (canvas transforms, V20 nudge table), ADR-0087 (Mirror Layout), ADR-0165 (shared site header/footer),
  C4 layer commands (`DocumentCommand.renameNode`, `LayerCommandRegistry`).

## Context
Menus (`SiteForgeCommands`, `SiteForgeSupplementaryCommands`), the toolbar, three context menus, accessibility custom
actions, the canvas key handler and three closed Quick Open enums each wrote their own titles, shortcuts and enabled
checks. No workspace sheet was reachable from Quick Open. The document `CommandRegistry` (CommandKernel) holds document
commands only; its `CommandName` is Codable and appears in persisted history, so UI commands must not join it.

## Decision
1. A separate **workspace command layer** in `SiteForge/WorkspaceCommandRegistry.swift` (app target):
   - `enum WorkspaceCommandID: String, CaseIterable` with stable dotted raw values (`site.fonts.present`,
     `edit.history.present`, `view.nudge.left.1`, `layer.rename`, `layer.lock.toggle`, `page.siteHeader.make`, …).
     Raw values are never reused or renamed; Quick Open rows use `quickOpen.command.<rawValue>`.
   - `WorkspaceCommandTable.descriptors`: the single table (title, help, keywords, menu + group + order, shortcut,
     surfaces, accessibility identifier, `requiresNoTextFocus`, kind, feature flag).
   - `@MainActor enum WorkspaceCommandRegistry`: `availability(_:in:textFocusIsActive:) -> CommandAvailability` and
     `perform(_:in:textFocusIsActive:) -> Bool` switch over the id and **delegate to the existing WorkspaceShellState
     methods** (`transformAvailability`, `canManageProjectFonts`, `siteChromeCommandAvailability`, C4's
     `LayerCommandRegistry.renameRefusal/lockRefusal`, …). No validation is duplicated; every document change still goes
     through the existing typed commands, so history, undo and validation are unchanged.
   - Central text-focus gate: `requiresNoTextFocus` commands are disabled while inline text editing is active or a native
     text responder has focus (menu passes `nativeTextResponderIsActive`).
2. **Builders**: `RegistryMenuButton`, `WorkspaceFileMenuItems`, `WorkspaceNudgeMenuItems`, `WorkspaceLayerMenuItems`,
   `WorkspaceSiteChromeMenus`, `WorkspaceMirrorLayoutToggle`, `QuickOpenRegistryCommandRows`.
3. **Quick Open** lists every `.quickOpen` descriptor (Actions scope). Unavailable commands stay listed, dimmed, with
   their reason, and do not perform (D-REG-c A). A chosen command is queued and runs after the Quick Open sheet closes
   (`queueQuickOpenCommand` → `completeQuickOpenDismissal`), so commands that open a sheet present cleanly. The legacy
   `QuickOpenViewAction` / `QuickOpenInsertAction` / `QuickOpenPageAction` rows stay (their identifiers are used by UI
   tests); their commands are not duplicated as registry rows.
4. **Placement**: site-wide sheets stay in the File group (D-REG-a A). Rename Layer… / Lock have no menu-bar shortcut
   (D-REG-b A). New items: View › Move Selection Left/Right/Up/Down 1 px (⌥⌘ + arrow) and 10 px (⇧⌥⌘ + arrow), View ›
   Mirror Right-to-Left Layout, Selection › Rename Layer… / Lock·Unlock / Select Parent, Page › Header ▸ / Footer ▸
   (Make This the Site Header…, Use Site Header, Detach Site Header, No Header on This Page, Delete Site Header…),
   Page › Edit Site Header & Footer, Page › Copy Header & Footer to Pages….
5. **Shortcut policy as data**: `WorkspaceShortcutPolicy.systemReserved` (Control-arrows, ⌘Space, ⌥⌘Space, ⌥⌘Esc,
   ⇧⌘3/4/5, ⌃Space, ⌃⌥Space, ⌥⌘8, ⌥⌘=, ⌥⌘-, ⌘H, ⌥⌘H, ⌘Q, ⌘,, ⌘M, ⌘`), the VoiceOver ⌃⌥ family, and
   `handWrittenMenuShortcuts` (menu items not yet migrated). Unit tests assert that no two menu-bar shortcuts collide and
   none is reserved.
6. **No schema impact.** The registry is code. `CommandName`, persisted history (4), the document schema (28) and
   WebsiteMetadata (3) are unchanged. Shortcut customization is out of scope; if it ever comes it lives in app
   preferences, never in the document.

## Migration (incremental)
Migrated in this batch: File-group sheets (Website Settings… → Component Libraries…, Project Upgrade Details…),
Edit › Show History…, Page › New Page…, View › nudges, Selection layer commands, Page › Header/Footer, the canvas
context menu Rename/Lock, Quick Open. Titles, order, shortcuts, feature flags and accessibility identifiers are
unchanged. Not migrated yet (still hand-written; listed in `handWrittenMenuShortcuts`): New/Open/Close/Save/Save As/
Revert, Undo/Redo, pasteboard, Insert menu, Isolate/Text/Select Next/Previous, Zoom/Fit/Grid/Pan/guides/snapping in
the View menu, Form/Preview/Build menus, the toolbar, `NavigatorLayerContextMenu` Cut/Copy/Duplicate/Move/Nest, the AX
custom actions and the canvas `keyDown` table. Each later batch moves items without changing titles, shortcuts or
identifiers, and deletes their `handWrittenMenuShortcuts` entry.

Behavior changes (approved): the menu nudges perform with `.keyboard` provenance so held-key repeats coalesce into one
undo step (`keyboard-move`, SF-0306-002); all menu nudges are off while a native text field has focus (central gate;
before, only inline text editing disabled Move Selection Right).

## Consequences
- One place to change a title, shortcut or refusal reason; Quick Open and Help-menu search reach every migrated command.
- `WorkspaceCommandRegistry.availability` runs on every menu validation: it reuses the existing caches and never scans
  the whole site except C4's rename/lock refusals (per selection) and the site-chrome mode (per page).
- New Swift files: `SiteForge/WorkspaceCommandRegistry.swift` (app target SiteForge) and
  `Tests/SiteForgeTests/WorkspaceCommandRegistryTests.swift` (SiteForgeTests) must be added to SiteForge.xcodeproj.
- Each Commands render evaluates ~30 registry availabilities (nudges, layer, site chrome, File) and every menu row observes
  the window state (`ObservedRegistryMenuButton`, review R7-F1); Codex profiles menu validation during pan/zoom (R7-F6).
- Registry ids added by lane F2: `assets.import.present` (File › Import Assets…, flag `import.staged-assets`),
  `snapshots.automatic.toggle` (File › Turn On/Off Automatic Snapshots, flag `versions.automatic-snapshots`),
  `versions.compare.visual` (File › Compare Versions Visually…, flag `versions.rendered-compare`); no shortcuts (D9 A).
- Not built (D-REG-b A): Return renames a focused Layers row (review R19-F5).

## Verification (Mac)
`SiteForgeTests/WorkspaceCommandRegistryTests` (all), `SiteForgeTests/SelectionModelTests/testQuickOpenListsRegistryCommandsBesideTheLegacyActions`,
`SiteForgeUITests/SiteForgeLaunchTests` Quick Open and menu journeys; manual: View menu shows 8 nudges with ⌥⌘/⇧⌥⌘ arrows,
⇧⌘O → "fonts" → Return opens Project Fonts, Layers row context menu Rename… → type → Return, Lock toggles the badge,
Page › Header › Use Site Header + ⌘Z.
