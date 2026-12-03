@preconcurrency import AppKit
import SwiftUI

enum WorkspaceChromeRegion: String, CaseIterable, Sendable {
    case titlebar
    case navigator
    case inspector
    case viewportControls
    case statusBar
    case recoveryBar
    case launchCard
}

enum WorkspaceChromePresentation: String, Equatable, Sendable {
    case translucent
    case opaque
}

enum WorkspaceNativeMaterial: String, Equatable, Sendable {
    case titlebar
    case sidebar
    case header
    case status
    case emphasized
    case launch
}

enum WorkspaceMaterialBlending: String, Equatable, Sendable {
    case behindWindow
    case withinWindow
}

enum WorkspaceAppearanceMode: String, CaseIterable, Sendable {
    case light
    case dark
}

enum WorkspaceContrastMode: String, CaseIterable, Sendable {
    case standard
    case increased
}

enum WorkspaceWindowActivity: String, CaseIterable, Sendable {
    case active
    case inactive
}

/// Shared editor presentation tokens distilled from the approved SiteForge
/// direction. They describe native semantic roles rather than a fixed mockup,
/// so light/dark appearance, increased contrast, and larger text continue to
/// be owned by AppKit and SwiftUI.
enum SiteForgeVisualSystem {
    // One 8-point-derived rhythm. Half/quarter steps exist only for compact
    // native chrome; feature views should consume these semantic roles.
    static let gridUnit: CGFloat = 8
    static let hairlineSpacing: CGFloat = 2
    static let tabStripInset: CGFloat = 6
    static let microSpacing: CGFloat = 4
    static let compactSpacing: CGFloat = 6
    static let controlInset: CGFloat = 8
    static let standardSpacing: CGFloat = 12
    static let sectionSpacing: CGFloat = 18
    static let panePadding: CGFloat = 12
    static let cardPadding: CGFloat = 18
    static let controlCornerRadius: CGFloat = 7
    static let cardCornerRadius: CGFloat = 14
    static let launchCardCornerRadius: CGFloat = 20
    static let rowCornerRadius: CGFloat = 6
    static let fieldCornerRadius: CGFloat = 7
    static let settingsSidebarWidth: CGFloat = 201
    static let settingsContentMaxWidth: CGFloat = 570
    static let launchOuterPadding: CGFloat = 40
    static let launchInnerPadding: CGFloat = 32
    static let launchSectionSpacing: CGFloat = 24
    static let toolbarGroupSpacing: CGFloat = 16
    static let settingsFormPadding: CGFloat = 24
    static let rowInset: CGFloat = 8
    static let inspectorBottomClearance: CGFloat = 80
    static let thumbnailSize: CGFloat = 48
    static let statusBarHeight: CGFloat = 30
    static let launchShadowRadius: CGFloat = 24
    static let launchShadowOffset: CGFloat = 8
    static let testingStartLabelWidth: CGFloat = 142
    static let compactControlHeight: CGFloat = 28
    static let tabStripHeight: CGFloat = 41
    static let tabLabelSize: CGFloat = 10.5
    static let tabLabelInset: CGFloat = 3.5
    static let toolRailWidth: CGFloat = 48
    static let sidePaneIdealWidth: CGFloat = 288
    static let navigatorIdealWidth: CGFloat = 276
    static let inspectorIdealWidth: CGFloat = 304
    static let settingsSidebarRowHeight: CGFloat = 36
    static let settingsIdealWidth: CGFloat = 860
    static let settingsIdealHeight: CGFloat = 470
    static let settingsHorizontalInset: CGFloat = 38
    // Owner-approved macOS system grays, November 21. Native semantic roles
    // resolve with appearance/accessibility; authored page colors remain data.
    static let launchSurfaceNSColor = NSColor.windowBackgroundColor
    static let chromeSurfaceNSColor = NSColor.windowBackgroundColor
    static let elevatedSurfaceNSColor = NSColor(name: "SiteForgeOpaqueElevatedSurface") { appearance in
        var resolved = NSColor.windowBackgroundColor
        appearance.performAsCurrentDrawingAppearance {
            resolved = NSColor.underPageBackgroundColor.usingColorSpace(.deviceRGB)?
                .withAlphaComponent(1) ?? NSColor.windowBackgroundColor
        }
        return resolved
    }
    static let chromeSelectionNSColor = NSColor(name: "SiteForgeChromeSelection") { appearance in
        let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return dark ? NSColor.controlAccentColor.withAlphaComponent(0.20)
            : NSColor.controlAccentColor.withAlphaComponent(0.10)
    }

    /// The pasteboard is editor chrome; the authored website paper below is
    /// independent of the application appearance.
    static let canvasPasteboardNSColor = NSColor.underPageBackgroundColor
    static let artboardSurfaceNSColor = NSColor(
        name: NSColor.Name("SiteForgeArtboardSurface")
    ) { appearance in
        // The editor page surface is neutral paper in either chrome appearance;
        // authored page backgrounds remain the canonical renderer's responsibility.
        return NSColor(calibratedWhite: 0.995, alpha: 1)
    }
    static let artboardBoundaryNSColor = NSColor(
        name: NSColor.Name("SiteForgeArtboardBoundary")
    ) { appearance in
        let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        let increased = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        return dark ? NSColor(calibratedWhite: 0.12, alpha: increased ? 1 : 0.75)
            : NSColor(calibratedWhite: 0.45, alpha: increased ? 1 : 0.45)
    }
    /// Editor-only boundary for unselected authored objects (U5). Drawn in the
    /// canvas outline container, never in authored tiles, Preview or export.
    /// The website paper is light in either chrome appearance, so this is a
    /// paper-relative neutral, not the (translucent white in Dark) separator.
    static let canvasObjectOutlineNSColor = NSColor(
        name: NSColor.Name("SiteForgeCanvasObjectOutline")
    ) { _ in
        let increased = NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast
        return NSColor(srgbRed: 0.33, green: 0.38, blue: 0.47, alpha: increased ? 0.9 : 0.5)
    }
    static let gridMinorNSColor = NSColor(
        name: NSColor.Name("SiteForgeGridMinor")
    ) { appearance in
        let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return dark ? NSColor(calibratedWhite: 0.75, alpha: 0.10) : NSColor(calibratedWhite: 0.16, alpha: 0.11)
    }
    static let gridMajorNSColor = NSColor(
        name: NSColor.Name("SiteForgeGridMajor")
    ) { appearance in
        let dark = appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        return dark ? NSColor(calibratedWhite: 0.88, alpha: 0.22) : NSColor(calibratedWhite: 0.10, alpha: 0.24)
    }
    /// Editor decorations painted on the always-light artboard paper (canvas
    /// tiles and Preview) resolve against that paper, never the chrome
    /// appearance: Dark separator/control/label roles are translucent white or
    /// near-black and vanish on, or blot out, the paper. Values equal the Light
    /// roles they replace; Increase Contrast strengthens outline and ink.
    static let paperOutlineNSColor = NSColor(name: NSColor.Name("SiteForgePaperOutline")) { _ in
        NSColor(calibratedWhite: 0, alpha: NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast ? 0.45 : 0.10)
    }
    static let paperPlaceholderSurfaceNSColor = NSColor(name: NSColor.Name("SiteForgePaperPlaceholderSurface")) { _ in
        NSColor(calibratedWhite: 1, alpha: 1)
    }
    static let paperSecondaryInkNSColor = NSColor(name: NSColor.Name("SiteForgePaperSecondaryInk")) { _ in
        NSColor(calibratedWhite: 0, alpha: NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast ? 0.75 : 0.50)
    }

    static var canvasPasteboard: Color { Color(nsColor: canvasPasteboardNSColor) }
    static var chromeSurface: Color { Color(nsColor: chromeSurfaceNSColor) }
    static var elevatedSurface: Color { Color(nsColor: elevatedSurfaceNSColor) }
    static var subduedSurface: Color { elevatedSurface.opacity(0.78) }
    static var selectionTint: Color { Color(nsColor: chromeSelectionNSColor) }
    static var selectionBoundary: Color { Color.accentColor.opacity(0.62) }
    static var quietBoundary: Color { Color(nsColor: .separatorColor).opacity(0.34) }
    static var tabStripSurface: Color { elevatedSurface.opacity(0.68) }
    static var fieldSurface: Color { Color(nsColor: .controlBackgroundColor) }
    static var hoverSurface: Color { Color.primary.opacity(0.055) }
    static var inactiveSelectionTint: Color { Color.secondary.opacity(0.13) }
    static var success: Color { Color(nsColor: .systemGreen) }
    static var warning: Color { Color(nsColor: .systemOrange) }
    static var danger: Color { Color(nsColor: .systemRed) }
}

/// Colors shared by the approved editor, Start and settings surfaces.
struct SiteForgeChromePalette {
    let scheme: ColorScheme
    let contrast: ColorSchemeContrast

    init(scheme: ColorScheme, contrast: ColorSchemeContrast) {
        self.scheme = scheme
        switch WorkspaceMaterialOverrides.current().increasedContrast {
        case true?: self.contrast = .increased
        case false?: self.contrast = .standard
        case nil: self.contrast = contrast
        }
    }

    func shade(_ dark: UInt32, _ light: UInt32) -> Color {
        let hex = scheme == .dark ? dark : light
        return Color(red: Double((hex >> 16) & 255) / 255,
                     green: Double((hex >> 8) & 255) / 255,
                     blue: Double(hex & 255) / 255)
    }

    var base: Color { Color(nsColor: .windowBackgroundColor) }
    var panel: Color { Color(nsColor: .underPageBackgroundColor) }
    var bar: Color { Color(nsColor: .windowBackgroundColor) }
    var raised: Color { SiteForgeVisualSystem.elevatedSurface }
    var inset: Color { Color(nsColor: .controlBackgroundColor) }
    var line: Color {
        contrast == .increased ? Color(nsColor: .labelColor).opacity(0.6) : Color(nsColor: .separatorColor)
    }
    var text: Color { Color(nsColor: .labelColor) }
    var quiet: Color { Color(nsColor: .secondaryLabelColor) }
    var faint: Color { Color(nsColor: .secondaryLabelColor) }
    // Owner decision 2026-12-01 11:56 (U1): the editor and Start window follow
    // the Mac's system accent; the macOS accent is reserved for primary
    // actions, current selection and focus (VISUAL_CONTRACT). The former fixed
    // indigo/red hex disagreed with canvas selection, native default buttons
    // and Inspector validation, and ignored the user's accent and Increase Contrast.
    var accent: Color { Color.accentColor }
    var action: Color { Color.accentColor }
    var selected: Color { SiteForgeVisualSystem.selectionTint }
    var danger: Color { SiteForgeVisualSystem.danger }
}

struct SiteForgeChromeButtonStyle: ButtonStyle {
    let palette: SiteForgeChromePalette
    var primary = false
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(primary ? .white : palette.text)
            .padding(.horizontal, 12)
            .frame(minHeight: 32)
            .contentShape(RoundedRectangle(cornerRadius: 7))
            .background(primary ? palette.action : palette.raised, in: RoundedRectangle(cornerRadius: 7))
            .overlay {
                RoundedRectangle(cornerRadius: 7)
                    .strokeBorder(primary ? Color.clear : palette.line, lineWidth: 1)
                    .allowsHitTesting(false)
            }
            .opacity(enabled ? (configuration.isPressed ? 0.78 : 1) : 0.48)
    }
}

struct SiteForgeSettingsSidebarRow: View {
    let title: String
    let symbol: String
    let selected: Bool
    let action: () -> Void
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    var body: some View {
        let palette = SiteForgeChromePalette(scheme: scheme, contrast: contrast)
        Button(action: action) {
            HStack(spacing: 9) {
                Image(systemName: symbol)
                    .frame(width: 16)
                    .foregroundStyle(selected ? palette.accent : palette.quiet)
                    .accessibilityHidden(true)
                Text(title).fontWeight(selected ? .semibold : .medium)
                    .foregroundStyle(palette.text)
                    .lineLimit(2)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .frame(minHeight: SiteForgeVisualSystem.settingsSidebarRowHeight)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .background(selected ? palette.selected : .clear, in: RoundedRectangle(cornerRadius: 7))
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

struct SiteForgeSettingsHeader: View {
    let title: String
    let scope: String
    let detail: String
    @ScaledMetric(relativeTo: .largeTitle) private var titleSize: CGFloat = 29

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.system(size: titleSize, weight: .semibold))
            if !scope.isEmpty {
                Text(scope).font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if !detail.isEmpty {
                Text(detail).font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel([title, scope, detail].filter { !$0.isEmpty }.joined(separator: ". "))
    }
}

/// Width-only presentation policy. It neither observes nor owns document/draft
/// state, so pane dragging and status growth cannot reset editor identity.
enum InspectorControlLayoutPolicy {
    static func columnCount(width: CGFloat, minimum: CGFloat, count: Int, maximum: Int,
                            spacing: CGFloat) -> Int {
        guard width.isFinite, width > 0, minimum.isFinite, minimum > 0,
              spacing.isFinite, spacing >= 0, count > 0, maximum > 0 else { return 1 }
        let limit = min(count, maximum)
        return (1...limit).reversed().first { CGFloat($0) * minimum + CGFloat($0 - 1) * spacing <= width } ?? 1
    }

    static func actionFrames(sizes: [CGSize], width: CGFloat, spacing: CGFloat) -> [CGRect] {
        guard width.isFinite, width > 0, spacing.isFinite, spacing >= 0,
              sizes.allSatisfy({ $0.width.isFinite && $0.height.isFinite && $0.width >= 0 && $0.height >= 0 }) else { return [] }
        var x: CGFloat = 0, y: CGFloat = 0, rowHeight: CGFloat = 0
        return sizes.map { size in
            let itemWidth = min(width, size.width)
            if x > 0, x + itemWidth > width { x = 0; y += rowHeight + spacing; rowHeight = 0 }
            let rect = CGRect(x: x, y: y, width: itemWidth, height: size.height)
            x += itemWidth + spacing; rowHeight = max(rowHeight, size.height)
            return rect
        }
    }
}

struct InspectorActionLayout: Layout {
    var spacing: CGFloat = SiteForgeVisualSystem.compactSpacing
    private func frames(_ proposal: ProposedViewSize, _ subviews: Subviews) -> [CGRect] {
        let natural = subviews.map { $0.sizeThatFits(.unspecified) }
        let width = proposal.width.flatMap { $0.isFinite ? max(0, $0) : nil }
            ?? max(1, natural.reduce(0) { $0 + $1.width } + CGFloat(max(0, natural.count - 1)) * spacing)
        guard width > 0 else { return [] }
        let sizes = zip(subviews, natural).map { view, size in
            view.sizeThatFits(.init(width: min(width, size.width), height: nil))
        }
        return InspectorControlLayoutPolicy.actionFrames(sizes: sizes, width: width, spacing: spacing)
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rects = frames(proposal, subviews)
        return .init(width: proposal.width.flatMap { $0.isFinite ? max(0, $0) : nil }
            ?? rects.map(\.maxX).max() ?? 0, height: rects.map(\.maxY).max() ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, rect) in zip(subviews, frames(.init(width: bounds.width, height: nil), subviews)) {
            view.place(at: .init(x: bounds.minX + rect.minX, y: bounds.minY + rect.minY), anchor: .topLeading,
                proposal: .init(width: rect.width, height: rect.height))
        }
    }
}

struct InspectorColumnMinimumKey: LayoutValueKey {
    static let defaultValue: CGFloat = 96
}

struct InspectorColumnsLayout: Layout {
    var minimumColumnWidth: CGFloat = 96
    var maximumColumns = 3
    var spacing: CGFloat = SiteForgeVisualSystem.standardSpacing
    private func frames(_ proposal: ProposedViewSize, _ subviews: Subviews) -> [CGRect] {
        // Editor strings are not layout inputs. Measure label minima via the
        // field trait, so typing a long/invalid value cannot reshuffle columns.
        let measuredMinimum = subviews.map { $0[InspectorColumnMinimumKey.self] }.max() ?? minimumColumnWidth
        let width = proposal.width.flatMap { $0.isFinite ? max(0, $0) : nil } ?? max(minimumColumnWidth, measuredMinimum)
        guard width > 0 else { return [] }
        let columns = InspectorControlLayoutPolicy.columnCount(width: width,
            minimum: max(minimumColumnWidth, measuredMinimum), count: subviews.count, maximum: maximumColumns, spacing: spacing)
        let cellWidth = max(1, (width - CGFloat(columns - 1) * spacing) / CGFloat(columns))
        var result: [CGRect] = [], y: CGFloat = 0
        for offset in stride(from: 0, to: subviews.count, by: columns) {
            let end = min(offset + columns, subviews.count)
            let sizes = (offset..<end).map { subviews[$0].sizeThatFits(.init(width: cellWidth, height: nil)) }
            let height = sizes.map(\.height).max() ?? 0
            for index in sizes.indices {
                result.append(.init(x: CGFloat(index) * (cellWidth + spacing), y: y, width: cellWidth, height: sizes[index].height))
            }
            y += height + (end < subviews.count ? spacing : 0)
        }
        return result
    }
    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rects = frames(proposal, subviews)
        return .init(width: proposal.width.flatMap { $0.isFinite ? max(0, $0) : nil }
            ?? rects.map(\.maxX).max() ?? 0, height: rects.map(\.maxY).max() ?? 0)
    }
    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (view, rect) in zip(subviews, frames(.init(width: bounds.width, height: nil), subviews)) {
            view.place(at: .init(x: bounds.minX + rect.minX, y: bounds.minY + rect.minY), anchor: .topLeading,
                proposal: .init(width: rect.width, height: rect.height))
        }
    }
}

struct InspectorField<Content: View>: View {
    let title: String
    let content: Content
    @ScaledMetric(relativeTo: .caption) private var labelSize: CGFloat = 12
    init(_ title: String, @ViewBuilder content: () -> Content) {
        self.title = title; self.content = content()
    }
    var body: some View {
        let minimum = max(96, ceil((title as NSString).size(withAttributes: [
            .font: NSFont.systemFont(ofSize: labelSize),
        ]).width))
        VStack(alignment: .leading, spacing: SiteForgeVisualSystem.microSpacing) {
            Text(title).font(.system(size: labelSize)).foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            content.frame(maxWidth: .infinity, alignment: .leading)
        }.frame(maxWidth: .infinity, alignment: .leading)
            .layoutValue(key: InspectorColumnMinimumKey.self, value: minimum)
    }
}

struct InspectorActionLabel: View {
    let title: String
    var body: some View {
        Text(title).fixedSize(horizontal: false, vertical: true).multilineTextAlignment(.leading)
    }
}

/// Inspector cards share one compact framing; Settings keeps its separate form.
struct SiteForgeInspectorGroupStyle: GroupBoxStyle {
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: SiteForgeVisualSystem.standardSpacing) {
            configuration.label
                .font(.system(size: 13, weight: .semibold))
                .fixedSize(horizontal: false, vertical: true)
            Divider().accessibilityHidden(true)
            configuration.content
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SiteForgeInspectorSectionSurface())
    }
}

struct SiteForgeInspectorSectionSurface: ViewModifier {
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        content
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(SiteForgeVisualSystem.panePadding)
        .background(SiteForgeVisualSystem.elevatedSurface.opacity(reduceTransparency ? 1 : 0.55),
                    in: RoundedRectangle(cornerRadius: SiteForgeVisualSystem.controlCornerRadius))
        .overlay {
            RoundedRectangle(cornerRadius: SiteForgeVisualSystem.controlCornerRadius)
                .strokeBorder(contrast == .increased ? Color.primary.opacity(0.5) : SiteForgeVisualSystem.quietBoundary, lineWidth: 1)
                .allowsHitTesting(false).accessibilityHidden(true)
        }
    }
}

/// A native Button makes the entire visible disclosure row its real pointer,
/// keyboard and accessibility action. The default macOS triangle's reported
/// frame can include an outdented gutter that is not actually clickable.
struct SiteForgeInspectorDisclosureStyle: DisclosureGroupStyle {
    let identifier: String
    func makeBody(configuration: Configuration) -> some View {
        VStack(alignment: .leading, spacing: SiteForgeVisualSystem.standardSpacing) {
            Button { configuration.isExpanded.toggle() } label: {
                HStack(spacing: SiteForgeVisualSystem.compactSpacing) {
                    Image(systemName: configuration.isExpanded ? "chevron.down" : "chevron.right")
                        .font(.caption.weight(.semibold)).frame(width: 12).accessibilityHidden(true)
                    configuration.label.fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                }.contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityValue(configuration.isExpanded ? "Expanded" : "Collapsed")
            .accessibilityHint("Show or hide this section")
            .accessibilityIdentifier(identifier)
            if configuration.isExpanded {
                Divider().accessibilityHidden(true)
                VStack(alignment: .leading, spacing: SiteForgeVisualSystem.standardSpacing) {
                    configuration.content
                }
                    .disclosureGroupStyle(.automatic)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(SiteForgeInspectorSectionSurface())
    }
}

struct SiteForgeSettingsGroupStyle: GroupBoxStyle {
    @Environment(\.colorScheme) private var scheme
    @Environment(\.colorSchemeContrast) private var contrast

    func makeBody(configuration: Configuration) -> some View {
        let palette = SiteForgeChromePalette(scheme: scheme, contrast: contrast)
        VStack(alignment: .leading, spacing: 10) {
            configuration.label.font(.headline).fixedSize(horizontal: false, vertical: true)
            Rectangle().fill(palette.line).frame(height: 1).accessibilityHidden(true)
            configuration.content.frame(maxWidth: .infinity, alignment: .leading)
            Rectangle().fill(palette.line).frame(height: 1).accessibilityHidden(true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Preference group")
        .accessibilityIdentifier("settings.card")
    }
}

struct SiteForgeRowSurface: ViewModifier {
    let selected: Bool
    @Environment(\.controlActiveState) private var activity
    @Environment(\.colorSchemeContrast) private var contrast
    @State private var hovering = false

    func body(content: Content) -> some View {
        content
            .frame(minHeight: SiteForgeVisualSystem.compactControlHeight)
            .background(selected ? (activity == .inactive ? SiteForgeVisualSystem.inactiveSelectionTint : SiteForgeVisualSystem.selectionTint)
                        : (hovering ? SiteForgeVisualSystem.hoverSurface : .clear),
                        in: RoundedRectangle(cornerRadius: SiteForgeVisualSystem.rowCornerRadius, style: .continuous))
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: SiteForgeVisualSystem.rowCornerRadius, style: .continuous)
                        .strokeBorder(contrast == .increased ? Color.primary.opacity(0.6) : SiteForgeVisualSystem.selectionBoundary)
                        .allowsHitTesting(false)
                }
            }
            .onHover { hovering = $0 }
    }
}

private struct SiteForgeCardModifier: ViewModifier {
    let emphasized: Bool
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        content
            .padding(SiteForgeVisualSystem.cardPadding)
            .background(
                emphasized && !reduceTransparency ? AnyShapeStyle(.regularMaterial) : AnyShapeStyle(SiteForgeVisualSystem.elevatedSurface),
                in: RoundedRectangle(cornerRadius: SiteForgeVisualSystem.cardCornerRadius, style: .continuous)
            )
            .overlay {
                RoundedRectangle(cornerRadius: SiteForgeVisualSystem.cardCornerRadius, style: .continuous)
                    .strokeBorder(contrast == .increased ? Color.primary.opacity(0.5) : SiteForgeVisualSystem.quietBoundary, lineWidth: 1)
                    .allowsHitTesting(false)
            }
    }
}

struct WorkspaceMaterialEnvironment: Equatable, Sendable {
    var reduceTransparency: Bool
    var contrast: WorkspaceContrastMode
    var appearance: WorkspaceAppearanceMode
    var activity: WorkspaceWindowActivity
}

struct WorkspaceMaterialStyle: Equatable, Sendable {
    let region: WorkspaceChromeRegion
    let presentation: WorkspaceChromePresentation
    let material: WorkspaceNativeMaterial
    let blending: WorkspaceMaterialBlending
    let separatorOpacity: Double
    let isEmphasized: Bool

    var accessibilityDescription: String {
        let surface = presentation == .translucent ? "Native translucent material" : "Opaque accessibility material"
        return "\(surface), \(region.rawValue)"
    }
}

enum WorkspaceMaterialPolicy {
    static let requirementIDs: Set<String> = [
        "SF-0201-002", "SF-0201-003", "SF-0201-006", "SF-0201-007", "SF-0201-008", "SF-0201-009",
        "SF-1505-006", "SF-1505-007", "SF-1505-008",
        "SF-1605-002", "SF-1605-006", "SF-1605-007", "SF-1605-008",
    ]

    static func resolve(
        region: WorkspaceChromeRegion,
        environment: WorkspaceMaterialEnvironment
    ) -> WorkspaceMaterialStyle {
        let material: WorkspaceNativeMaterial = switch region {
        case .titlebar: .titlebar
        case .navigator, .inspector: .sidebar
        case .viewportControls: .header
        case .statusBar: .status
        case .recoveryBar: .emphasized
        case .launchCard: .launch
        }
        let strongerBoundary = environment.contrast == .increased || environment.reduceTransparency
        let inactive = environment.activity == .inactive
        return WorkspaceMaterialStyle(
            region: region,
            presentation: environment.reduceTransparency ? .opaque : .translucent,
            material: material,
            blending: !environment.reduceTransparency && (region == .navigator || region == .inspector)
                ? .behindWindow : .withinWindow,
            separatorOpacity: strongerBoundary ? 0.52 : (inactive ? 0.18 : 0.28),
            isEmphasized: region == .recoveryBar && !inactive
        )
    }

    static func preferredColorScheme(composition: DebugTestComposition = .current()) -> ColorScheme? {
        switch WorkspaceMaterialOverrides.current(composition: composition).appearance {
        case .light: .light
        case .dark: .dark
        case nil: nil
        }
    }

    static func preferredColorScheme(arguments: [String]) -> ColorScheme? {
        preferredColorScheme(composition: .current(arguments: arguments))
    }
}

/// Geometry for the explicit minimum-window development/test override. This
/// is intentionally separate from normal AppKit restoration: only callers
/// that already confirmed `-SiteForgeWindowSize minimum` may use it.
enum WorkspaceExplicitWindowPresentation {
    static func frame(
        requestedFrameSize: CGSize,
        currentOrigin: CGPoint,
        visibleFrame: CGRect
    ) -> CGRect {
        let maximumOrigin = CGPoint(
            x: max(visibleFrame.minX, visibleFrame.maxX - requestedFrameSize.width),
            y: max(visibleFrame.minY, visibleFrame.maxY - requestedFrameSize.height)
        )
        return CGRect(
            origin: CGPoint(
                x: min(max(currentOrigin.x, visibleFrame.minX), maximumOrigin.x),
                y: min(max(currentOrigin.y, visibleFrame.minY), maximumOrigin.y)
            ),
            size: requestedFrameSize
        )
    }
}

private struct WorkspaceMaterialOverrides {
    let reduceTransparency: Bool?
    let increasedContrast: Bool?
    let appearance: WorkspaceAppearanceMode?
    let activity: WorkspaceWindowActivity?

    static func current(composition: DebugTestComposition = .current()) -> Self {
        Self(
            reduceTransparency: composition.boolValue(after: "-SiteForgeReduceTransparency"),
            increasedContrast: composition.boolValue(after: "-SiteForgeIncreaseContrast"),
            appearance: composition.value(after: "-SiteForgeAppearance").flatMap(WorkspaceAppearanceMode.init),
            activity: composition.boolValue(after: "-SiteForgeWindowInactive").map { $0 ? .inactive : .active }
        )
    }
}

private struct WorkspaceChromeModifier: ViewModifier {
    let region: WorkspaceChromeRegion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.controlActiveState) private var controlActiveState

    func body(content: Content) -> some View {
        let overrides = WorkspaceMaterialOverrides.current()
        let environment = WorkspaceMaterialEnvironment(
            reduceTransparency: overrides.reduceTransparency ?? reduceTransparency,
            contrast: overrides.increasedContrast.map { $0 ? .increased : .standard }
                ?? (contrast == .increased ? .increased : .standard),
            appearance: overrides.appearance ?? (colorScheme == .dark ? .dark : .light),
            activity: overrides.activity ?? (controlActiveState == .inactive ? .inactive : .active)
        )
        let style = WorkspaceMaterialPolicy.resolve(region: region, environment: environment)
        content
            .background {
                ZStack {
                    WorkspaceNativeMaterialView(style: style)
                    if region != .launchCard {
                        SiteForgeVisualSystem.chromeSurface.opacity(style.presentation == .opaque ? 1 : 0.84)
                    }
                }.allowsHitTesting(false)
            }
            .overlay {
                Rectangle()
                    .stroke(Color(nsColor: .separatorColor).opacity(style.separatorOpacity), lineWidth: 1)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}

extension View {
    func workspaceChrome(_ region: WorkspaceChromeRegion) -> some View {
        modifier(WorkspaceChromeModifier(region: region))
    }

    func siteForgeCard(emphasized: Bool = false) -> some View {
        modifier(SiteForgeCardModifier(emphasized: emphasized))
    }
}

private struct WorkspaceNativeMaterialView: NSViewRepresentable {
    let style: WorkspaceMaterialStyle

    func makeNSView(context: Context) -> PassthroughVisualEffectView {
        let view = PassthroughVisualEffectView()
        view.autoresizingMask = [.width, .height]
        view.setAccessibilityElement(false)
        updateNSView(view, context: context)
        return view
    }

    func updateNSView(_ view: PassthroughVisualEffectView, context: Context) {
        view.material = style.appKitMaterial
        view.blendingMode = style.blending == .behindWindow ? .behindWindow : .withinWindow
        view.state = style.presentation == .translucent ? .followsWindowActiveState : .inactive
        view.isEmphasized = style.isEmphasized
        view.wantsLayer = true
        view.layer?.backgroundColor = style.presentation == .opaque
            ? (style.region == .launchCard ? SiteForgeVisualSystem.launchSurfaceNSColor : SiteForgeVisualSystem.chromeSurfaceNSColor).cgColor
            : NSColor.clear.cgColor
    }
}

final class PassthroughVisualEffectView: NSVisualEffectView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
}

private extension WorkspaceMaterialStyle {
    var appKitMaterial: NSVisualEffectView.Material {
        switch material {
        case .titlebar: .titlebar
        case .sidebar: .sidebar
        case .header: .headerView
        case .status: .underWindowBackground
        case .emphasized: .hudWindow
        case .launch: .popover
        }
    }
}

struct WorkspaceWindowConfigurator: NSViewRepresentable {
    func makeNSView(context: Context) -> WorkspaceWindowConfigurationView {
        let view = WorkspaceWindowConfigurationView(frame: .zero)
        DispatchQueue.main.async { view.configureWindow() }
        return view
    }

    func updateNSView(_ view: WorkspaceWindowConfigurationView, context: Context) {
        DispatchQueue.main.async { view.configureWindow() }
    }

    static func dismantleNSView(
        _ view: WorkspaceWindowConfigurationView,
        coordinator: Void
    ) {
        view.detach()
    }
}

/// A workspace window is identified by a marker installed from the root of the
/// `WindowGroup`. AppKit also reports native colour panels, sheets, and other
/// auxiliary windows through the application's key/main-window notifications;
/// those windows must never inherit the document workspace's size or chrome.
@MainActor
enum WorkspaceWindowRolePolicy {
    static let workspaceIdentifier = NSUserInterfaceItemIdentifier("app.siteforge.workspace")
    static let didRegisterNotification = Notification.Name("SiteForgeWorkspaceWindowDidRegister")

    static func register(_ window: NSWindow) {
        window.identifier = workspaceIdentifier
        NotificationCenter.default.post(name: didRegisterNotification, object: window)
    }

    static func isWorkspaceDocumentWindow(_ window: NSWindow) -> Bool {
        window.identifier == workspaceIdentifier
            && !(window is NSPanel)
            && window.sheetParent == nil
            && window.parent == nil
    }
}

struct WorkspaceWindowRoleMarker: NSViewRepresentable {
    func makeNSView(context: Context) -> WorkspaceWindowRoleMarkerView {
        WorkspaceWindowRoleMarkerView(frame: .zero)
    }

    func updateNSView(_ view: WorkspaceWindowRoleMarkerView, context: Context) {
        view.registerWindowIfNeeded()
    }
}

@MainActor
final class WorkspaceWindowRoleMarkerView: NSView {
    private weak var registeredWindow: NSWindow?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        registerWindowIfNeeded()
    }

    func registerWindowIfNeeded() {
        guard let window, window !== registeredWindow else { return }
        registeredWindow = window
        WorkspaceWindowRolePolicy.register(window)
    }
}

@MainActor
final class WorkspaceWindowLifecycleOwner: NSObject {
    private var installed = false
    private var configured = Set<ObjectIdentifier>()
    private let diagnostics = UITestWindowLifecycleDiagnostics.current()

    override init() {
        super.init()
        diagnostics.record(phase: "owner-created", windows: [])
    }

    func install() {
        precondition(Thread.isMainThread)
        guard !installed else { return }
        installed = true
        diagnostics.record(phase: "observers-installed", windows: [])
        let center = NotificationCenter.default
        for name in [NSWindow.didBecomeKeyNotification, NSWindow.didBecomeMainNotification] {
            center.addObserver(self, selector: #selector(windowDidBecomeUsable(_:)), name: name, object: nil)
        }
        center.addObserver(
            self,
            selector: #selector(windowDidBecomeUsable(_:)),
            name: WorkspaceWindowRolePolicy.didRegisterNotification,
            object: nil
        )
        center.addObserver(
            self,
            selector: #selector(applicationDidFinishLaunching(_:)),
            name: NSApplication.didFinishLaunchingNotification,
            object: nil
        )
        #if DEBUG
        let composition = DebugTestComposition.current()
        if composition.boolValue(after: "-SiteForgeUITestMode") == true,
           let token = composition.value(after: "-SiteForgeUITestGeometryToken"),
           UUID(uuidString: token) != nil {
            let name = Notification.Name("app.siteforge.test-window-phase." + token)
            DistributedNotificationCenter.default().addObserver(self, selector: #selector(applyTestWindowPhase(_:)),
                name: name, object: nil, suspensionBehavior: .deliverImmediately)
        }
        #endif
        configureExistingWindows()
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
        #if DEBUG
        DistributedNotificationCenter.default().removeObserver(self)
        #endif
    }

    #if DEBUG
    @objc private func applyTestWindowPhase(_ notification: Notification) {
        guard let window = NSApp.keyWindow,
              window.attachedSheet == nil, !window.styleMask.contains(.fullScreen),
              let visible = window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame else { return }
        // Named auxiliary review phases use the same test-only native geometry
        // route as the workspace, without assigning it the document's role.
        if window.identifier?.rawValue == "SiteForge.Testing",
           let phase = notification.object as? String,
           ["testing-normal", "testing-compact"].contains(phase) {
            let size = phase == "testing-compact" ? CGSize(width: 720, height: 552) : CGSize(width: 900, height: 692)
            diagnostics.record(phase: "testing-minimum-\(window.minSize.width)-\(window.minSize.height)", windows: [window])
            guard size.width >= window.minSize.width, size.height >= window.minSize.height else { return }
            window.setFrame(WorkspaceExplicitWindowPresentation.frame(requestedFrameSize: size,
                currentOrigin: window.frame.origin, visibleFrame: visible), display: true, animate: false)
            return
        }
        guard WorkspaceWindowRolePolicy.isWorkspaceDocumentWindow(window) else { return }
        let composition = DebugTestComposition.current()
        if notification.object as? String == "visible" {
            fitTestWindow(window, visibleFrame: visible)
            diagnostics.record(phase: "test-phase-visible", windows: [window])
            return
        }
        guard notification.object as? String == "requested" else { return }
        let minimum = WorkspaceMetrics.requestedWindowFrameSize(contentSize: WorkspaceMetrics.minimumWindowSize,
            currentFrameSize: window.frame.size, currentContentLayoutSize: window.contentLayoutRect.size)
        if let placement = WorkspaceMetrics.requestedUITestWindowPlacement(composition: composition) {
            let requested = WorkspaceMetrics.uiTestWindowFrame(
                windowFrame: CGRect(origin: window.frame.origin, size: minimum), visibleFrame: visible, placement: placement)
            window.minSize = CGSize(width: min(1_100, visible.width), height: 1)
            window.setFrame(requested, display: true, animate: false)
            diagnostics.record(phase: "configuration-succeeded-constrained", windows: [window])
        } else if let review = WorkspaceMetrics.requestedReviewFrameSize(composition: composition)
                    ?? WorkspaceMetrics.requestedWindowSize(composition: composition).map({ _ in minimum }) {
            window.minSize = CGSize(width: min(1_100, visible.width), height: 1)
            let requested = WorkspaceExplicitWindowPresentation.frame(requestedFrameSize: review,
                currentOrigin: window.frame.origin, visibleFrame: visible)
            window.setFrame(requested, display: true, animate: false)
            diagnostics.record(phase: "configuration-succeeded-minimum", windows: [window])
        }
    }

    private func fitTestWindow(_ window: NSWindow, visibleFrame: CGRect) {
        window.minSize = CGSize(width: min(visibleFrame.width, WorkspaceMetrics.minimumWindowSize.width), height: 1)
        window.setFrameAutosaveName("")
        if !window.frame.isApproximatelyEqual(to: visibleFrame) {
            window.setFrame(visibleFrame, display: true, animate: false)
        }
    }
    #endif

    @objc private func windowDidBecomeUsable(_ notification: Notification) {
        precondition(Thread.isMainThread)
        guard let window = notification.object as? NSWindow else { return }
        diagnostics.record(phase: "window-became-usable", windows: [window])
        configure(window)
    }

    @objc private func applicationDidFinishLaunching(_ notification: Notification) {
        precondition(Thread.isMainThread)
        diagnostics.record(phase: "application-did-finish-launching", windows: NSApplication.shared.windows)
        configureExistingWindows()
    }

    private func configureExistingWindows() {
        precondition(Thread.isMainThread)
        NSApplication.shared.windows.forEach(configure)
    }

    private func configure(_ window: NSWindow) {
        precondition(Thread.isMainThread)
        guard WorkspaceWindowRolePolicy.isWorkspaceDocumentWindow(window) else {
            diagnostics.record(phase: "configuration-ignored-nonworkspace", windows: [window])
            return
        }
        guard window.isVisible, !configured.contains(ObjectIdentifier(window)) else {
            diagnostics.record(phase: "configuration-deferred", windows: [window])
            return
        }
        window.titlebarAppearsTransparent = false
        window.toolbarStyle = .unified
        window.titlebarSeparatorStyle = .automatic
        window.backgroundColor = .windowBackgroundColor
        window.isOpaque = true
        let composition = DebugTestComposition.current()
        guard let visibleFrame = window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame else {
            diagnostics.record(phase: "configuration-no-visible-frame", windows: [window])
            return
        }
        #if DEBUG
        if composition.boolValue(after: "-SiteForgeUITestMode") == true {
            fitTestWindow(window, visibleFrame: visibleFrame)
            configured.insert(ObjectIdentifier(window))
            diagnostics.record(phase: "window-ready", windows: [window])
            return
        }
        #endif
        let frameSize = WorkspaceMetrics.requestedWindowFrameSize(contentSize: WorkspaceMetrics.minimumWindowSize, currentFrameSize: window.frame.size, currentContentLayoutSize: window.contentLayoutRect.size)
        if let placement = WorkspaceMetrics.requestedUITestWindowPlacement(composition: composition) {
            window.minSize = WorkspaceMetrics.effectiveMinimumWindowSize(composition: composition)
            window.setFrame(WorkspaceMetrics.uiTestWindowFrame(windowFrame: .init(origin: window.frame.origin, size: frameSize), visibleFrame: visibleFrame, placement: placement), display: true, animate: false)
            configured.insert(ObjectIdentifier(window))
            diagnostics.record(phase: "configuration-succeeded-constrained", windows: [window])
            return
        }
        let reviewFrameSize = WorkspaceMetrics.requestedReviewFrameSize(composition: composition)
        if reviewFrameSize != nil || WorkspaceMetrics.requestedWindowSize(composition: composition) != nil {
            // This explicit Debug/UI-test mode exercises the production
            // minimum content geometry. General UI tests continue to use the
            // normal visible-frame presentation below.
            window.setFrameAutosaveName("")
            window.minSize = WorkspaceMetrics.minimumWindowSize
            let desired = WorkspaceExplicitWindowPresentation.frame(
                requestedFrameSize: reviewFrameSize ?? frameSize,
                currentOrigin: window.frame.origin,
                visibleFrame: visibleFrame
            )
            if !window.frame.isApproximatelyEqual(to: desired) {
                window.setFrame(desired, display: true, animate: false)
            }
            configured.insert(ObjectIdentifier(window))
            diagnostics.record(phase: "configuration-succeeded-minimum", windows: [window])
            return
        }
        window.minSize = WorkspaceMetrics.minimumWindowSize
        let genericTest = composition.boolValue(after: "-SiteForgeUITestMode") == true
        let restored: CGRect?
        if genericTest {
            window.setFrameAutosaveName("")
            restored = nil
        } else {
            window.setFrameAutosaveName(WorkspaceWindowPresentation.frameAutosaveName)
            restored = window.setFrameUsingName(WorkspaceWindowPresentation.frameAutosaveName) ? window.frame : nil
        }
        let desired = WorkspaceWindowPresentation.initialFrame(visibleFrame: visibleFrame, restoredFrame: restored, minimumFrameSize: frameSize)
        if !window.frame.isApproximatelyEqual(to: desired) { window.setFrame(desired, display: true, animate: false) }
        configured.insert(ObjectIdentifier(window))
        diagnostics.record(phase: "window-ready", windows: [window])
    }
}

/// Test-only launch evidence. It is deliberately file-backed because the
/// failure being diagnosed can occur before SwiftUI exposes an AX window.
/// Release builds ignore every argument and never create this file.
@MainActor
private final class UITestWindowLifecycleDiagnostics {
    private let path: URL?
    private let runIdentifier: String

    private init(path: URL?, runIdentifier: String) {
        self.path = path
        self.runIdentifier = runIdentifier
    }

    static func current() -> UITestWindowLifecycleDiagnostics {
#if DEBUG
        let composition = DebugTestComposition.current()
        guard composition.boolValue(after: "-SiteForgeUITestMode") == true,
              let rawPath = composition.value(after: "-SiteForgeUITestDiagnosticPath"),
              let runIdentifier = composition.value(after: "-SiteForgeUITestRunID") else {
            return UITestWindowLifecycleDiagnostics(path: nil, runIdentifier: "disabled")
        }
        return UITestWindowLifecycleDiagnostics(
            path: URL(fileURLWithPath: rawPath),
            runIdentifier: runIdentifier
        )
#else
        UITestWindowLifecycleDiagnostics(path: nil, runIdentifier: "disabled")
#endif
    }

    func record(phase: String, windows: [NSWindow]) {
        guard let path else { return }
        let frameSummary = windows.map { window in
            let frame = window.frame
            return "visible=\(window.isVisible);key=\(window.isKeyWindow);main=\(window.isMainWindow);frame={x=\(Int(frame.minX));y=\(Int(frame.minY));w=\(Int(frame.width));h=\(Int(frame.height))}"
        }.joined(separator: "|")
        let bundle = Bundle.main.bundleIdentifier ?? "unavailable"
        let executable = Bundle.main.executableURL?.path
            .components(separatedBy: "/SiteForge.app/").last
            .map { "SiteForge.app/\($0)" } ?? "unavailable"
        let line = "run=\(runIdentifier);phase=\(phase);pid=\(ProcessInfo.processInfo.processIdentifier);bundle=\(bundle);executable=\(executable);windowCount=\(windows.count);windows=\(frameSummary)\n"
        let existing = (try? String(contentsOf: path, encoding: .utf8)) ?? ""
        try? (existing + line).data(using: .utf8)?.write(to: path, options: .atomic)
    }
}

@MainActor
final class WorkspaceWindowConfigurationView: NSView {
    private weak var configuredWindow: NSWindow?
    private var observationTokens: [NSObjectProtocol] = []
    private var configurationScheduled = false
    private var originalWindowMinimumSize: CGSize?
    private var requestedWindowFrameSize: CGSize?
    private var didApplyNormalPresentation = false
    private var didApplyConstrainedPresentation = false

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if configuredWindow !== window {
            detach()
            configuredWindow = window
            originalWindowMinimumSize = window?.minSize
            if let window {
                WorkspaceWindowRolePolicy.register(window)
            }
            installPlacementObserversIfNeeded()
        }
        scheduleConfiguration()
    }

    func configureWindow(composition: DebugTestComposition = .current()) {
        guard let window else { return }
        // SwiftUI can assign its scene identifier after viewDidMoveToWindow.
        // Reassert the document role once the anchored view is updated so the
        // lifecycle owner never mistakes this window for an auxiliary panel.
        if !WorkspaceWindowRolePolicy.isWorkspaceDocumentWindow(window) {
            WorkspaceWindowRolePolicy.register(window)
        }
        if composition.boolValue(after: "-SiteForgeUITestMode") == true { return }
        // Scene-root configuration can attach before AppKit has ordered the
        // initial launch window. Deferring until it is visible avoids a
        // launch-time frame mutation that temporarily removes the AX window.
        guard window.isVisible else {
            let token = NotificationCenter.default.addObserver(
                forName: NSWindow.didBecomeKeyNotification,
                object: window,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated {
                    if let token = self?.observationTokens.first {
                        NotificationCenter.default.removeObserver(token)
                    }
                    self?.scheduleConfiguration()
                }
            }
            observationTokens.append(token)
            return
        }
        window.titlebarAppearsTransparent = false
        window.toolbarStyle = .unified
        window.titlebarSeparatorStyle = .automatic
        window.backgroundColor = .windowBackgroundColor
        window.isOpaque = true
        if requestedWindowFrameSize == nil {
            if let reviewFrameSize = WorkspaceMetrics.requestedReviewFrameSize(composition: composition) {
                requestedWindowFrameSize = reviewFrameSize
            } else if let requestedSize = WorkspaceMetrics.requestedWindowSize(composition: composition) {
                requestedWindowFrameSize = WorkspaceMetrics.requestedWindowFrameSize(
                    contentSize: requestedSize,
                    currentFrameSize: window.frame.size,
                    currentContentLayoutSize: window.contentLayoutRect.size
                )
            }
        }
        if let placement = WorkspaceMetrics.requestedUITestWindowPlacement(composition: composition),
           let visibleFrame = window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame {
            // Placement is an initial presentation policy, not a window lock.
            // Later view updates / AppKit move notifications must preserve
            // genuine user title-bar moves, including on narrow displays.
            guard !didApplyConstrainedPresentation else { return }
            let requestedFrame = CGRect(
                origin: window.frame.origin,
                size: requestedWindowFrameSize ?? window.frame.size
            )
            let frame = WorkspaceMetrics.uiTestWindowFrame(
                windowFrame: requestedFrame,
                visibleFrame: visibleFrame,
                placement: placement
            )
            window.minSize = WorkspaceMetrics.effectiveMinimumWindowSize(composition: composition)
            if !window.frame.isApproximatelyEqual(to: frame) {
                // setFrame is required here: setFrameOrigin can be constrained back to
                // the leading/top edge when a production-minimum window is larger than
                // a hosted test display.
                window.setFrame(frame, display: true, animate: false)
            }
            didApplyConstrainedPresentation = true
        } else if let requestedWindowFrameSize,
                  let visibleFrame = window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame {
            // The scene-root configurator and lifecycle owner can run in
            // either order. Preserve the explicit minimum override here so a
            // later SwiftUI update cannot replace it with normal maximized
            // presentation.
            applyExplicitRequestedFrame(
                requestedWindowFrameSize,
                to: window,
                visibleFrame: visibleFrame
            )
        } else {
            // General UI-test composition deliberately shares the production
            // visible-frame policy. Only an explicit named safe-edge request
            // receives constrained geometry; test mode alone must not leave
            // a fresh workspace at arbitrary AppKit default dimensions.
            applyNormalPresentationIfNeeded(to: window)
        }
    }

    func detach() {
        if let configuredWindow, let originalWindowMinimumSize {
            configuredWindow.minSize = originalWindowMinimumSize
        }
        observationTokens.forEach(NotificationCenter.default.removeObserver)
        observationTokens.removeAll()
        configuredWindow = nil
        configurationScheduled = false
        originalWindowMinimumSize = nil
        requestedWindowFrameSize = nil
        didApplyNormalPresentation = false
        didApplyConstrainedPresentation = false
    }

    private func installPlacementObserversIfNeeded() {
        guard DebugTestComposition.current().boolValue(after: "-SiteForgeUITestMode") != true,
              WorkspaceMetrics.usesDeterministicUITestPlacement(),
              let configuredWindow else { return }
        let center = NotificationCenter.default
        let windowNotifications: [Notification.Name] = [
            NSWindow.didBecomeKeyNotification,
            NSWindow.didChangeScreenNotification,
            NSWindow.didMoveNotification,
            NSWindow.didResizeNotification,
        ]
        observationTokens = windowNotifications.map { name in
            center.addObserver(
                forName: name,
                object: configuredWindow,
                queue: .main
            ) { [weak self] _ in
                MainActor.assumeIsolated { self?.scheduleConfiguration() }
            }
        }
        observationTokens.append(center.addObserver(
            forName: NSApplication.didBecomeActiveNotification,
            object: NSApp,
            queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.scheduleConfiguration() }
        })
    }

    private func scheduleConfiguration() {
        guard !configurationScheduled else { return }
        configurationScheduled = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.configurationScheduled = false
            self.configureWindow()
        }
    }

    private func applyExplicitRequestedFrame(
        _ requestedFrameSize: CGSize,
        to window: NSWindow,
        visibleFrame: CGRect
    ) {
        window.setFrameAutosaveName("")
        window.minSize = WorkspaceMetrics.minimumWindowSize
        let desired = WorkspaceExplicitWindowPresentation.frame(
            requestedFrameSize: requestedFrameSize,
            currentOrigin: window.frame.origin,
            visibleFrame: visibleFrame
        )
        if !window.frame.isApproximatelyEqual(to: desired) {
            window.setFrame(desired, display: true, animate: false)
        }
    }

    private func applyNormalPresentationIfNeeded(to window: NSWindow) {
        guard !didApplyNormalPresentation,
              let visibleFrame = window.screen?.visibleFrame ?? NSScreen.main?.visibleFrame else { return }
        didApplyNormalPresentation = true

        window.minSize = WorkspaceMetrics.minimumWindowSize
        let isGenericUITest = DebugTestComposition.current().boolValue(after: "-SiteForgeUITestMode") == true
            && !WorkspaceMetrics.usesDeterministicUITestPlacement()
        // Automation must neither consume nor mutate user restoration state.
        // It always starts from the usable screen frame; production retains
        // AppKit restoration when that frame is valid.
        let restored: CGRect?
        if isGenericUITest {
            window.setFrameAutosaveName("")
            restored = nil
        } else {
            window.setFrameAutosaveName(WorkspaceWindowPresentation.frameAutosaveName)
            restored = window.setFrameUsingName(WorkspaceWindowPresentation.frameAutosaveName)
                ? window.frame : nil
        }
        let minimumFrameSize = WorkspaceMetrics.requestedWindowFrameSize(
            contentSize: WorkspaceMetrics.minimumWindowSize,
            currentFrameSize: window.frame.size,
            currentContentLayoutSize: window.contentLayoutRect.size
        )
        let desired = WorkspaceWindowPresentation.initialFrame(
            visibleFrame: visibleFrame,
            restoredFrame: restored,
            minimumFrameSize: minimumFrameSize
        )
        if !window.frame.isApproximatelyEqual(to: desired) {
            window.setFrame(desired, display: true, animate: false)
        }
    }

}

private extension CGRect {
    func isApproximatelyEqual(to other: CGRect, tolerance: CGFloat = 0.5) -> Bool {
        abs(minX - other.minX) <= tolerance
            && abs(minY - other.minY) <= tolerance
            && abs(width - other.width) <= tolerance
            && abs(height - other.height) <= tolerance
    }
}
