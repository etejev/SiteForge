import AppKit
import SwiftUI

// ADR-0166 / OD-166 (lane E1U, 2026-12-01): the central workspace command
// registry. One table names every workspace (UI) command once: title, help,
// keywords, menu placement, shortcut, surfaces and identifier. Menus, Quick
// Open, the canvas and Layers context menus and the Inspector read it, so the
// same command has the same title, shortcut, availability and refusal reason
// everywhere (spec SF-xxxx-006: "Equivalent commands and contextual menus MUST
// use the central command registry and consistent validation").
//
// Workspace commands present sheets, toggle view state, step the selection or
// call an existing typed document command. They are NOT `CommandName` values
// (that enum is Codable and part of persisted history); every document change
// still goes through the existing typed commands and domain registries, so
// validation stays in one place. Availability and perform delegate to the
// existing WorkspaceShellState methods; nothing is validated twice.
//
// Migration is incremental (ADR-0166 "Migration"): this wave routes Quick Open,
// the View menu nudges, the Selection menu layer commands, the Page menu
// Header/Footer commands and the File-group sheets through the table. Titles,
// shortcuts and positions are unchanged; legacy hand-written menu items keep
// their shortcuts and are listed in `WorkspaceShortcutPolicy.handWrittenMenuShortcuts`
// so collisions are tested against the whole menu bar.

// MARK: - Identifiers

/// Stable raw values (never reuse or rename one; UI tests and Quick Open
/// identifiers `quickOpen.command.<rawValue>` use them).
enum WorkspaceCommandID: String, CaseIterable, Identifiable, Sendable {
    // File (site-wide sheets stay in the File group: D-REG-a A)
    case websiteSettings = "site.settings.present"
    case collections = "site.collections.present"
    case projectFonts = "site.fonts.present"
    case projectMedia = "site.media.present"
    /// OD-130 (ADR-0170, D9 A: no shortcut): File › Import Assets… (lane F2, R9-F5).
    case importAssets = "assets.import.present"
    case recolorSVG = "site.svgRecolor.present"
    case languages = "site.languages.present"
    case projectUpgradeDetails = "file.upgradeDetails.present"
    case snapshots = "site.snapshots.present"
    case compareVersions = "site.compareVersions.present"
    /// OD-050a/b (ADR-0169, no shortcut): the E1S rows (lane F2, R7-F4).
    case automaticSnapshots = "snapshots.automatic.toggle"
    case compareVersionsVisually = "versions.compare.visual"
    case componentLibraries = "site.componentLibraries.present"
    // Edit
    case showHistory = "edit.history.present"
    // Page
    case newPage = "page.new.present"
    case copyHeaderFooter = "page.chromeCopy.present"
    case editSiteChrome = "page.siteChrome.edit"
    case siteHeaderMake = "page.siteHeader.make"
    case siteHeaderUse = "page.siteHeader.use"
    case siteHeaderDetach = "page.siteHeader.detach"
    case siteHeaderNone = "page.siteHeader.none"
    case siteHeaderDelete = "page.siteHeader.delete"
    case siteFooterMake = "page.siteFooter.make"
    case siteFooterUse = "page.siteFooter.use"
    case siteFooterDetach = "page.siteFooter.detach"
    case siteFooterNone = "page.siteFooter.none"
    case siteFooterDelete = "page.siteFooter.delete"
    // Selection (C4 layer commands; D-REG-b A: no menu-bar shortcut)
    case renameLayer = "layer.rename"
    case toggleLayerLock = "layer.lock.toggle"
    case selectParent = "layer.selectParent"
    // View
    case quickOpen = "view.quickOpen.present"
    case compareBreakpoints = "view.compareBreakpoints.present"
    case zoomIn = "view.zoom.in"
    case zoomOut = "view.zoom.out"
    case actualSize = "view.zoom.actual"
    case fitDocument = "view.zoom.fitDocument"
    case toggleGrid = "view.grid.toggle"
    case nudgeLeft1 = "view.nudge.left.1"
    case nudgeRight1 = "view.nudge.right.1"
    case nudgeUp1 = "view.nudge.up.1"
    case nudgeDown1 = "view.nudge.down.1"
    case nudgeLeft10 = "view.nudge.left.10"
    case nudgeRight10 = "view.nudge.right.10"
    case nudgeUp10 = "view.nudge.up.10"
    case nudgeDown10 = "view.nudge.down.10"
    case increaseWidth1 = "view.width.increase.1"
    case mirrorRightToLeft = "view.mirrorRightToLeft.toggle"
    // Preview
    case previewInSafari = "preview.safari"
    case canvasDevicePreview = "preview.canvasDevice"
    // Build
    case buildDiagnostics = "build.diagnostics.present"
    case checkWebsite = "build.checkWebsite"

    var id: String { rawValue }

    /// View menu order (V20 / ADR-0014 amendment): 1 px then 10 px.
    static let nudgeCommands: [WorkspaceCommandID] = [
        .nudgeLeft1, .nudgeRight1, .nudgeUp1, .nudgeDown1,
        .nudgeLeft10, .nudgeRight10, .nudgeUp10, .nudgeDown10,
    ]
    static let siteHeaderCommands: [WorkspaceCommandID] = [
        .siteHeaderMake, .siteHeaderUse, .siteHeaderDetach, .siteHeaderNone, .siteHeaderDelete,
    ]
    static let siteFooterCommands: [WorkspaceCommandID] = [
        .siteFooterMake, .siteFooterUse, .siteFooterDetach, .siteFooterNone, .siteFooterDelete,
    ]
}

enum WorkspaceCommandMenu: String, CaseIterable, Sendable {
    case file, edit, insert, page, component, selection, view, form, preview, build
}

enum WorkspaceCommandSurface: String, CaseIterable, Sendable {
    case menuBar, toolbar, canvasContext, layerContext, inspector, quickOpen, accessibilityAction
}

enum WorkspaceCommandKind: String, Sendable {
    case presentSheet, viewState, selection, documentEdit, transform
}

// MARK: - Shortcuts

enum WorkspaceKey: Hashable, Sendable {
    case character(Character)
    case leftArrow, rightArrow, upArrow, downArrow
    case returnKey, delete, escape, space, tab
}

struct WorkspaceModifiers: OptionSet, Hashable, Sendable {
    let rawValue: Int
    static let command = WorkspaceModifiers(rawValue: 1 << 0)
    static let shift = WorkspaceModifiers(rawValue: 1 << 1)
    static let option = WorkspaceModifiers(rawValue: 1 << 2)
    static let control = WorkspaceModifiers(rawValue: 1 << 3)
}

struct WorkspaceShortcut: Hashable, Sendable {
    enum Scope: String, Sendable {
        /// A main-menu key equivalent.
        case menuBar
        /// Handled by the focused canvas view (plain arrows, Shift-arrows, Return, Tab).
        case focusedCanvas
    }

    let key: WorkspaceKey
    let modifiers: WorkspaceModifiers
    let scope: Scope

    init(_ key: WorkspaceKey, _ modifiers: WorkspaceModifiers = [], scope: Scope = .menuBar) {
        self.key = key
        self.modifiers = modifiers
        self.scope = scope
    }

    /// The key and modifiers without the scope, for collision checks.
    var chord: WorkspaceShortcut { WorkspaceShortcut(key, modifiers, scope: .menuBar) }

    /// macOS order: Control, Option, Shift, Command, then the key.
    var displayText: String {
        var text = ""
        if modifiers.contains(.control) { text += "\u{2303}" }
        if modifiers.contains(.option) { text += "\u{2325}" }
        if modifiers.contains(.shift) { text += "\u{21E7}" }
        if modifiers.contains(.command) { text += "\u{2318}" }
        switch key {
        case .character(let character): text += String(character).uppercased()
        case .leftArrow: text += "\u{2190}"
        case .rightArrow: text += "\u{2192}"
        case .upArrow: text += "\u{2191}"
        case .downArrow: text += "\u{2193}"
        case .returnKey: text += "\u{21A9}"
        case .delete: text += "\u{232B}"
        case .escape: text += "\u{238B}"
        case .space: text += "Space"
        case .tab: text += "\u{21E5}"
        }
        return text
    }

    var keyEquivalent: KeyEquivalent {
        switch key {
        case .character(let character): KeyEquivalent(character)
        case .leftArrow: .leftArrow
        case .rightArrow: .rightArrow
        case .upArrow: .upArrow
        case .downArrow: .downArrow
        case .returnKey: .return
        case .delete: .delete
        case .escape: .escape
        case .space: .space
        case .tab: .tab
        }
    }

    var eventModifiers: EventModifiers {
        var result: EventModifiers = []
        if modifiers.contains(.command) { result.insert(.command) }
        if modifiers.contains(.shift) { result.insert(.shift) }
        if modifiers.contains(.option) { result.insert(.option) }
        if modifiers.contains(.control) { result.insert(.control) }
        return result
    }
}

/// Shortcut policy as data (ADR-0166 §5), checked by WorkspaceCommandRegistryTests.
enum WorkspaceShortcutPolicy {
    /// macOS and VoiceOver own these; the app never receives them reliably.
    static let systemReserved: Set<WorkspaceShortcut> = [
        WorkspaceShortcut(.leftArrow, [.control]), WorkspaceShortcut(.rightArrow, [.control]),
        WorkspaceShortcut(.upArrow, [.control]), WorkspaceShortcut(.downArrow, [.control]),
        WorkspaceShortcut(.space, [.command]), WorkspaceShortcut(.space, [.command, .option]),
        WorkspaceShortcut(.escape, [.command, .option]),
        WorkspaceShortcut(.character("3"), [.command, .shift]), WorkspaceShortcut(.character("4"), [.command, .shift]),
        WorkspaceShortcut(.character("5"), [.command, .shift]),
        WorkspaceShortcut(.space, [.control]), WorkspaceShortcut(.space, [.control, .option]),
        WorkspaceShortcut(.character("8"), [.command, .option]), WorkspaceShortcut(.character("="), [.command, .option]),
        WorkspaceShortcut(.character("-"), [.command, .option]),
        WorkspaceShortcut(.character("h"), [.command]), WorkspaceShortcut(.character("h"), [.command, .option]),
        WorkspaceShortcut(.character("q"), [.command]), WorkspaceShortcut(.character(","), [.command]),
        WorkspaceShortcut(.character("m"), [.command]), WorkspaceShortcut(.character("`"), [.command]),
    ]

    /// The VoiceOver modifier family (Control-Option + key) is reserved as a whole.
    static func isVoiceOverChord(_ shortcut: WorkspaceShortcut) -> Bool {
        shortcut.modifiers.isSuperset(of: [.control, .option])
    }

    /// Menu-bar items still written by hand in WorkspaceShellView (not yet
    /// migrated; titles in comments). Keep in sync when a menu item changes.
    /// The tool-rail single-letter keys are `.focusedCanvas`-like and not listed.
    static let handWrittenMenuShortcuts: [String: WorkspaceShortcut] = [
        "New": WorkspaceShortcut(.character("n"), [.command]),
        "Open…": WorkspaceShortcut(.character("o"), [.command]),
        "Close Window": WorkspaceShortcut(.character("w"), [.command]),
        "Save": WorkspaceShortcut(.character("s"), [.command]),
        "Save As…": WorkspaceShortcut(.character("s"), [.command, .shift]),
        "Undo": WorkspaceShortcut(.character("z"), [.command]),
        "Redo": WorkspaceShortcut(.character("z"), [.command, .shift]),
        "Select All": WorkspaceShortcut(.character("a"), [.command]),
        "Cut": WorkspaceShortcut(.character("x"), [.command]),
        "Copy": WorkspaceShortcut(.character("c"), [.command]),
        "Paste": WorkspaceShortcut(.character("v"), [.command]),
        "Paste in Place": WorkspaceShortcut(.character("v"), [.command, .shift]),
        "Duplicate": WorkspaceShortcut(.character("d"), [.command]),
        "Insert Frame at Center": WorkspaceShortcut(.character("f"), [.command, .shift]),
        "Insert Text at Center": WorkspaceShortcut(.character("t"), [.command, .shift]),
        "Insert Button at Center": WorkspaceShortcut(.character("b"), [.command, .shift]),
        "Insert Link at Center": WorkspaceShortcut(.character("l"), [.command, .shift]),
        "Insert Form at Center": WorkspaceShortcut(.character("m"), [.command, .shift]),
        "Insert Section in Flow": WorkspaceShortcut(.character("1"), [.command, .option]),
        "Insert Stack at Center": WorkspaceShortcut(.character("2"), [.command, .option]),
        "Insert Grid at Center": WorkspaceShortcut(.character("3"), [.command, .option]),
        "Insert Selected Image at Center": WorkspaceShortcut(.character("i"), [.command, .shift]),
        "Import and Insert Image…": WorkspaceShortcut(.character("i"), [.command, .option]),
        "Isolate Selection": WorkspaceShortcut(.returnKey, [.command, .option]),
        "Exit Isolation": WorkspaceShortcut(.returnKey, [.command, .option, .shift]),
        "Edit Selected Text": WorkspaceShortcut(.returnKey, []),
        "Commit Text Edit": WorkspaceShortcut(.returnKey, [.command]),
        "Select Next Object": WorkspaceShortcut(.character("]"), [.command]),
        "Select Previous Object": WorkspaceShortcut(.character("["), [.command]),
        "Pan Left": WorkspaceShortcut(.leftArrow, [.option]),
        "Pan Right": WorkspaceShortcut(.rightArrow, [.option]),
        "Pan Up": WorkspaceShortcut(.upArrow, [.option]),
        "Pan Down": WorkspaceShortcut(.downArrow, [.option]),
        "Add Horizontal Guide": WorkspaceShortcut(.character("h"), [.command, .control]),
        "Add Vertical Guide": WorkspaceShortcut(.character("v"), [.command, .control]),
        "Remove Selected Guide": WorkspaceShortcut(.delete, [.command, .option]),
        "Suppress Snapping": WorkspaceShortcut(.character("s"), [.command, .option]),
        "Validate Selected Form Locally": WorkspaceShortcut(.character("v"), [.command, .option]),
        "Toggle Focus Mode": WorkspaceShortcut(.character("f"), [.command, .option, .shift]),
        "Presentation Mode": WorkspaceShortcut(.character("p"), [.command, .option, .shift]),
    ]
}

// MARK: - Descriptors

struct WorkspaceCommandDescriptor: Identifiable, Sendable {
    let id: WorkspaceCommandID
    let title: String
    let help: String
    let keywords: [String]
    let menu: WorkspaceCommandMenu?
    let group: Int
    let order: Int
    let shortcut: WorkspaceShortcut?
    let surfaces: Set<WorkspaceCommandSurface>
    /// Existing identifiers are kept verbatim; nil when the surface sets its own.
    let accessibilityIdentifier: String?
    /// Disabled while inline text editing or a native text field has focus.
    let requiresNoTextFocus: Bool
    let kind: WorkspaceCommandKind
    /// Listed only while this flag is on (same flags as today's menu items).
    let featureFlag: FeatureFlagID?
}

enum WorkspaceCommandTable {
    private static let menuAndQuickOpen: Set<WorkspaceCommandSurface> = [.menuBar, .quickOpen]

    private static func entry(
        _ id: WorkspaceCommandID, _ title: String, menu: WorkspaceCommandMenu?, group: Int = 0, order: Int,
        shortcut: WorkspaceShortcut? = nil, surfaces: Set<WorkspaceCommandSurface> = menuAndQuickOpen,
        kind: WorkspaceCommandKind, help: String, keywords: [String] = [], identifier: String? = nil,
        requiresNoTextFocus: Bool = false, flag: FeatureFlagID? = nil
    ) -> WorkspaceCommandDescriptor {
        WorkspaceCommandDescriptor(id: id, title: title, help: help, keywords: keywords, menu: menu, group: group,
                                   order: order, shortcut: shortcut, surfaces: surfaces,
                                   accessibilityIdentifier: identifier, requiresNoTextFocus: requiresNoTextFocus,
                                   kind: kind, featureFlag: flag)
    }

    private static func nudge(_ id: WorkspaceCommandID, _ direction: String, _ key: WorkspaceKey, step: Int, order: Int) -> WorkspaceCommandDescriptor {
        entry(id, "Move Selection \(direction) \(step) px", menu: .view, group: 3, order: order,
              shortcut: WorkspaceShortcut(key, step == 10 ? [.command, .option, .shift] : [.command, .option]),
              surfaces: [.menuBar, .quickOpen, .canvasContext, .accessibilityAction], kind: .transform,
              help: "Moves the selection \(step) px \(direction.lowercased()) on the canvas.",
              keywords: ["nudge", "move", "arrow"], requiresNoTextFocus: true)
    }

    private static func chrome(_ id: WorkspaceCommandID, _ title: String, order: Int, help: String, footer: Bool) -> WorkspaceCommandDescriptor {
        entry(id, title, menu: .page, group: footer ? 3 : 2, order: order,
              surfaces: [.menuBar, .quickOpen, .inspector], kind: .documentEdit, help: help,
              keywords: footer ? ["footer", "site footer", "shared"] : ["header", "site header", "shared"])
    }

    /// The single table. Order inside a menu group is `order`.
    static let descriptors: [WorkspaceCommandDescriptor] = [
        // File › site-wide sheets (titles and order exactly as today's File group).
        entry(.websiteSettings, "Website Settings…", menu: .file, order: 0, kind: .presentSheet,
              help: "Opens Website Settings: site name, search defaults, page titles and descriptions, and custom code.", keywords: ["site", "settings"]),
        entry(.collections, "Collections…", menu: .file, order: 1, kind: .presentSheet,
              help: "Opens the collections editor.", keywords: ["cms", "items"]),
        entry(.projectFonts, "Project Fonts…", menu: .file, order: 2, kind: .presentSheet,
              help: "Opens the project's fonts.", keywords: ["fonts", "typefaces"]),
        entry(.projectMedia, "Video & Audio…", menu: .file, order: 3, kind: .presentSheet,
              help: "Opens the project's video and audio files.", keywords: ["media", "video", "audio"]),
        entry(.importAssets, "Import Assets…", menu: .file, order: 4, kind: .presentSheet,
              help: "Reviews images, fonts, video, audio and captions from files and folders, then imports them as one undoable change.",
              keywords: ["assets", "import", "images", "folder"], flag: .stagedAssetImport),
        entry(.recolorSVG, "Recolor Selected SVG…", menu: .file, order: 5, kind: .presentSheet,
              help: "Recolors the selected SVG image.", keywords: ["svg", "color"]),
        entry(.languages, "Languages…", menu: .file, order: 6, kind: .presentSheet,
              help: "Opens the website's languages and translations.", keywords: ["translations", "locale"], flag: .siteLanguages),
        entry(.projectUpgradeDetails, "Project Upgrade Details…", menu: .file, group: 1, order: 0, kind: .presentSheet,
              help: "Shows what changed when this project was upgraded.", keywords: ["migration", "upgrade"]),
        entry(.snapshots, "Snapshots…", menu: .file, group: 2, order: 0, kind: .presentSheet,
              help: "Opens the project's named snapshots.", keywords: ["versions", "backup", "restore"], flag: .namedSnapshots),
        entry(.automaticSnapshots, "Turn On Automatic Snapshots", menu: .file, group: 2, order: 1, kind: .documentEdit,
              help: "Keeps automatic snapshots of this project when saving. Save the project to keep the setting.",
              keywords: ["automatic", "snapshots", "backup", "versions"], flag: .automaticSnapshots),
        entry(.compareVersions, "Compare Versions…", menu: .file, group: 2, order: 2, kind: .presentSheet,
              help: "Compares two versions of the project.", keywords: ["diff", "versions"], flag: .versionComparison),
        entry(.compareVersionsVisually, "Compare Versions Visually…", menu: .file, group: 2, order: 3, kind: .presentSheet,
              help: "Opens Compare Versions in its Visual view: both versions of a page rendered side by side.",
              keywords: ["visual", "diff", "versions", "rendered"], flag: .renderedComparison),
        entry(.componentLibraries, "Component Libraries…", menu: .file, group: 2, order: 4, kind: .presentSheet,
              help: "Opens the component libraries.", keywords: ["library", "components"], flag: .componentLibraries),
        // Edit
        entry(.showHistory, "Show History…", menu: .edit, order: 0, shortcut: WorkspaceShortcut(.character("y"), [.command]),
              kind: .presentSheet, help: "Shows the undo history.", keywords: ["undo", "history"]),
        // Page. New Page… keeps its Quick Open row through QuickOpenPageAction.
        entry(.newPage, "New Page…", menu: .page, order: 0, shortcut: WorkspaceShortcut(.character("n"), [.command, .shift]),
              surfaces: [.menuBar], kind: .presentSheet, help: "Adds a page to the website."),
        entry(.copyHeaderFooter, "Copy Header/Footer to Pages…", menu: .page, group: 1, order: 0, kind: .presentSheet,
              help: "Copies this page's header and footer to other pages as independent copies.", keywords: ["header", "footer", "copy"]),
        entry(.editSiteChrome, "Edit Site Header & Footer", menu: .page, group: 1, order: 1, kind: .viewState,
              help: "Edits the shared site header and footer in place.", keywords: ["header", "footer", "site", "shared"]),
        chrome(.siteHeaderMake, "Make This the Site Header…", order: 0,
               help: "Shares this page's header with other pages.", footer: false),
        chrome(.siteHeaderUse, "Use Site Header", order: 1, help: "Shows the site header on this page.", footer: false),
        chrome(.siteHeaderDetach, "Detach Site Header", order: 2,
               help: "Gives this page its own independent copy of the site header.", footer: false),
        chrome(.siteHeaderNone, "No Header on This Page", order: 3, help: "Removes the header from this page.", footer: false),
        chrome(.siteHeaderDelete, "Delete Site Header…", order: 4, help: "Deletes the site header.", footer: false),
        chrome(.siteFooterMake, "Make This the Site Footer…", order: 0,
               help: "Shares this page's footer with other pages.", footer: true),
        chrome(.siteFooterUse, "Use Site Footer", order: 1, help: "Shows the site footer on this page.", footer: true),
        chrome(.siteFooterDetach, "Detach Site Footer", order: 2,
               help: "Gives this page its own independent copy of the site footer.", footer: true),
        chrome(.siteFooterNone, "No Footer on This Page", order: 3, help: "Removes the footer from this page.", footer: true),
        chrome(.siteFooterDelete, "Delete Site Footer…", order: 4, help: "Deletes the site footer.", footer: true),
        // Selection (C4). No menu-bar shortcut (D-REG-b A).
        entry(.renameLayer, "Rename Layer…", menu: .selection, group: 3, order: 0,
              surfaces: [.menuBar, .quickOpen, .canvasContext, .layerContext, .inspector], kind: .documentEdit,
              help: "Renames the selected object.", keywords: ["name", "layer"], requiresNoTextFocus: true),
        entry(.toggleLayerLock, "Lock", menu: .selection, group: 3, order: 1,
              surfaces: [.menuBar, .quickOpen, .canvasContext, .layerContext], kind: .documentEdit,
              help: "Locks or unlocks the selected objects.", keywords: ["lock", "unlock", "layer"], requiresNoTextFocus: true),
        entry(.selectParent, "Select Parent", menu: .selection, group: 3, order: 2,
              surfaces: [.menuBar, .quickOpen, .layerContext], kind: .selection,
              help: "Selects the object that contains the selection.", keywords: ["parent", "container"], requiresNoTextFocus: true),
        // View (positions as today; nudges after Move Selection Right 1 px).
        entry(.quickOpen, "Quick Open…", menu: .view, order: 0, shortcut: WorkspaceShortcut(.character("o"), [.command, .shift]),
              surfaces: [.menuBar, .toolbar], kind: .presentSheet, help: "Finds a page, layer, asset or command."),
        entry(.compareBreakpoints, "Compare Breakpoints…", menu: .view, order: 1,
              shortcut: WorkspaceShortcut(.character("r"), [.command, .option]), kind: .presentSheet,
              help: "Compares the page at every screen size.", keywords: ["responsive", "breakpoints"]),
        entry(.zoomIn, "Zoom In", menu: .view, group: 1, order: 0, shortcut: WorkspaceShortcut(.character("+"), [.command]),
              kind: .viewState, help: "Zooms in on the canvas.", keywords: ["zoom"]),
        entry(.zoomOut, "Zoom Out", menu: .view, group: 1, order: 1, shortcut: WorkspaceShortcut(.character("-"), [.command]),
              kind: .viewState, help: "Zooms out on the canvas.", keywords: ["zoom"]),
        // Fit Document / Actual Size / Toggle Grid keep their Quick Open rows through QuickOpenViewAction.
        entry(.actualSize, "Actual Size", menu: .view, group: 1, order: 2, shortcut: WorkspaceShortcut(.character("0"), [.command]),
              surfaces: [.menuBar], kind: .viewState, help: "Shows the canvas at 100%."),
        entry(.fitDocument, "Fit Document", menu: .view, group: 1, order: 3, shortcut: WorkspaceShortcut(.character("1"), [.command]),
              surfaces: [.menuBar], kind: .viewState, help: "Fits the whole page in the window."),
        entry(.toggleGrid, "Grid", menu: .view, group: 1, order: 4, surfaces: [.menuBar], kind: .viewState,
              help: "Shows or hides the canvas grid."),
        nudge(.nudgeLeft1, "Left", .leftArrow, step: 1, order: 0),
        nudge(.nudgeRight1, "Right", .rightArrow, step: 1, order: 1),
        nudge(.nudgeUp1, "Up", .upArrow, step: 1, order: 2),
        nudge(.nudgeDown1, "Down", .downArrow, step: 1, order: 3),
        nudge(.nudgeLeft10, "Left", .leftArrow, step: 10, order: 4),
        nudge(.nudgeRight10, "Right", .rightArrow, step: 10, order: 5),
        nudge(.nudgeUp10, "Up", .upArrow, step: 10, order: 6),
        nudge(.nudgeDown10, "Down", .downArrow, step: 10, order: 7),
        entry(.increaseWidth1, "Increase Selection Width 1 px", menu: .view, group: 3, order: 8,
              surfaces: [.menuBar, .quickOpen, .canvasContext], kind: .transform,
              help: "Makes the selection 1 px wider.", keywords: ["resize", "width"], requiresNoTextFocus: true),
        entry(.mirrorRightToLeft, "Mirror Right-to-Left Layout", menu: .view, group: 4, order: 0, kind: .viewState,
              help: "Shows the default language's right-to-left layout the way exported pages do. Turn off to see the authored left-to-right layout.",
              keywords: ["rtl", "right to left", "arabic", "hebrew", "mirror"]),
        // Preview
        entry(.previewInSafari, "Preview Website in Safari", menu: .preview, order: 0,
              shortcut: WorkspaceShortcut(.character("p"), [.command, .shift]), kind: .presentSheet,
              help: "Opens the website in Safari.", keywords: ["browser", "preview"]),
        entry(.canvasDevicePreview, "Canvas Device Preview", menu: .preview, order: 1,
              shortcut: WorkspaceShortcut(.character("p"), [.command, .option]), kind: .presentSheet,
              help: "Previews the page on a device frame.", keywords: ["preview", "device"]),
        // Build
        entry(.buildDiagnostics, "Build Diagnostics…", menu: .build, order: 0,
              shortcut: WorkspaceShortcut(.character("b"), [.command, .option]), kind: .presentSheet,
              help: "Shows the last build's diagnostics.", keywords: ["build", "errors"]),
        entry(.checkWebsite, "Check Website", menu: .build, order: 1, kind: .presentSheet,
              help: "Checks the website for problems before export.", keywords: ["validate", "preflight", "build"]),
    ]

    private static let byID: [WorkspaceCommandID: WorkspaceCommandDescriptor] =
        Dictionary(descriptors.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })

    static func descriptor(_ id: WorkspaceCommandID) -> WorkspaceCommandDescriptor {
        byID[id] ?? entry(id, id.rawValue, menu: nil, order: 0, surfaces: [], kind: .viewState, help: "")
    }

    /// The commands of one menu group in menu order.
    static func menuItems(_ menu: WorkspaceCommandMenu, group: Int) -> [WorkspaceCommandDescriptor] {
        descriptors.filter { $0.menu == menu && $0.group == group }.sorted { $0.order < $1.order }
    }

    /// Quick Open rows for a query: title, keywords and the raw identifier
    /// (folded like every other Quick Open search). Flag filtering is the caller's.
    static func quickOpenMatches(_ query: String) -> [WorkspaceCommandDescriptor] {
        let source = String(query.trimmingCharacters(in: .whitespacesAndNewlines).prefix(256))
        let candidates = descriptors.filter { $0.surfaces.contains(.quickOpen) }
        guard !source.isEmpty else { return candidates }
        let locale = Locale(identifier: "en_US_POSIX")
        let needle = source.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale)
        func folds(_ text: String) -> Bool {
            text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: locale).contains(needle)
        }
        return candidates.filter { descriptor in
            folds(descriptor.title) || descriptor.keywords.contains(where: folds) || folds(descriptor.id.rawValue)
        }
    }

    /// The transform a nudge or width command performs (spatial on the screen).
    static func transformOperation(_ id: WorkspaceCommandID) -> TransformOperation? {
        func move(_ dx: Double, _ dy: Double) -> TransformOperation {
            .move(delta: WorldVector(dx: dx, dy: dy), constraint: dx == 0 ? .vertical : .horizontal)
        }
        switch id {
        case .nudgeLeft1: return move(-1, 0)
        case .nudgeRight1: return move(1, 0)
        case .nudgeUp1: return move(0, -1)
        case .nudgeDown1: return move(0, 1)
        case .nudgeLeft10: return move(-10, 0)
        case .nudgeRight10: return move(10, 0)
        case .nudgeUp10: return move(0, -10)
        case .nudgeDown10: return move(0, 10)
        case .increaseWidth1: return .resize(handle: .right, delta: WorldVector(dx: 1, dy: 0), constraint: .horizontal)
        default: return nil
        }
    }

    /// The role and choice of a Page › Header/Footer command.
    static func siteChromeAction(_ id: WorkspaceCommandID) -> (role: PageFlowRole, action: WorkspaceSiteChromeAction)? {
        let role: PageFlowRole
        let action: WorkspaceSiteChromeAction
        switch id {
        case .siteHeaderMake: role = .header; action = .make
        case .siteHeaderUse: role = .header; action = .use
        case .siteHeaderDetach: role = .header; action = .detach
        case .siteHeaderNone: role = .header; action = .removeFromPage
        case .siteHeaderDelete: role = .header; action = .delete
        case .siteFooterMake: role = .footer; action = .make
        case .siteFooterUse: role = .footer; action = .use
        case .siteFooterDetach: role = .footer; action = .detach
        case .siteFooterNone: role = .footer; action = .removeFromPage
        case .siteFooterDelete: role = .footer; action = .delete
        default: return nil
        }
        return (role: role, action: action)
    }
}

/// Page › Header/Footer: Make This the Site Header…, Use Site Header, Detach
/// Site Header, No Header on This Page, Delete Site Header…
enum WorkspaceSiteChromeAction: String, CaseIterable, Sendable {
    case make, use, detach, removeFromPage, delete
}

// MARK: - Availability and perform

@MainActor
enum WorkspaceCommandRegistry {
    static let noWindowReason = "Open a website window first."
    static let textFocusReason = "Finish editing the text first. This command works on the canvas selection."
    static let lifecycleReason = "Wait until the project has finished opening or saving, then try again."

    static var descriptors: [WorkspaceCommandDescriptor] { WorkspaceCommandTable.descriptors }

    /// Whether the command is offered at all (feature flags, as today's menu items).
    static func isListed(_ id: WorkspaceCommandID, features: FeatureFlagStore = .shared) -> Bool {
        guard let flag = WorkspaceCommandTable.descriptor(id).featureFlag else { return true }
        return features.isEnabled(flag)
    }

    /// Quick Open rows (D-REG-c A: unavailable commands are listed with their reason).
    static func quickOpenCommands(_ query: String, features: FeatureFlagStore = .shared) -> [WorkspaceCommandDescriptor] {
        WorkspaceCommandTable.quickOpenMatches(query).filter { isListed($0.id, features: features) }
    }

    /// A toggle's current title (Lock/Unlock); otherwise the table title.
    static func title(_ id: WorkspaceCommandID, in state: WorkspaceShellState?) -> String {
        switch id {
        case .toggleLayerLock: return state?.selectionIsLocked == true ? "Unlock" : "Lock"
        case .automaticSnapshots:
            return state?.automaticSnapshotsEnabled == true ? "Turn Off Automatic Snapshots" : "Turn On Automatic Snapshots"
        default: return WorkspaceCommandTable.descriptor(id).title
        }
    }

    /// The same availability for the menu, the context menus, the Inspector and Quick Open.
    static func availability(_ id: WorkspaceCommandID, in state: WorkspaceShellState?,
                             textFocusIsActive: Bool = false) -> CommandAvailability {
        guard let state else { return .disabled(reason: noWindowReason) }
        let descriptor = WorkspaceCommandTable.descriptor(id)
        if descriptor.requiresNoTextFocus, textFocusIsActive || state.textEditingSession.isActive {
            return .disabled(reason: textFocusReason)
        }
        func gate(_ condition: Bool, _ reason: String) -> CommandAvailability {
            condition ? .enabled : .disabled(reason: reason)
        }
        if let operation = WorkspaceCommandTable.transformOperation(id) {
            let result = state.transformAvailability(operation)
            return gate(result.isEnabled, result.disabledReason ?? "Select an object that can move.")
        }
        if let chrome = WorkspaceCommandTable.siteChromeAction(id) {
            return state.siteChromeCommandAvailability(chrome.action, role: chrome.role)
        }
        switch id {
        case .websiteSettings:
            return gate(state.websiteSettingsIdentity != nil, lifecycleReason)
        case .collections:
            return gate(state.canEditCollections, lifecycleReason)
        case .projectFonts:
            return gate(state.canManageProjectFonts, "Wait until the fonts have finished importing, then try again.")
        case .projectMedia:
            return gate(state.canManageProjectMedia, lifecycleReason)
        case .importAssets:
            return gate(state.canImportAssets, lifecycleReason)
        case .automaticSnapshots:
            return gate(state.canManageSnapshots, lifecycleReason)
        case .compareVersionsVisually:
            return gate(FeatureFlagStore.shared.isEnabled(.versionComparison), "Compare Versions is turned off in this build.")
        case .recolorSVG:
            return gate(state.canRecolorSVG(), "Select an SVG image to recolor it.")
        case .languages:
            return gate(state.canEditLanguages, "Finish editing the variant or wait for the project, then try again.")
        case .projectUpgradeDetails:
            return gate(state.lifecycle.migrationReport != nil, "This project was not upgraded when it opened.")
        case .snapshots:
            return gate(state.canManageSnapshots, lifecycleReason)
        case .compareVersions, .componentLibraries, .showHistory, .quickOpen, .compareBreakpoints,
             .actualSize, .fitDocument, .toggleGrid, .previewInSafari, .canvasDevicePreview,
             .buildDiagnostics, .checkWebsite:
            return .enabled
        case .zoomIn:
            return gate(state.zoomPercent != CanvasZoom.maximum.percent, "The canvas is at its largest zoom.")
        case .zoomOut:
            return gate(state.zoomPercent != CanvasZoom.minimum.percent, "The canvas is at its smallest zoom.")
        case .newPage:
            return gate(state.pageEditingIsAvailable, "Finish editing the component, then try again.")
        case .copyHeaderFooter:
            // R7-F3: the same rule presentPageChromeCopy() guards on (and the Page menu item's reason).
            return gate(state.canCopyPageChrome, "Add a Header or Footer to this normal website page and wait for the current canvas.")
        case .editSiteChrome:
            if state.editingSiteChrome { return .disabled(reason: "The site header and footer are already open for editing.") }
            return gate(state.siteChromeGraphID != nil && state.editingComponentID == nil,
                        "This website has no site header or footer yet. Use Make This the Site Header… first.")
        case .renameLayer:
            return state.layerRenameAvailability()
        case .toggleLayerLock:
            return state.layerLockAvailability()
        case .selectParent:
            return state.selectParentAvailability()
        case .mirrorRightToLeft:
            if !state.canvasDefaultReadsRightToLeft {
                return .disabled(reason: "Mirror Layout is available while the default language reads right to left.")
            }
            return gate(state.canvasShownLocaleID == nil, "Show the default language to mirror its layout.")
        case .nudgeLeft1, .nudgeRight1, .nudgeUp1, .nudgeDown1, .nudgeLeft10, .nudgeRight10, .nudgeUp10, .nudgeDown10,
             .increaseWidth1, .siteHeaderMake, .siteHeaderUse, .siteHeaderDetach, .siteHeaderNone, .siteHeaderDelete,
             .siteFooterMake, .siteFooterUse, .siteFooterDetach, .siteFooterNone, .siteFooterDelete:
            return .enabled // handled above
        }
    }

    /// Runs the command through the existing state method. Returns false (and
    /// changes nothing) when the command is unavailable.
    @discardableResult
    static func perform(_ id: WorkspaceCommandID, in state: WorkspaceShellState?, textFocusIsActive: Bool = false) -> Bool {
        guard let state, isListed(id), availability(id, in: state, textFocusIsActive: textFocusIsActive).isEnabled else {
            return false
        }
        if let operation = WorkspaceCommandTable.transformOperation(id) {
            // Nudges are spatial and coalesce held-key repeats into one undo
            // step (`keyboard-move`, SF-0306-002); the width command is semantic.
            let isNudge = WorkspaceCommandID.nudgeCommands.contains(id)
            state.performTransform(operation, provenance: isNudge ? .keyboard : .menu)
            return true
        }
        if let chrome = WorkspaceCommandTable.siteChromeAction(id) {
            return state.performSiteChromeCommand(chrome.action, role: chrome.role)
        }
        switch id {
        case .websiteSettings: state.presentWebsiteSettings()
        case .collections: state.presentCollectionsEditor()
        case .projectFonts: state.presentProjectFonts()
        case .projectMedia: state.presentProjectMedia()
        case .importAssets: state.presentAssetImport()
        case .automaticSnapshots: return state.toggleAutomaticSnapshots()
        case .compareVersionsVisually: state.presentProjectComparison(visual: true)
        case .recolorSVG: state.presentSVGRecolor()
        case .languages: state.presentLanguagesEditor()
        case .projectUpgradeDetails: state.lifecycle.isMigrationDetailsPresented = true
        case .snapshots: state.presentSnapshots()
        case .compareVersions: state.presentProjectComparison()
        case .componentLibraries: state.presentComponentLibraries()
        case .showHistory: state.presentHistoryList()
        case .newPage: state.presentPageEditor(.create)
        case .copyHeaderFooter: state.presentPageChromeCopy()
        case .editSiteChrome: return state.editSiteChrome()
        case .renameLayer: return state.requestLayerRename()
        case .toggleLayerLock: return state.toggleSelectionLock()
        case .selectParent: return state.selectParentOfSelection()
        case .quickOpen: state.isQuickOpenPresented = true
        case .compareBreakpoints: state.showResponsiveComparison()
        case .zoomIn: state.performViewportCommand(CanvasViewportCommand(.zoomIn))
        case .zoomOut: state.performViewportCommand(CanvasViewportCommand(.zoomOut))
        case .actualSize: state.performViewportCommand(CanvasViewportCommand(.actualSize))
        case .fitDocument: state.performViewportCommand(CanvasViewportCommand(.fitDocument))
        case .toggleGrid: state.isWorldGridVisible.toggle()
        case .mirrorRightToLeft: return state.setDefaultLanguageMirroring(!state.canvasMirrorsDefaultLanguage)
        case .previewInSafari: state.openBrowserPreview()
        case .canvasDevicePreview: state.openPreview()
        case .buildDiagnostics: state.openBuildDiagnostics()
        case .checkWebsite: state.runStaticBuildPreflight()
        case .nudgeLeft1, .nudgeRight1, .nudgeUp1, .nudgeDown1, .nudgeLeft10, .nudgeRight10, .nudgeUp10, .nudgeDown10,
             .increaseWidth1, .siteHeaderMake, .siteHeaderUse, .siteHeaderDetach, .siteHeaderNone, .siteHeaderDelete,
             .siteFooterMake, .siteFooterUse, .siteFooterDetach, .siteFooterNone, .siteFooterDelete:
            return false // handled above
        }
        return true
    }
}

// MARK: - Layer rename (C4 `renameNode`, deferred from LANE-PD-C3b)

/// A Rename… request from the Layers/Pages rows, the canvas, the Selection
/// menu or Quick Open. Editor state only; the commit is one `renameNode`.
struct LayerRenameRequest: Identifiable, Equatable {
    let id = UUID()
    let nodeID: NodeID
    let pageID: PageID
    let currentName: String
}

/// Hosts the Rename Layer sheet on an always-present zero-size view, so the
/// root modifier chain is unchanged (same pattern as SiteChromeCanvasBars).
struct LayerRenameSheetHost: View {
    @ObservedObject var state: WorkspaceShellState

    var body: some View {
        Color.clear
            .frame(width: 0, height: 0)
            .accessibilityHidden(true)
            .sheet(item: $state.layerRenameRequest) { request in
                LayerRenameSheet(state: state, request: request)
            }
    }
}

struct LayerRenameSheet: View {
    @ObservedObject var state: WorkspaceShellState
    let request: LayerRenameRequest
    @Environment(\.dismiss) private var dismiss
    @State private var draft: String
    /// R7-F10: Return can reach both `onSubmit` and the default button; one commit only.
    @State private var isCommitted = false

    init(state: WorkspaceShellState, request: LayerRenameRequest) {
        self.state = state
        self.request = request
        _draft = State(initialValue: request.currentName)
    }

    private var trimmed: String { draft.trimmingCharacters(in: .whitespacesAndNewlines) }

    private func commit() {
        guard !isCommitted, !trimmed.isEmpty else { return }
        guard trimmed != request.currentName else { isCommitted = true; dismiss(); return }
        if state.commitLayerEdit(.rename(request.nodeID, name: trimmed), pageID: request.pageID) {
            isCommitted = true
            dismiss()
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: SiteForgeVisualSystem.standardSpacing) {
            Text("Rename Layer").font(.title2.weight(.semibold))
            TextField("Name", text: $draft)
                .textFieldStyle(.roundedBorder)
                .focusedValue(\.siteforgeNativeTextEditor, true)
                .onSubmit(commit)
                .accessibilityIdentifier("layer.rename.field")
            if !state.lastLayerEditAnnouncement.isEmpty {
                Text(state.lastLayerEditAnnouncement)
                    .font(.caption).foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("layer.rename.status")
            }
            HStack {
                Spacer()
                Button("Cancel") { dismiss() }
                    .keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("layer.rename.cancel")
                Button("Rename", action: commit)
                    .keyboardShortcut(.defaultAction)
                    .disabled(trimmed.isEmpty)
                    .accessibilityIdentifier("layer.rename.confirm")
            }
        }
        .padding(SiteForgeVisualSystem.settingsFormPadding)
        .frame(minWidth: 360)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("layer.rename.sheet")
    }
}

// MARK: - View builders (menus, context menus, Quick Open)

/// One registry command as a menu or context-menu button: title, shortcut,
/// disabled state and help all come from the table.
///
/// R7-F1 / R9-F4 (lane F2): the window state is OBSERVED (through
/// `ObservedRegistryMenuButton`), so enablement, Lock/Unlock and other titles
/// follow the window instead of keeping the first evaluation. Call sites keep
/// passing an optional state; titles, shortcuts and identifiers are unchanged.
struct RegistryMenuButton: View {
    let id: WorkspaceCommandID
    let state: WorkspaceShellState?
    var textFocusIsActive = false
    /// Extra window gate kept from today's menu items (workspace visible).
    var isWindowReady = true
    /// Context menus show no key equivalent.
    var showsShortcut = true

    var body: some View {
        if let state {
            ObservedRegistryMenuButton(id: id, state: state, lifecycle: state.lifecycle,
                                       textFocusIsActive: textFocusIsActive, isWindowReady: isWindowReady,
                                       showsShortcut: showsShortcut)
        } else {
            Self.button(id: id, state: nil, textFocusIsActive: textFocusIsActive, isWindowReady: isWindowReady,
                        showsShortcut: showsShortcut)
        }
    }

    /// The button itself: title, shortcut, disabled state and help from the table.
    @MainActor @ViewBuilder
    static func button(id: WorkspaceCommandID, state: WorkspaceShellState?, textFocusIsActive: Bool,
                       isWindowReady: Bool, showsShortcut: Bool) -> some View {
        let descriptor = WorkspaceCommandTable.descriptor(id)
        let availability = WorkspaceCommandRegistry.availability(id, in: state, textFocusIsActive: textFocusIsActive)
        let button = Button(WorkspaceCommandRegistry.title(id, in: state)) {
            _ = WorkspaceCommandRegistry.perform(id, in: state, textFocusIsActive: textFocusIsActive)
        }
        .disabled(!isWindowReady || !availability.isEnabled)
        .help(availability.disabledReason ?? descriptor.help)
        if showsShortcut, let shortcut = descriptor.shortcut, shortcut.scope == .menuBar {
            button.keyboardShortcut(shortcut.keyEquivalent, modifiers: shortcut.eventModifiers)
        } else {
            button
        }
    }
}

/// Re-evaluates when the window state or its lifecycle publishes a change
/// (selection, lock state, page, project setting), unlike a plain `let`.
private struct ObservedRegistryMenuButton: View {
    let id: WorkspaceCommandID
    @ObservedObject var state: WorkspaceShellState
    @ObservedObject var lifecycle: DocumentLifecycleController
    let textFocusIsActive: Bool
    let isWindowReady: Bool
    let showsShortcut: Bool

    var body: some View {
        RegistryMenuButton.button(id: id, state: state, textFocusIsActive: textFocusIsActive,
                                  isWindowReady: isWindowReady, showsShortcut: showsShortcut)
    }
}

/// View › Move Selection … (V20 nudge family, ADR-0014 amendment).
struct WorkspaceNudgeMenuItems: View {
    let state: WorkspaceShellState?
    var textFocusIsActive = false

    var body: some View {
        ForEach(WorkspaceCommandID.nudgeCommands, id: \.self) { id in
            RegistryMenuButton(id: id, state: state, textFocusIsActive: textFocusIsActive)
        }
    }
}

/// File › site-wide sheets from the table, with today's feature flags.
struct WorkspaceFileMenuItems: View {
    let state: WorkspaceShellState?
    @ObservedObject var features: FeatureFlagStore
    let group: Int
    var isWindowReady = true

    var body: some View {
        ForEach(WorkspaceCommandTable.menuItems(.file, group: group)) { descriptor in
            if WorkspaceCommandRegistry.isListed(descriptor.id, features: features) {
                RegistryMenuButton(id: descriptor.id, state: state, isWindowReady: isWindowReady)
            }
        }
    }
}

/// View › Mirror Right-to-Left Layout (OD-090 part 1b): the canvas bar's
/// Mirror Layout checkbox as a menu toggle. No shortcut.
struct WorkspaceMirrorLayoutToggle: View {
    let state: WorkspaceShellState?

    var body: some View {
        // R7-F1 / R9-F4: observe the window so the checkmark and enablement follow it.
        if let state {
            ObservedMirrorLayoutToggle(state: state)
        } else {
            Self.toggle(state: nil)
        }
    }

    @MainActor @ViewBuilder
    static func toggle(state: WorkspaceShellState?) -> some View {
        let descriptor = WorkspaceCommandTable.descriptor(.mirrorRightToLeft)
        let availability = WorkspaceCommandRegistry.availability(.mirrorRightToLeft, in: state)
        Toggle(descriptor.title, isOn: Binding(
            get: { state?.canvasMirrorsDefaultLanguage ?? false },
            set: { isOn in _ = state?.setDefaultLanguageMirroring(isOn) }
        ))
        .disabled(!availability.isEnabled)
        .help(availability.disabledReason ?? descriptor.help)
        .accessibilityIdentifier("menu.view.mirrorRightToLeft")
    }
}

private struct ObservedMirrorLayoutToggle: View {
    @ObservedObject var state: WorkspaceShellState

    var body: some View {
        WorkspaceMirrorLayoutToggle.toggle(state: state)
    }
}

/// Selection › Rename Layer… / Lock / Select Parent.
struct WorkspaceLayerMenuItems: View {
    let state: WorkspaceShellState?
    var textFocusIsActive = false

    var body: some View {
        ForEach(WorkspaceCommandTable.menuItems(.selection, group: 3)) { descriptor in
            RegistryMenuButton(id: descriptor.id, state: state, textFocusIsActive: textFocusIsActive)
        }
    }
}

/// Page › Header / Footer submenus (ADR-0165 edits through the registry).
struct WorkspaceSiteChromeMenus: View {
    let state: WorkspaceShellState?

    var body: some View {
        Menu("Header") {
            ForEach(WorkspaceCommandID.siteHeaderCommands, id: \.self) { id in
                RegistryMenuButton(id: id, state: state)
            }
        }
        Menu("Footer") {
            ForEach(WorkspaceCommandID.siteFooterCommands, id: \.self) { id in
                RegistryMenuButton(id: id, state: state)
            }
        }
        RegistryMenuButton(id: .editSiteChrome, state: state)
        // R7-F3: Copy Header/Footer to Pages… stays the Page menu's PageActionButtons
        // item (`page.chrome.copy.menu`); listing it here too showed it twice. Its
        // registry row remains for Quick Open.
    }
}

/// Quick Open › Commands. Unavailable commands stay listed, dimmed, with the
/// reason, and do not perform (D-REG-c A). A chosen command runs after the
/// Quick Open sheet closes (`queueQuickOpenCommand`), so a command that opens
/// another sheet presents it cleanly.
struct QuickOpenRegistryCommandRows: View {
    @ObservedObject var state: WorkspaceShellState
    let commands: [WorkspaceCommandDescriptor]
    let onChoose: () -> Void

    var body: some View {
        if !commands.isEmpty {
            Text("Commands").font(.caption.weight(.semibold)).foregroundStyle(.secondary)
            ForEach(commands) { descriptor in
                QuickOpenRegistryCommandRow(state: state, descriptor: descriptor, onChoose: onChoose)
            }
        }
    }
}

private struct QuickOpenRegistryCommandRow: View {
    @ObservedObject var state: WorkspaceShellState
    let descriptor: WorkspaceCommandDescriptor
    let onChoose: () -> Void

    var body: some View {
        let availability = WorkspaceCommandRegistry.availability(descriptor.id, in: state)
        Button {
            guard state.queueQuickOpenCommand(descriptor.id) else { return }
            onChoose()
        } label: {
            HStack {
                Text(WorkspaceCommandRegistry.title(descriptor.id, in: state))
                Spacer()
                if let reason = availability.disabledReason {
                    Text(reason).lineLimit(1).foregroundStyle(.secondary)
                }
                if let shortcut = descriptor.shortcut {
                    Text(shortcut.displayText).foregroundStyle(.secondary)
                }
            }
        }
        .disabled(!availability.isEnabled)
        .help(availability.disabledReason ?? descriptor.help)
        .accessibilityIdentifier("quickOpen.command.\(descriptor.id.rawValue)")
        .accessibilityHint(availability.disabledReason ?? descriptor.help)
    }
}
