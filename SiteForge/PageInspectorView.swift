import SwiftUI

// Phase C1 (owner 2026-12-01 2:11 PM EST; S2 plan step 8, S3 plan steps 4,
// 9 and 11): the Page scope. Shown in every Inspector pane when nothing is
// selected (Escape, an empty-canvas click, a page row click, the Page crumb).
// Page search settings, and their translations (OD-189), stay edited in
// Website Settings (S3 D1=B). Header & Footer shows each page's Site /
// This page only / None choice through `SiteChromeSummary` and
// `SiteChromeRoleControls` (ADR-0165, lane C3b).

struct PageInspectorView<Background: View>: View {
    @ObservedObject var state: WorkspaceShellState
    let page: DocumentPage
    let background: () -> Background

    init(state: WorkspaceShellState, page: DocumentPage, @ViewBuilder background: @escaping () -> Background) {
        self.state = state
        self.page = page
        self.background = background
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(alignment: .leading, spacing: SiteForgeVisualSystem.standardSpacing) {
                InspectorScopeHeader(state: state, title: page.name, kindTitle: PageScopeSummary.roleTitle(page.role),
                                     systemImage: page.role == .home ? "house" : "doc")
                    .modifier(SiteForgeInspectorSectionSurface())
                PageIdentityInspectorSection(state: state, page: page)
                InspectorSection(state: state, section: .background, summary: state.pageBackgroundSummary) {
                    background()
                }
                PageChromeInspectorSection(state: state, page: page)
                PageFlowInspectorSection(state: state, page: page)
                PageSearchInspectorSection(state: state, page: page)
                PageVariablesInspectorSection(state: state, page: page)
                InspectorSection(state: state, section: .pageInteractions) {
                    PageInteractionsOverview(state: state)
                }
                InspectorSection(state: state, section: .canvas, summary: state.isSnappingSuppressed ? "Snapping off" : nil) {
                    CanvasGuidesInspectorControls(state: state)
                }
            }
            .padding(.horizontal, SiteForgeVisualSystem.panePadding)
            .padding(.bottom, SiteForgeVisualSystem.inspectorBottomClearance)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .accessibilityElement(children: .contain)
            .accessibilityLabel("Page \(page.name)")
            .accessibilityIdentifier("inspector.page")
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .accessibilityIdentifier("inspector.page.scroll")
    }
}

private struct PageIdentityInspectorSection: View {
    @ObservedObject var state: WorkspaceShellState
    let page: DocumentPage

    var body: some View {
        InspectorSection(state: state, section: .page) {
            PageInspectorRow(label: "Name", value: page.name, identifier: "inspector.page.name")
            PageInspectorRow(label: "Address", value: page.route.rawValue, identifier: "inspector.page.route")
            HStack {
                Button("Rename Page…") { state.presentPageEditor(.rename, pageID: page.id) }
                    .accessibilityIdentifier("inspector.page.rename")
                Button("Edit Route…") { state.presentPageEditor(.route, pageID: page.id) }
                    .disabled(page.role != .standard)
                    .help(page.role == .standard ? "Change this page's address." : "The Home and Not Found pages keep their fixed addresses.")
                    .accessibilityIdentifier("inspector.page.editRoute")
            }
            .controlSize(.small)
            PageTranslationFields(state: state, page: page, fields: [.name], group: "name")
        }
    }
}

private struct PageChromeInspectorSection: View {
    @ObservedObject var state: WorkspaceShellState
    let page: DocumentPage

    var body: some View {
        // ADR-0165 (lane C3b): Site · This page only · None per role.
        let summary = SiteChromeSummary(document: state.authoringDocument, page: page)
        InspectorSection(state: state, section: .headerFooter,
                         summary: "Header: \(SiteChromeModeChoice(summary.header).title) · Footer: \(SiteChromeModeChoice(summary.footer).title)") {
            SiteChromeRoleControls(state: state, page: page, role: .header, summary: summary)
            SiteChromeRoleControls(state: state, page: page, role: .footer, summary: summary)
            if !state.siteChromeStatus.isEmpty {
                Text(state.siteChromeStatus)
                    .font(.caption).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("inspector.page.chrome.result")
            }
            Text("Site: one shared header or footer; editing it changes every page that uses it. This page only: an independent copy. Copy to Pages adds independent copies; to share one header on every page, use Make Site Header….")
                .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("inspector.page.chrome.explanation")
            Button("Copy Header/Footer to Pages…") { state.presentPageChromeCopy() }
                .controlSize(.small)
                .disabled(!state.canCopyPageChrome)
                .help(state.canCopyPageChrome ? "Add missing Header/Footer to selected pages as independent editable content."
                    : "Add a Header or Footer to this normal website page and wait for the current canvas.")
                .accessibilityIdentifier("inspector.page.chrome.copy")
        }
    }
}

private struct PageFlowInspectorSection: View {
    @ObservedObject var state: WorkspaceShellState
    let page: DocumentPage

    var body: some View {
        let sections = PageScopeSummary.flowSections(in: page)
        InspectorSection(state: state, section: .pageFlow,
                         summary: sections.count == 1 ? "1 Section" : "\(sections.count) Sections") {
            if sections.isEmpty {
                Text("This page has no connected Sections. Insert a Section to start the page flow.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("inspector.page.flow.empty")
            } else {
                ForEach(Array(sections.enumerated()), id: \.element.id) { index, node in
                    Button { state.performSelectionCommand(.replace, targetID: node.id, provenance: .pointer) } label: {
                        HStack(spacing: SiteForgeVisualSystem.compactSpacing) {
                            Text("\(index + 1)").font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                            Text(node.name.isEmpty ? "Section" : node.name).lineLimit(1)
                            Spacer(minLength: 0)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!state.pageEditingIsAvailable)
                    .accessibilityLabel("Select Section \(index + 1), \(node.name)")
                    .accessibilityIdentifier("inspector.page.flow.\(index)")
                }
                Text("Select a Section to change its order, height or inner spacing.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
        }
    }
}

private struct PageSearchInspectorSection: View {
    @ObservedObject var state: WorkspaceShellState
    let page: DocumentPage

    var body: some View {
        let metadata = state.documentSession.document.websiteMetadata
        let indexing = PageScopeSummary.allowsIndexing(page: page, metadata: metadata)
        InspectorSection(state: state, section: .searchSharing,
                         summary: indexing ? "Search engines may list it" : "Hidden from search engines") {
            PageInspectorRow(label: "Title", value: PageScopeSummary.searchTitle(page: page, metadata: metadata),
                             identifier: "inspector.page.search.title")
            PageInspectorRow(label: "Description", value: PageScopeSummary.searchDescription(page: page, metadata: metadata),
                             identifier: "inspector.page.search.description")
            PageInspectorRow(label: "Search engines", value: indexing ? "May list this page" : "Asked not to list this page",
                             identifier: "inspector.page.search.indexing")
            PageSearchTranslationSummary(state: state, page: page)
            Button("Edit in Website Settings…") { state.presentWebsiteSettings() }
                .controlSize(.small)
                .disabled(state.websiteSettingsIdentity == nil)
                .help("Opens Website Settings on this page. Page title, description and their translations, search indexing and page code are edited there.")
                .accessibilityIdentifier("inspector.page.search.edit")
        }
    }
}

private struct PageVariablesInspectorSection: View {
    @ObservedObject var state: WorkspaceShellState
    let page: DocumentPage

    var body: some View {
        let variables = CanonicalPageState.variables(on: page)
        InspectorSection(state: state, section: .pageVariables,
                         summary: variables.count == 1 ? "1 variable" : "\(variables.count) variables",
                         hasAuthoredValues: !variables.isEmpty) {
            if variables.isEmpty {
                Text("No page variables. Interactions can set variables, and objects can be visible only while one matches.")
                    .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("inspector.page.variables.empty")
            } else {
                ForEach(Array(variables.enumerated()), id: \.element.id) { index, variable in
                    Text(variable.name)
                        .lineLimit(1)
                        .accessibilityIdentifier("inspector.page.variables.\(index)")
                }
            }
            Button("Edit Page Variables…") { state.revealPageBackground(pageID: page.id) }
                .controlSize(.small)
                .disabled(!state.pageEditingIsAvailable || state.pageBackgroundUnavailableReason != nil)
                .help(state.pageBackgroundUnavailableReason ?? "Page variables are stored on the page and edited with the Page Background.")
                .accessibilityIdentifier("inspector.page.variables.edit")
        }
    }
}

/// OD-189 (owner 2026-12-01, lane QZ): page title and description translations
/// are edited in Website Settings beside the default-language values; Page
/// scope › Search & Sharing only says how many languages have them (read-only).
private struct PageSearchTranslationSummary: View {
    @ObservedObject var state: WorkspaceShellState
    @ObservedObject var features: FeatureFlagStore = .shared
    let page: DocumentPage

    var body: some View {
        let document = state.documentSession.document
        let locales = SiteTranslationInspection.translatableLocales(document.localization)
        if features.isEnabled(.siteLanguages), !locales.isEmpty,
           let stored = document.pages.first(where: { $0.id == page.id }) {
            PageInspectorRow(label: "Translations", value: Self.summary(stored, locales: locales, in: document),
                             identifier: "inspector.page.search.translations")
        }
    }

    /// The Website Settings rule: a language is translated when it has its own
    /// translation of each of these values the page has (the Missing marker rule).
    static func summary(_ page: DocumentPage, locales: [SiteLocale], in document: CanonicalDocument) -> String {
        guard let root = CanonicalPageTranslations.root(of: page) else {
            return "Can't be translated: this page has no single page frame."
        }
        let fields: [SitePageTranslationField] = [.metaTitle, .metaDescription]
        let owned = fields.filter { CanonicalPageTranslations.baseValue($0, of: page, in: document) != nil }
        guard !owned.isEmpty else { return "This page has no title or description of its own to translate." }
        let missing = locales.filter { locale in
            owned.contains { CanonicalPageTranslations.value($0, for: locale.id, on: root) == nil }
        }
        let translated = locales.count - missing.count
        let count: String = "Translated in \(translated) of \(locales.count) " + (locales.count == 1 ? "language" : "languages")
        guard !missing.isEmpty else { return count }
        let names: String = missing.map(\.name).joined(separator: ", ")
        return count + ". Missing in " + names + "."
    }
}

/// OD-090 part 2 (lane E3U, LANE-PE-E3M): the page's name (Page section here)
/// or its search title and description (Website Settings' page form, moved
/// there by OD-189, lane QZ; group "search" keeps the identifiers) per
/// language. Shown while the site has a language besides the default and Site
/// languages is on. Uses the Translations section's language choice, so both
/// stay in step.
struct PageTranslationFields: View {
    @ObservedObject var state: WorkspaceShellState
    @ObservedObject var features: FeatureFlagStore = .shared
    let page: DocumentPage
    let fields: [SitePageTranslationField]
    /// "name" or "search": keeps the two sections' identifiers apart.
    let group: String

    var body: some View {
        let document = state.documentSession.document
        if features.isEnabled(.siteLanguages),
           let localization = document.localization,
           let localeID = state.translationInspectorEffectiveLocaleID,
           let stored = document.pages.first(where: { $0.id == page.id }) {
            // Rebuilt for another page or language. R16-F2: not for the editor's own
            // Apply/Use Fallback (another field's draft stays); any other project
            // change drops the drafts (`PageTranslationEditor.ownCommitRevision`).
            PageTranslationEditor(state: state, page: stored, fields: fields, group: group,
                                  localization: localization, localeID: localeID, openingRevision: document.revision)
                .id("pageTranslation:\(group):\(page.id.description):\(localeID.description)")
        }
    }
}

/// One language's values with which rule chose each (translation, fallback
/// or the page's own value), a "Missing" marker when this language has no
/// translation of a value the page has, and the other languages still missing
/// one. Apply and Use Fallback are one undoable edit each; Escape discards a draft.
private struct PageTranslationEditor: View {
    @ObservedObject var state: WorkspaceShellState
    let page: DocumentPage
    let fields: [SitePageTranslationField]
    let group: String
    let localization: SiteLocalization
    let localeID: SiteLocaleID
    let openingRevision: UInt64
    @State private var drafts: [SitePageTranslationField: String] = [:]
    /// R16-F2: the revision this editor's own last commit left; a revision
    /// change to anything else (Undo, another edit) drops the drafts.
    @State private var ownCommitRevision: UInt64?
    @FocusState private var focusedField: SitePageTranslationField?

    private var root: DocumentNode? { CanonicalPageTranslations.root(of: page) }
    private var localeName: String { localization.locale(localeID)?.name ?? "this language" }
    private var typingDirection: LayoutDirection {
        SiteTranslationInspection.isRightToLeft(localeID, in: localization) ? .rightToLeft : .leftToRight
    }

    var body: some View {
        GroupBox("Translations") {
            VStack(alignment: .leading, spacing: SiteForgeVisualSystem.standardSpacing) {
                Picker("Language", selection: Binding(get: { localeID }, set: { state.translationInspectorLocaleID = $0 })) {
                    ForEach(SiteTranslationInspection.translatableLocales(localization)) { locale in
                        Text(locale.name).tag(locale.id)
                    }
                }
                .accessibilityHint("Chooses the language whose page translations are shown and edited")
                .accessibilityIdentifier("inspector.page.translation.\(group).locale")
                if let root {
                    ForEach(fields, id: \.self) { field in
                        fieldRow(field, root: root)
                    }
                    missingDetails(root)
                } else {
                    Text("This page has no single page frame, so its values can't be translated.")
                        .font(.caption).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("inspector.page.translation.\(group).unavailable")
                }
                if !state.pageTranslationStatus.isEmpty {
                    Text(state.pageTranslationStatus)
                        .font(.caption).fixedSize(horizontal: false, vertical: true)
                        .accessibilityIdentifier("inspector.page.translation.\(group).status")
                }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("inspector.page.translation.\(group)")
        .onChange(of: openingRevision) { _, revision in
            if revision != ownCommitRevision { drafts = [:] }
            ownCommitRevision = nil
        }
        .onChange(of: focusedField) { _, field in
            // R18-F3: Website Settings yields Return/Escape to the focused field.
            state.pageTranslationFieldIsFocused = field != nil
        }
        .onDisappear { state.pageTranslationFieldIsFocused = false }
    }

    private static func key(_ field: SitePageTranslationField) -> String {
        switch field {
        case .name: "name"
        case .metaTitle: "title"
        case .metaDescription: "description"
        }
    }

    private func baseValue(_ field: SitePageTranslationField) -> String? {
        CanonicalPageTranslations.baseValue(field, of: page, in: state.documentSession.document)
    }

    /// The same rule as the missing-translation report: the page has the
    /// value and this language has no translation of its own.
    private func isMissing(_ field: SitePageTranslationField, for id: SiteLocaleID, root: DocumentNode) -> Bool {
        baseValue(field) != nil && CanonicalPageTranslations.value(field, for: id, on: root) == nil
    }

    private func fieldRow(_ field: SitePageTranslationField, root: DocumentNode) -> some View {
        let key = Self.key(field)
        let resolution = CanonicalPageTranslations.resolve(field, on: root, for: localeID, in: localization)
        let translation = CanonicalPageTranslations.value(field, for: localeID, on: root)
        let missing = isMissing(field, for: localeID, root: root)
        let shown = resolution?.value ?? baseValue(field) ?? field.label
        let current = drafts[field] ?? translation ?? ""
        return VStack(alignment: .leading, spacing: SiteForgeVisualSystem.microSpacing) {
            HStack(spacing: SiteForgeVisualSystem.compactSpacing) {
                Text(field.label).font(.callout.weight(.medium)).accessibilityAddTraits(.isHeader)
                if missing {
                    Label("Missing", systemImage: "exclamationmark.circle")
                        .font(.caption).foregroundStyle(SiteForgeVisualSystem.danger)
                        .accessibilityLabel("Missing in \(localeName)")
                        .accessibilityIdentifier("inspector.page.translation.\(key).missingMarker")
                }
            }
            Text(resolution?.explanation ?? "\(field.label) can't be shown in this language.")
                .font(.caption).foregroundStyle(missing ? SiteForgeVisualSystem.danger : Color.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("inspector.page.translation.\(key).explanation")
            TextField(shown, text: Binding(get: { drafts[field] ?? translation ?? "" }, set: { drafts[field] = $0 }),
                      axis: .vertical)
                .textFieldStyle(.roundedBorder)
                .lineLimit(1...4)
                .environment(\.layoutDirection, typingDirection)
                .focused($focusedField, equals: field)
                .onSubmit { apply(field, translation: translation) }
                .onExitCommand { drafts[field] = nil }
                .disabled(!state.canEditTranslations)
                .accessibilityLabel("\(field.label) in \(localeName)")
                .accessibilityHint(resolution?.explanation ?? "")
                .accessibilityIdentifier("inspector.page.translation.\(key).value")
            HStack(spacing: SiteForgeVisualSystem.compactSpacing) {
                Button("Apply") { apply(field, translation: translation) }
                    .disabled(!state.canEditTranslations || current.isEmpty || current == translation)
                    .accessibilityLabel("Apply \(field.label.lowercased()) translation")
                    .accessibilityIdentifier("inspector.page.translation.\(key).apply")
                Button("Use Fallback") { clear(field) }
                    .disabled(!state.canEditTranslations || translation == nil)
                    .help("Remove this language's translation so the fallback language's value is shown again")
                    .accessibilityLabel("Use the fallback \(field.label.lowercased())")
                    .accessibilityIdentifier("inspector.page.translation.\(key).clear")
            }
            .controlSize(.small)
        }
    }

    /// Other languages that still miss one of these values; choosing one shows it.
    private func missingDetails(_ root: DocumentNode) -> some View {
        let others = SiteTranslationInspection.translatableLocales(localization).filter { $0.id != localeID }
        let gaps = others.compactMap { locale -> (locale: SiteLocale, fields: String)? in
            let names = fields.filter { isMissing($0, for: locale.id, root: root) }.map(\.label)
            return names.isEmpty ? nil : (locale: locale, fields: names.joined(separator: ", "))
        }
        return VStack(alignment: .leading, spacing: SiteForgeVisualSystem.microSpacing) {
            ForEach(gaps, id: \.locale.id) { gap in
                Button {
                    state.translationInspectorLocaleID = gap.locale.id
                } label: {
                    Text("Missing in \(gap.locale.name): \(gap.fields)")
                        .font(.caption)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .buttonStyle(.link)
                .accessibilityLabel("Show \(gap.locale.name)")
                .accessibilityValue("Missing \(gap.fields)")
                .accessibilityIdentifier("inspector.page.translation.\(group).missing.\(gap.locale.id.description)")
            }
        }
    }

    private func apply(_ field: SitePageTranslationField, translation: String?) {
        guard let draft = drafts[field], !draft.isEmpty, draft != translation else { return }
        if commit(draft, field) { drafts[field] = nil }
    }

    private func clear(_ field: SitePageTranslationField) {
        if commit(nil, field) { drafts[field] = nil }
    }

    private func commit(_ value: String?, _ field: SitePageTranslationField) -> Bool {
        let committed = state.commitPageTranslation(value, field: field, pageID: page.id, localeID: localeID,
                                                    openingRevision: openingRevision)
        if committed { ownCommitRevision = state.documentSession.document.revision }
        return committed
    }
}

private struct PageInspectorRow: View {
    let label: String
    let value: String
    let identifier: String

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: SiteForgeVisualSystem.compactSpacing) {
            Text(label).font(.caption).foregroundStyle(.secondary).frame(width: 92, alignment: .leading)
            Text(value)
                .font(.callout)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .textSelection(.enabled)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue(value)
        .accessibilityIdentifier(identifier)
    }
}

/// Guides & Snapping, moved from the object Layout tab (S2 D8=A). Same
/// controls, commands and identifiers as before.
struct CanvasGuidesInspectorControls: View {
    @ObservedObject var state: WorkspaceShellState

    var body: some View {
        VStack(alignment: .leading, spacing: SiteForgeVisualSystem.controlInset) {
            Text("Guides & Snapping").font(.subheadline.weight(.semibold))
            Text(state.snappingStatus)
                .font(.caption)
                .foregroundStyle(.secondary)
                .accessibilityIdentifier("inspector.snapping.status")
            HStack {
                Button("Add H Guide") {
                    state.addGuide(axis: .horizontal, position: state.viewportState.visibleWorldRect.origin.y + 100, provenance: .accessibility)
                }
                .accessibilityLabel("Add horizontal guide")
                .accessibilityIdentifier("inspector.guide.addHorizontal")
                Button("Add V Guide") {
                    state.addGuide(axis: .vertical, position: state.viewportState.visibleWorldRect.origin.x + 100, provenance: .accessibility)
                }
                .accessibilityLabel("Add vertical guide")
                .accessibilityIdentifier("inspector.guide.addVertical")
            }
            .controlSize(.small)
            if state.selectedGuideID != nil {
                Text(state.selectedGuideSummary)
                    .monospacedDigit()
                    .accessibilityIdentifier("inspector.guide.summary")
                HStack {
                    Button("Move +1") { state.moveSelectedGuide(by: 1, provenance: .accessibility) }
                        .accessibilityLabel("Move selected guide one point")
                        .accessibilityIdentifier("inspector.guide.move")
                    Button("Remove") { state.removeSelectedGuide(provenance: .accessibility) }
                        .accessibilityLabel("Remove selected guide")
                        .accessibilityIdentifier("inspector.guide.remove")
                }
                .controlSize(.small)
            }
            Toggle("Suppress snapping", isOn: Binding(
                get: { state.isSnappingSuppressed },
                set: { state.setSnappingSuppressed($0) }
            ))
            .toggleStyle(.checkbox)
            .accessibilityIdentifier("inspector.snapping.suppress")
        }
    }
}
