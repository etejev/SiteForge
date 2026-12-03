import XCTest
@testable import SiteForge

/// Lane C2 (Phase C, S1 steps 2–3, 6, 7, 11, 13): the pure Navigator outline model.
@MainActor
final class NavigatorOutlineTests: XCTestCase {
    private struct FlowFixture {
        let page: DocumentPage
        /// Already in Layers order (paint order follows the tree).
        let targets: [SelectionTargetSnapshot]
        let rootID: NodeID
        let headerID: NodeID
        let linkID: NodeID
        let sectionID: NodeID
        let textID: NodeID
        let footerID: NodeID
    }

    private func property(_ key: String, _ value: PropertyValue) -> NodeProperty {
        NodeProperty(key: PropertyKey(rawValue: key), value: value)
    }

    private func target(_ id: NodeID, page pageID: PageID, name: String, kind: NodeKind, parent: NodeID?,
                        order: Int, root: Bool = false, visible: Bool = true) -> SelectionTargetSnapshot {
        SelectionTargetSnapshot(
            id: id, pageID: pageID, parentID: parent, name: name, kind: kind,
            frame: WorldRect(origin: .init(x: 0, y: Double(order) * 10), size: .init(width: 100, height: 10)),
            clipRect: nil, paintOrder: order, isVisible: visible, isLocked: false, isAvailable: true,
            participatesInCanvasTraversal: !root, isStructuralRoot: root
        )
    }

    /// Root ▸ Header (▸ Home link) · Section (▸ Text) · Footer. Selection parents follow
    /// production: the structural root's children have no selection parent, and the
    /// unrendered root paints last.
    private func flowFixture() -> FlowFixture {
        let pageID = PageID()
        let rootID = NodeID(), headerID = NodeID(), linkID = NodeID()
        let sectionID = NodeID(), textID = NodeID(), footerID = NodeID()
        let nodes: [DocumentNode] = [
            DocumentNode(id: rootID, kind: .frame, name: "Root", parent: .page(pageID),
                         childIDs: [headerID, sectionID, footerID]),
            DocumentNode(id: headerID, kind: .frame, name: "Header", parent: .node(rootID), childIDs: [linkID],
                         properties: [property(CanonicalPageFlow.roleKey, .string("header"))]),
            DocumentNode(id: linkID, kind: .link, name: "Home", parent: .node(headerID),
                         properties: [property(CanonicalPageFlow.memberKey, .boolean(true))]),
            DocumentNode(id: sectionID, kind: .section, name: "Section", parent: .node(rootID), childIDs: [textID],
                         properties: [property(CanonicalPageFlow.roleKey, .string("body"))]),
            DocumentNode(id: textID, kind: .text, name: "Text", parent: .node(sectionID)),
            DocumentNode(id: footerID, kind: .frame, name: "Footer", parent: .node(rootID),
                         properties: [property(CanonicalPageFlow.roleKey, .string("footer"))])
        ]
        let page = DocumentPage(id: pageID, name: "Home", role: .home, rootNodeIDs: [rootID], nodes: nodes)
        let targets: [SelectionTargetSnapshot] = [
            target(headerID, page: pageID, name: "Header", kind: .frame, parent: nil, order: 0),
            target(linkID, page: pageID, name: "Home", kind: .link, parent: headerID, order: 1),
            target(sectionID, page: pageID, name: "Section", kind: .section, parent: nil, order: 2),
            target(textID, page: pageID, name: "Text", kind: .text, parent: sectionID, order: 3),
            target(footerID, page: pageID, name: "Footer", kind: .frame, parent: nil, order: 4),
            target(rootID, page: pageID, name: "Root", kind: .frame, parent: nil, order: 5, root: true)
        ]
        return FlowFixture(page: page, targets: targets, rootID: rootID, headerID: headerID, linkID: linkID,
                           sectionID: sectionID, textID: textID, footerID: footerID)
    }

    // MARK: Index

    func testAllExpandedOutlineKeepsLayersOrderWithDepthsBandsAndBadges() {
        let fixture = flowFixture()
        let ordered = NavigatorOutlineIndex.layerOrder(Array(fixture.targets.reversed()), activePageID: fixture.page.id)
        XCTAssertEqual(ordered.map(\.id), fixture.targets.map(\.id))
        let index = NavigatorOutlineIndex.build(targets: ordered, page: fixture.page)
        // UI tests rely on the all-expanded order being today's flat Layers order.
        XCTAssertEqual(index.rows.map(\.id), ordered.map(\.id))
        XCTAssertEqual(index.rows.map(\.depth), [0, 1, 0, 1, 0, 0])
        let bands: [NavigatorBand?] = [.header, .header, .body, .body, .footer, .structure]
        XCTAssertEqual(index.rows.map(\.band), bands)
        XCTAssertTrue(index.showsBands)
        XCTAssertEqual(index.pageID, fixture.page.id)
        XCTAssertEqual(index.row(fixture.headerID)?.badges, [.chrome(.header, .thisPageOnly)])
        XCTAssertEqual(index.row(fixture.footerID)?.badges, [.chrome(.footer, .thisPageOnly)])
        XCTAssertEqual(index.row(fixture.linkID)?.badges, [.managedBy(.header)])
        XCTAssertEqual(index.row(fixture.rootID)?.badges, [.pageStructure])
        XCTAssertEqual(index.row(fixture.sectionID)?.badges, [])
        XCTAssertEqual(index.row(fixture.headerID)?.symbol, "rectangle.topthird.inset.filled")
        XCTAssertEqual(index.row(fixture.footerID)?.symbol, "rectangle.bottomthird.inset.filled")
        XCTAssertEqual(index.row(fixture.sectionID)?.symbol, "rectangle.split.1x2")
        XCTAssertEqual(index.row(fixture.textID)?.symbol, "textformat")
        XCTAssertEqual(index.row(fixture.rootID)?.symbol, "rectangle.stack")
        XCTAssertEqual(index.row(fixture.headerID)?.childCount, 1)
        XCTAssertEqual(index.row(fixture.linkID)?.isNavigationLink, true)
        XCTAssertEqual(index.row(fixture.textID)?.outlineParentID, fixture.sectionID)
        XCTAssertEqual(NavigatorBadge.chrome(.header, .thisPageOnly).text, "This page only")
        XCTAssertEqual(NavigatorBadge.managedBy(.header).text, "Managed by Header")
        XCTAssertEqual(NavigatorBadge.instance("Card").text, "Instance of Card")
        XCTAssertEqual(NavigatorBadge.bound("Posts").text, "Bound: Posts")
        XCTAssertEqual(NavigatorBadge.hiddenHere.text, "Hidden here")
    }

    func testOutlineWithoutPageFlowHasNoBandsAndAncestorsAndPathsFollowParents() {
        let pageID = PageID()
        let frameID = NodeID(), stackID = NodeID(), textID = NodeID()
        let page = DocumentPage(id: pageID, name: "Page", rootNodeIDs: [frameID], nodes: [
            DocumentNode(id: frameID, kind: .frame, name: "Card", parent: .page(pageID), childIDs: [stackID]),
            DocumentNode(id: stackID, kind: .stack, name: "Stack", parent: .node(frameID), childIDs: [textID]),
            DocumentNode(id: textID, kind: .text, name: "Title", parent: .node(stackID))
        ])
        let index = NavigatorOutlineIndex.build(targets: [
            target(frameID, page: pageID, name: "Card", kind: .frame, parent: nil, order: 0),
            target(stackID, page: pageID, name: "Stack", kind: .stack, parent: frameID, order: 1),
            target(textID, page: pageID, name: "Title", kind: .text, parent: stackID, order: 2, visible: false)
        ], page: page)
        XCTAssertFalse(index.showsBands)
        XCTAssertEqual(index.rows.map(\.band), [nil, nil, nil] as [NavigatorBand?])
        XCTAssertEqual(index.rows.map(\.depth), [0, 1, 2])
        XCTAssertEqual(index.ancestors(of: textID), [stackID, frameID])
        XCTAssertEqual(index.parentPath(of: textID), "Card › Stack")
        XCTAssertEqual(index.parentPath(of: frameID), "Page")
        XCTAssertEqual(index.descendantIDs(of: frameID), [stackID, textID])
        XCTAssertEqual(index.firstChildID(of: frameID), stackID)
        XCTAssertNil(index.firstChildID(of: textID))
        XCTAssertEqual(index.row(textID)?.badges, [.hiddenHere])
        XCTAssertEqual(index.rowID(atCanonical: .container(frameID, index: 0)), stackID)
        XCTAssertEqual(index.rowID(atCanonical: .root(pageID, index: 0)), frameID)
        XCTAssertNil(index.rowID(atCanonical: .container(stackID, index: 1)))
        XCTAssertEqual(NavigatorOutlineIndex.dropParentID(for: .container(stackID, index: 1)), stackID)
        XCTAssertNil(NavigatorOutlineIndex.dropParentID(for: .root(pageID, index: 0)))
    }

    /// R6-F1 (lane F2): on a page that uses the shared site Header, the drag insertion
    /// marker indexes the canonical children (the spliced shared rows are skipped).
    func testDragInsertionMarkerSkipsSplicedSharedSiteChromeRows() {
        let fixture = flowFixture()
        let plain = NavigatorOutlineIndex.build(targets: fixture.targets, page: fixture.page)
        XCTAssertEqual(plain.rowID(atCanonical: .container(fixture.rootID, index: 0)), fixture.headerID)
        let shared = NavigatorOutlineIndex.build(targets: fixture.targets, page: fixture.page,
                                                 sharedChromeNodeIDs: [fixture.headerID, fixture.linkID])
        XCTAssertEqual(shared.rowID(atCanonical: .container(fixture.rootID, index: 0)), fixture.sectionID)
        XCTAssertEqual(shared.rowID(atCanonical: .container(fixture.rootID, index: 1)), fixture.footerID)
        XCTAssertNil(shared.rowID(atCanonical: .container(fixture.rootID, index: 2)))
        // Inside the shared subtree nothing is skipped.
        XCTAssertEqual(shared.rowID(atCanonical: .container(fixture.headerID, index: 0)), fixture.linkID)
        XCTAssertEqual(shared.rows.map(\.id), plain.rows.map(\.id), "rows are unchanged")
    }

    func testComponentInstanceAndCollectionBindingBadgesNameTheirSource() {
        let pageID = PageID(), definitionID = PageID()
        let instanceID = NodeID(), boundID = NodeID()
        let page = DocumentPage(id: pageID, name: "Post", rootNodeIDs: [instanceID, boundID], nodes: [
            DocumentNode(id: instanceID, kind: .component, name: "Card", parent: .page(pageID), properties: [
                property(CanonicalComponentReference.key, .string(definitionID.description))
            ]),
            DocumentNode(id: boundID, kind: .text, name: "Title", parent: .page(pageID))
        ])
        let index = NavigatorOutlineIndex.build(targets: [
            target(instanceID, page: pageID, name: "Card", kind: .component, parent: nil, order: 0),
            target(boundID, page: pageID, name: "Title", kind: .text, parent: nil, order: 1)
        ], page: page, componentNames: [definitionID: "Product Card"], boundCollections: [boundID: "Posts"])
        XCTAssertEqual(index.row(instanceID)?.badges, [.instance("Product Card")])
        XCTAssertEqual(index.row(instanceID)?.symbol, "square.on.square.dashed")
        XCTAssertEqual(index.row(boundID)?.badges, [.bound("Posts")])
    }

    func testOrphanedParentCycleStillListsEveryTarget() {
        let pageID = PageID(), a = NodeID(), b = NodeID()
        let index = NavigatorOutlineIndex.build(targets: [
            target(a, page: pageID, name: "A", kind: .frame, parent: b, order: 0),
            target(b, page: pageID, name: "B", kind: .frame, parent: a, order: 1)
        ], page: nil)
        XCTAssertEqual(Set(index.rows.map(\.id)), [a, b])
        XCTAssertEqual(index.rows.count, 2)
        XCTAssertEqual(index.pageID, pageID)
    }

    func testTenThousandNodeOutlineBuildsAndProjectsInLinearTime() {
        let pageID = PageID()
        var nodes: [DocumentNode] = []
        var targets: [SelectionTargetSnapshot] = []
        let rootID = NodeID()
        var rootChildren: [NodeID] = []
        nodes.reserveCapacity(10_001)
        targets.reserveCapacity(10_001)
        var order = 0
        for _ in 0..<100 {
            let containerID = NodeID()
            rootChildren.append(containerID)
            var children: [NodeID] = []
            targets.append(target(containerID, page: pageID, name: "Stack", kind: .stack, parent: nil, order: order))
            order += 1
            for _ in 0..<99 {
                let childID = NodeID()
                children.append(childID)
                nodes.append(DocumentNode(id: childID, kind: .text, name: "Text", parent: .node(containerID)))
                targets.append(target(childID, page: pageID, name: "Text", kind: .text, parent: containerID, order: order))
                order += 1
            }
            nodes.append(DocumentNode(id: containerID, kind: .stack, name: "Stack", parent: .node(rootID), childIDs: children))
        }
        nodes.append(DocumentNode(id: rootID, kind: .frame, name: "Root", parent: .page(pageID), childIDs: rootChildren))
        targets.append(target(rootID, page: pageID, name: "Root", kind: .frame, parent: nil, order: order, root: true))
        let page = DocumentPage(id: pageID, name: "Big", rootNodeIDs: [rootID], nodes: nodes)
        let started = Date()
        let index = NavigatorOutlineIndex.build(targets: targets, page: page)
        let items = index.visibleItems(isExpanded: { _ in true }, isBandExpanded: { _ in true })
        let collapsed = index.visibleItems(isExpanded: { _ in false }, isBandExpanded: { _ in true })
        let elapsed = Date().timeIntervalSince(started)
        XCTAssertEqual(index.rows.count, 10_001)
        XCTAssertEqual(items.count, 10_001)
        XCTAssertEqual(collapsed.count, 101)
        XCTAssertEqual(index.rows.map(\.id), targets.map(\.id))
        // Generous for unoptimized CI builds; an O(n²) build takes far longer.
        XCTAssertLessThan(elapsed, 3.0)
    }

    // MARK: Visible rows and disclosure

    func testVisibleItemsAddVirtualBodyBandAndHideCollapsedSubtrees() {
        let fixture = flowFixture()
        let index = NavigatorOutlineIndex.build(targets: fixture.targets, page: fixture.page)
        let all = index.visibleItems(isExpanded: { _ in true }, isBandExpanded: { _ in true })
        XCTAssertEqual(all.map(\.id), [
            fixture.headerID.description, fixture.linkID.description, "band.body",
            fixture.sectionID.description, fixture.textID.description,
            fixture.footerID.description, fixture.rootID.description
        ])
        XCTAssertEqual(all[2], .band(.body, segment: 0, memberCount: 1, isExpanded: true))
        let sectionCollapsed = index.visibleItems(isExpanded: { $0.id != fixture.sectionID }, isBandExpanded: { _ in true })
        XCTAssertFalse(sectionCollapsed.map(\.id).contains(fixture.textID.description))
        XCTAssertTrue(sectionCollapsed.map(\.id).contains(fixture.footerID.description))
        let bodyCollapsed = index.visibleItems(isExpanded: { _ in true }, isBandExpanded: { $0 != .body })
        XCTAssertEqual(bodyCollapsed.map(\.id), [
            fixture.headerID.description, fixture.linkID.description, "band.body",
            fixture.footerID.description, fixture.rootID.description
        ])
        XCTAssertEqual(bodyCollapsed[2], .band(.body, segment: 0, memberCount: 1, isExpanded: false))
        XCTAssertEqual(NavigatorBand.body.title, "Body")
        XCTAssertTrue(NavigatorBand.positioned.isVirtual)
        XCTAssertFalse(NavigatorBand.header.isVirtual)
    }

    func testDisclosureCollapseRevealAndRecursiveToggleStayEditorOnly() throws {
        let fixture = flowFixture()
        let index = NavigatorOutlineIndex.build(targets: fixture.targets, page: fixture.page)
        let pageID = fixture.page.id
        let section = try XCTUnwrap(index.row(fixture.sectionID))
        let header = try XCTUnwrap(index.row(fixture.headerID))
        let text = try XCTUnwrap(index.row(fixture.textID))
        var state = NavigatorDisclosureState()
        XCTAssertTrue(state.isExpanded(section, on: pageID, surface: .layers))
        XCTAssertFalse(state.isExpanded(text, on: pageID, surface: .layers), "Leaves never expand")
        state.toggle(section, recursive: false, in: index, surface: .layers)
        XCTAssertFalse(state.isExpanded(section, on: pageID, surface: .layers))
        state.toggleBand(.body, on: pageID)
        XCTAssertTrue(state.isBandCollapsed(.body, on: pageID))
        state.reveal(fixture.textID, in: index)
        XCTAssertTrue(state.isExpanded(section, on: pageID, surface: .layers))
        XCTAssertFalse(state.isBandCollapsed(.body, on: pageID))
        XCTAssertEqual(state, NavigatorDisclosureState(), "Reveal returns to the default, nothing left behind")
        state.setAll(expanded: false, in: index, surface: .layers)
        XCTAssertFalse(state.isExpanded(header, on: pageID, surface: .layers))
        XCTAssertFalse(state.isExpanded(section, on: pageID, surface: .layers))
        state.toggle(header, recursive: true, in: index, surface: .layers)
        XCTAssertTrue(state.isExpanded(header, on: pageID, surface: .layers))
        XCTAssertFalse(state.isExpanded(section, on: pageID, surface: .layers))
        state.toggleGroup("group.pages")
        XCTAssertTrue(state.isGroupCollapsed("group.pages"))
        state.toggleCategory("Forms")
        XCTAssertTrue(state.isCategoryCollapsed("Forms"))
        state.togglePage(pageID)
        XCTAssertTrue(state.isPageCollapsed(pageID))
        XCTAssertTrue(state.isExpanded(section, on: nil, surface: .layers), "No page means nothing is remembered")
    }

    func testPagesSurfaceShowsTopLevelUntilExpandedWithoutCollapsingLayers() throws {
        let fixture = flowFixture()
        let index = NavigatorOutlineIndex.build(targets: fixture.targets, page: fixture.page)
        let pageID = fixture.page.id
        let section = try XCTUnwrap(index.row(fixture.sectionID))
        var state = NavigatorDisclosureState()
        XCTAssertFalse(state.isExpanded(section, on: pageID, surface: .pages))
        XCTAssertTrue(state.isExpanded(section, on: pageID, surface: .layers))
        let compact = index.visibleItems(isExpanded: { state.isExpanded($0, on: pageID, surface: .pages) },
                                         isBandExpanded: { _ in true })
        XCTAssertEqual(compact.map(\.id), [
            fixture.headerID.description, "band.body", fixture.sectionID.description,
            fixture.footerID.description, fixture.rootID.description
        ])
        state.toggle(section, recursive: false, in: index, surface: .pages)
        XCTAssertTrue(state.isExpanded(section, on: pageID, surface: .pages))
        state.toggle(section, recursive: false, in: index, surface: .pages)
        XCTAssertFalse(state.isExpanded(section, on: pageID, surface: .pages))
        XCTAssertTrue(state.isExpanded(section, on: pageID, surface: .layers))
        XCTAssertEqual(state, NavigatorDisclosureState())
    }

    // MARK: Persistence and store

    func testDisclosurePersistsPerDocumentInUserDefaultsAndDropsDamagedRecords() throws {
        let suite = "SiteForge.NavigatorOutlineTests." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let documentID = DocumentID(), otherID = DocumentID()
        let pageID = PageID(), nodeID = NodeID()
        let store = NavigatorOutlineStore(defaults: defaults)
        store.update(documentID) { state in
            state.collapsedNodes[pageID] = [nodeID]
            state.toggleGroup("site")
        }
        let reopened = NavigatorOutlineStore(defaults: defaults)
        XCTAssertEqual(reopened.disclosure(for: documentID).collapsedNodes[pageID], [nodeID])
        XCTAssertTrue(reopened.disclosure(for: documentID).isGroupCollapsed("site"))
        XCTAssertEqual(reopened.disclosure(for: otherID), NavigatorDisclosureState())
        XCTAssertEqual(NavigatorDisclosurePersistence.key(for: documentID),
                       "SiteForge.navigatorDisclosure.v1." + documentID.description)
        store.update(documentID) { $0 = NavigatorDisclosureState() }
        XCTAssertNil(defaults.data(forKey: NavigatorDisclosurePersistence.key(for: documentID)),
                     "The default state removes the record")
        defaults.set(Data("not json".utf8), forKey: NavigatorDisclosurePersistence.key(for: documentID))
        XCTAssertEqual(NavigatorOutlineStore(defaults: defaults).disclosure(for: documentID), NavigatorDisclosureState())
        let scratch = NavigatorOutlineStore(defaults: defaults, persists: false)
        scratch.update(otherID) { $0.toggleCategory("Forms") }
        XCTAssertTrue(scratch.disclosure(for: otherID).isCategoryCollapsed("Forms"))
        XCTAssertNil(defaults.data(forKey: NavigatorDisclosurePersistence.key(for: otherID)))
    }

    func testStoreProjectsLayerTargetsOncePerSceneIncludingRescopedScenes() throws {
        let fixture = flowFixture()
        let otherPage = PageID()
        let foreign = target(NodeID(), page: otherPage, name: "Elsewhere", kind: .frame, parent: nil, order: 0)
        let identity = CanvasRenderRequestIdentity(documentID: DocumentID(), revision: 1, sceneID: CanvasViewportSceneID(),
                                                   sceneGeneration: 1, viewportGeneration: 1, scale: try CanvasPixelRatio(2))
        let sceneTargets = Array(fixture.targets.reversed()) + [foreign]
        let scene = SelectionSceneSnapshot(identity: identity, activePageID: fixture.page.id,
                                           activeContainerID: nil, targets: sceneTargets)
        let rescoped = SelectionSceneSnapshot(identity: identity, activePageID: fixture.page.id,
                                              activeContainerID: fixture.sectionID, targets: sceneTargets)
        let store = NavigatorOutlineStore(persists: false)
        let first = store.layerTargets(for: scene)
        XCTAssertEqual(first.map(\.id), fixture.targets.map(\.id))
        XCTAssertEqual(store.layerTargets(for: rescoped), first)
        XCTAssertEqual(first, NavigatorOutlineIndex.layerOrder(sceneTargets, activePageID: fixture.page.id))
        let document = ProjectCreation.blank()
        let index = store.index(targets: first, page: fixture.page, document: document)
        XCTAssertEqual(store.index(targets: first, page: fixture.page, document: document), index)
        XCTAssertEqual(index.rows.map(\.id), fixture.targets.map(\.id))
    }

    // MARK: Pages grouping

    func testPageGroupingPinsHomeFoldsRoutePrefixesAndSeparatesTemplatesAndUtility() {
        let about = DocumentPage(name: "About", route: PageRoute(rawValue: "/about"))
        let blog = DocumentPage(name: "Blog", route: PageRoute(rawValue: "/blog"))
        let home = DocumentPage(name: "Home", route: PageRoute(rawValue: "/"), role: .home)
        let archive = DocumentPage(name: "Archive", route: PageRoute(rawValue: "/blog/archive"))
        let post = DocumentPage(name: "Post", route: PageRoute(rawValue: "/posts/template"))
        let missing = DocumentPage(name: "Not Found", route: PageRoute(rawValue: "/404"), role: .notFound)
        let groups = NavigatorPageGrouping.groups(pages: [about, blog, home, archive, post, missing],
                                                  templatePageIDs: [post.id])
        XCTAssertEqual(groups.map(\.kind), [.pages, .templates, .utility])
        XCTAssertEqual(groups[0].items, [
            .page(home.id), .page(about.id),
            .folder(NavigatorRouteFolder(segment: "blog", pageIDs: [blog.id, archive.id]))
        ])
        XCTAssertEqual(groups[0].pageCount, 4)
        XCTAssertEqual(groups[1].items, [.page(post.id)])
        XCTAssertEqual(groups[2].items, [.page(missing.id)])
        XCTAssertEqual(NavigatorPageGrouping.orderedPageIDs(groups),
                       [home.id, about.id, blog.id, archive.id, post.id, missing.id])
        XCTAssertEqual(groups[0].items.last?.id, "folder.route:/blog")
        XCTAssertEqual(NavigatorRouteFolder(segment: "blog", pageIDs: []).accessibilityIdentifier, "navigator.pages.folder.blog")
        XCTAssertEqual(NavigatorPageGroupKind.templates.accessibilityIdentifier, "navigator.pages.group.templates")
        XCTAssertEqual(NavigatorPageGroupKind.utility.title, "Utility")
        let flat = NavigatorPageGrouping.groups(pages: [about, blog, archive], templatePageIDs: [], usesRouteFolders: false)
        XCTAssertEqual(flat.map(\.kind), [.pages])
        XCTAssertEqual(flat[0].items, [.page(about.id), .page(blog.id), .page(archive.id)])
        XCTAssertNil(NavigatorPageGrouping.routeFolderKey(PageRoute(rawValue: "/")))
        XCTAssertEqual(NavigatorPageGrouping.routeFolderKey(PageRoute(rawValue: "/blog/archive")), "blog")
        XCTAssertTrue(NavigatorPageGrouping.groups(pages: [], templatePageIDs: []).isEmpty)
    }

    func testPageAndLayerIconsCoverEveryRoleAndKind() {
        XCTAssertEqual(NavigatorPageIcon.symbol(for: .home), "house")
        XCTAssertEqual(NavigatorPageIcon.symbol(for: .notFound), "exclamationmark.triangle")
        XCTAssertEqual(NavigatorPageIcon.symbol(for: .standard), "doc")
        XCTAssertEqual(NavigatorPageIcon.symbol(for: .standard, isCollectionTemplate: true), "doc.on.doc")
        for kind in NodeKind.allCases {
            XCTAssertFalse(NavigatorLayerIcon.symbol(kind: kind, role: nil, isStructuralRoot: false).isEmpty)
        }
        XCTAssertEqual(NavigatorLayerIcon.symbol(kind: .section, role: .header, isStructuralRoot: false),
                       "rectangle.topthird.inset.filled")
    }
}
