import XCTest
@testable import SiteForge

/// ADR-0165 / OD-165 (lane C3a, 2026-12-01): the shared site header and
/// footer — model and validation, schema 28, projection, static output and
/// the mode-change commands. SOURCE ONLY, UNRUN on the Windows PC.
@MainActor
final class SiteChromeTests: XCTestCase {
    private struct SiteChromeFixture {
        let session: DocumentSession
        let home: PageID
        let about: PageID
        let notFound: PageID
        let header: NodeID
        let footer: NodeID
    }

    // MARK: Fixtures

    /// Home owns a Header and a Footer inserted with the real templates (as
    /// InsertionModelTests.connectedPageSession does); About and Not Found are blank.
    private func siteChromePages() throws -> SiteChromeFixture {
        var document = ProjectCreation.blank()
        document.pages.insert(DocumentPage.minimum(name: "About", route: "/about", role: .standard, provenance: .authored), at: 1)
        let session = DocumentSession(document: document)
        let home = session.document.pages[0].id
        let footer = try insertSiteChromeSection(.footer, pageID: home, session: session)
        let header = try insertSiteChromeSection(.header, pageID: home, session: session)
        let about = session.document.pages[1].id
        let notFound = try XCTUnwrap(session.document.pages.first { $0.role == .notFound }).id
        try session.document.validate()
        return SiteChromeFixture(session: session, home: home, about: about, notFound: notFound, header: header, footer: footer)
    }

    /// Home's Header and Footer become the site's; About and Not Found use them.
    private func sharedSiteChrome() throws -> SiteChromeFixture {
        let fixture = try siteChromePages()
        let registry = SiteChromeCommandRegistry()
        for role in [PageFlowRole.header, PageFlowRole.footer] {
            let prepared = try registry.prepare(.makeSite(role, from: fixture.home, apply: [fixture.about, fixture.notFound], replace: false),
                                                document: fixture.session.document)
            try fixture.session.execute(prepared.command)
        }
        return fixture
    }

    private func insertSiteChromeSection(_ template: AuthoringElementTemplate, pageID: PageID,
                                         session: DocumentSession) throws -> NodeID {
        let document = session.document
        let page = try sitePage(pageID, in: document)
        let root = try XCTUnwrap(page.nodes.first { $0.id == page.rootNodeIDs[0] })
        let nodeID = NodeID()
        let identity = InsertionOperationIdentity(documentID: document.id, pageID: page.id,
                                                  revision: document.revision, generation: 1)
        let geometry = InsertionGeometry(origin: WorldPoint(x: 300, y: 400), size: template.size)
        let command = AuthoringInsertionCommand.container(ContainerInsertionCommand(kind: .section, identity: identity,
            nodeID: nodeID, parentID: root.id, index: root.childIDs.count, geometry: geometry, provenance: .menu))
        let context = InsertionValidationContext(activePageID: page.id, activeRoute: page.route, operationGeneration: 1,
                                                 availableNodeIDs: Set(page.nodes.map(\.id)))
        let prepared = try InsertionCommandRegistry().prepare(command, in: document, context: context, template: template)
        try session.execute(prepared.documentCommand)
        return nodeID
    }

    private func sitePage(_ id: PageID, in document: CanonicalDocument) throws -> DocumentPage {
        try XCTUnwrap(document.pages.first { $0.id == id })
    }

    private func siteChromeLink(_ target: CanonicalLinkTarget, name: String, parent: NodeID) -> DocumentNode {
        let properties: [NodeProperty] = target.properties.map { NodeProperty(key: PropertyKey(rawValue: $0.0), value: $0.1) }
        return DocumentNode(kind: .link, name: name, parent: .node(parent), properties: properties)
    }

    /// The same project where every Site page holds its own deterministic copy
    /// (S4 §5: the identity source the projection uses), without the graph.
    private func independentDeterministicCopies(of document: CanonicalDocument) throws -> CanonicalDocument {
        let graph = try XCTUnwrap(CanonicalSiteChrome.graph(in: document))
        var result = document
        for index in result.pages.indices where result.pages[index].role.isWebsiteRoute {
            var page = result.pages[index]
            let roles = CanonicalSiteChrome.roles.filter { CanonicalSiteChrome.usesSite($0, page: page) }
            guard !roles.isEmpty else { continue }
            let rootID = page.rootNodeIDs[0]
            let rootIndex = try XCTUnwrap(page.nodes.firstIndex { $0.id == rootID })
            var sources: [NodeID] = []
            for role in roles { sources.append(try XCTUnwrap(CanonicalSiteChrome.ownNode(role, in: graph))) }
            let included = Set(sources.flatMap { CanonicalSiteChrome.subtreeIDs($0, in: graph) })
            let clone = try CanonicalPageGraphClone.prepare(page: graph, included: included, destinationPageID: page.id,
                destinationParent: rootID, preservePageLinks: true, identity: .deterministic(namespace: page.id.rawValue))
            page.nodes[rootIndex].properties.removeAll(where: CanonicalSiteChrome.ownsProperty)
            for (role, source) in zip(roles, sources) {
                let copy = try XCTUnwrap(clone.nodeIDs[source])
                if role == .header { page.nodes[rootIndex].childIDs.insert(copy, at: 0) }
                else { page.nodes[rootIndex].childIDs.append(copy) }
            }
            page.nodes += clone.nodes
            result.pages[index] = page
        }
        result.pages.removeAll { $0.role == .siteChrome }
        try result.validate()
        return result
    }

    private func siteChromeAnchorTag(containing marker: String, in html: String) -> String? {
        guard let range = html.range(of: marker),
              let start = html[..<range.lowerBound].range(of: "<a ", options: .backwards),
              let end = html[range.upperBound...].range(of: ">") else { return nil }
        return String(html[start.lowerBound..<end.upperBound])
    }

    // MARK: Model

    func testPageRoleHelpersKeepTheSiteChromeGraphOutOfWebsitePages() {
        XCTAssertEqual([PageRole.home, .notFound, .standard, .componentDefinition, .siteChrome].map(\.isWebsiteRoute),
                       [true, true, true, false, false])
        XCTAssertEqual([PageRole.home, .notFound, .standard, .componentDefinition, .siteChrome].map(\.allowsPageFlow),
                       [true, true, true, false, true])
        XCTAssertEqual(PageRole.siteChrome.rawValue, "siteChrome")
    }

    func testSiteChromeModeDerivationUsageAndSummary() throws {
        let before = try siteChromePages()
        let plain = before.session.document
        XCTAssertEqual(CanonicalSiteChrome.mode(.header, page: try sitePage(before.home, in: plain), document: plain),
                       .thisPageOnly(before.header))
        XCTAssertEqual(CanonicalSiteChrome.mode(.header, page: try sitePage(before.about, in: plain), document: plain), .none)
        XCTAssertNil(CanonicalSiteChrome.graph(in: plain))
        XCTAssertTrue(CanonicalSiteChrome.usage(plain).isEmpty)

        let fixture = try sharedSiteChrome()
        let document = fixture.session.document
        for id in [fixture.home, fixture.about, fixture.notFound] {
            let page = try sitePage(id, in: document)
            XCTAssertEqual(CanonicalSiteChrome.mode(.header, page: page, document: document), .site)
            XCTAssertEqual(CanonicalSiteChrome.mode(.footer, page: page, document: document), .site)
        }
        XCTAssertEqual(CanonicalSiteChrome.usage(document)[.header], [fixture.home, fixture.about, fixture.notFound])
        let graph = try XCTUnwrap(CanonicalSiteChrome.graph(in: document))
        XCTAssertEqual(graph.role, .siteChrome)
        XCTAssertEqual(graph.route.rawValue, "")
        XCTAssertFalse(document.websitePages.contains { $0.id == graph.id })
        XCTAssertEqual(CanonicalSiteChrome.siteRoot(.header, in: document)?.id, fixture.header, "Promotion keeps identities")
        XCTAssertEqual(CanonicalSiteChrome.siteRoot(.footer, in: document)?.id, fixture.footer)
        let summary = SiteChromeSummary(document: document, page: try sitePage(fixture.about, in: document))
        XCTAssertEqual(summary.status(.header), "Shared site header — used on 3 of 3 pages")
        XCTAssertEqual(summary.accessibilityValue(.footer), "site footer; used on 3 pages")
    }

    func testValidationRejectsBrokenSiteChromeRules() throws {
        let fixture = try sharedSiteChrome()
        let valid = fixture.session.document
        XCTAssertNoThrow(try valid.validate())
        XCTAssertTrue(CanonicalSiteChrome.issues(valid).isEmpty)
        let graphIndex = try XCTUnwrap(valid.pages.firstIndex { $0.role == .siteChrome })
        let graphRootID = valid.pages[graphIndex].rootNodeIDs[0]
        let aboutIndex = try XCTUnwrap(valid.pages.firstIndex { $0.id == fixture.about })
        let aboutRootID = valid.pages[aboutIndex].rootNodeIDs[0]
        let aboutRootIndex = try XCTUnwrap(valid.pages[aboutIndex].nodes.firstIndex { $0.id == aboutRootID })

        var dangling = valid
        dangling.pages.remove(at: graphIndex)
        XCTAssertTrue(CanonicalSiteChrome.issues(dangling).contains { $0.code == .modeWithoutSite })
        XCTAssertThrowsError(try dangling.validate())

        var badValue = valid
        let keyIndex = try XCTUnwrap(badValue.pages[aboutIndex].nodes[aboutRootIndex].properties.firstIndex {
            $0.key.rawValue == CanonicalSiteChrome.headerKey
        })
        badValue.pages[aboutIndex].nodes[aboutRootIndex].properties[keyIndex].value = .string("shared")
        XCTAssertTrue(CanonicalSiteChrome.issues(badValue).contains { $0.code == .invalidMode })
        XCTAssertThrowsError(try badValue.validate())

        var twoGraphs = valid
        twoGraphs.pages.append(DocumentPage.minimum(name: "Second", route: "", role: .siteChrome, provenance: .authored))
        XCTAssertTrue(CanonicalSiteChrome.issues(twoGraphs).contains { $0.code == .duplicateGraph })
        XCTAssertThrowsError(try twoGraphs.validate())

        var stray = valid
        let strayNode = DocumentNode(kind: .text, name: "Stray", parent: .node(graphRootID))
        stray.pages[graphIndex].nodes.append(strayNode)
        let strayRootIndex = try XCTUnwrap(stray.pages[graphIndex].nodes.firstIndex { $0.id == graphRootID })
        stray.pages[graphIndex].nodes[strayRootIndex].childIDs.append(strayNode.id)
        XCTAssertTrue(CanonicalSiteChrome.issues(stray).contains { $0.code == .invalidGraph })

        var variable = valid
        let headerIndex = try XCTUnwrap(variable.pages[graphIndex].nodes.firstIndex { $0.id == fixture.header })
        variable.pages[graphIndex].nodes[headerIndex].properties.append(
            NodeProperty(key: PropertyKey(rawValue: CanonicalPageState.visibleWhenKey), value: .string("{}")))
        XCTAssertTrue(CanonicalSiteChrome.issues(variable).contains { $0.code == .pageVariable })
        XCTAssertThrowsError(try variable.validate())

        var linkIntoGraph = valid
        let graphID = valid.pages[graphIndex].id
        let link = siteChromeLink(.page(graphID), name: "Into the graph", parent: aboutRootID)
        linkIntoGraph.pages[aboutIndex].nodes.append(link)
        linkIntoGraph.pages[aboutIndex].nodes[aboutRootIndex].childIDs.append(link.id)
        XCTAssertTrue(CanonicalSiteChrome.issues(linkIntoGraph).contains { $0.code == .linkIntoGraph })
        XCTAssertThrowsError(try linkIntoGraph.validate())

        let session = DocumentSession(document: valid)
        try session.execute(SiteChromeCommandRegistry().prepare(.detach(.header, fixture.about), document: valid).command)
        var both = session.document
        let detachedRootIndex = try XCTUnwrap(both.pages[aboutIndex].nodes.firstIndex { $0.id == aboutRootID })
        both.pages[aboutIndex].nodes[detachedRootIndex].properties.append(try XCTUnwrap(CanonicalSiteChrome.siteModeProperty(.header)))
        XCTAssertTrue(CanonicalSiteChrome.issues(both).contains { $0.code == .modeWithOwnNode })
        XCTAssertThrowsError(try both.validate())
    }

    // MARK: Schema 28

    func testSchema28RoundTripsAndOlderSchemasRefuseSiteChrome() throws {
        // Schema 29 (wave E2, one shared bump) is current; site chrome needs 28.
        XCTAssertEqual(DocumentSerializer.currentSchemaVersion, 29)
        XCTAssertEqual(CanonicalSiteChrome.documentSchema, 28)
        XCTAssertEqual(DocumentMigrations.steps.first { $0.toSchema == 28 }, DocumentMigrationStep(fromSchema: 27, toSchema: 28,
            summary: "Adds the shared site header and footer (site chrome graph and per-page Site setting). Existing pages keep their own header and footer."))
        XCTAssertNoThrow(try DocumentMigrations.validateRegistry())

        let document = try sharedSiteChrome().session.document
        let encoded = try DocumentSerializer.encode(document)
        XCTAssertEqual(try DocumentSerializer.decode(encoded), document)
        var envelope = try XCTUnwrap(JSONSerialization.jsonObject(with: encoded) as? [String: Any])
        XCTAssertEqual(envelope["schemaVersion"] as? Int, 29)
        envelope["schemaVersion"] = 28
        XCTAssertEqual(try DocumentSerializer.decode(JSONSerialization.data(withJSONObject: envelope)), document,
                       "A schema-28 shared header/footer opens unchanged at 29")
        for older in [27, 26, 16] {
            envelope["schemaVersion"] = older
            XCTAssertThrowsError(try DocumentSerializer.decode(JSONSerialization.data(withJSONObject: envelope)), "\(older)") {
                XCTAssertEqual($0 as? DocumentSerializationError, .malformedInput)
            }
        }
        envelope["schemaVersion"] = 30
        XCTAssertThrowsError(try DocumentSerializer.decode(JSONSerialization.data(withJSONObject: envelope))) {
            XCTAssertEqual($0 as? DocumentSerializationError, .unsupportedSchema(30))
        }

        // A schema-27 project opens unchanged: the 27→28 step changes nothing (D2).
        let plain = try siteChromePages().session.document
        var plainEnvelope = try XCTUnwrap(JSONSerialization.jsonObject(with: DocumentSerializer.encode(plain)) as? [String: Any])
        plainEnvelope["schemaVersion"] = 27
        let legacy = try JSONSerialization.data(withJSONObject: plainEnvelope)
        XCTAssertEqual(try DocumentSerializer.decode(legacy), plain)
        let report = try DocumentMigrations.dryRun(legacy)
        XCTAssertEqual(report.steps.map(\.toSchema), [28, 29])
        XCTAssertEqual(report.conversions, [], "No box padding: nothing is converted")
        XCTAssertEqual(report.addedPageCount + report.addedNodeCount, 0)
        XCTAssertEqual(report.sourcePageCount, report.migratedPageCount)
    }

    // MARK: Projection

    func testProjectionIsTheIdentityForPagesThatDoNotUseTheSiteChrome() throws {
        let plain = try siteChromePages().session.document
        for page in plain.pages {
            XCTAssertEqual(SiteChromeProjection.composed(page, in: plain), page)
            XCTAssertEqual(try SiteChromeProjection.output(page, in: plain), page)
        }
        let fixture = try sharedSiteChrome()
        let session = fixture.session, registry = SiteChromeCommandRegistry()
        for role in [PageFlowRole.header, PageFlowRole.footer] {
            try session.execute(registry.prepare(.setNone(role, fixture.about), document: session.document).command)
        }
        let document = session.document
        let about = try sitePage(fixture.about, in: document)
        XCTAssertEqual(SiteChromeProjection.composed(about, in: document), about)
        XCTAssertEqual(try SiteChromeProjection.output(about, in: document), about)
        let graph = try XCTUnwrap(CanonicalSiteChrome.graph(in: document))
        XCTAssertEqual(SiteChromeProjection.composed(graph, in: document), graph)
    }

    func testComposedAndOutputPlaceHeaderFirstAndFooterLastWithCanonicalOrPerPageIdentities() throws {
        let fixture = try sharedSiteChrome()
        let document = fixture.session.document
        let graph = try XCTUnwrap(CanonicalSiteChrome.graph(in: document))
        var outputIDs: [Set<NodeID>] = []
        for id in [fixture.home, fixture.about, fixture.notFound] {
            let page = try sitePage(id, in: document)
            let composed = SiteChromeProjection.composed(page, in: document)
            let root = try XCTUnwrap(CanonicalSiteChrome.root(of: composed))
            XCTAssertEqual(root.childIDs.first, fixture.header)
            XCTAssertEqual(root.childIDs.last, fixture.footer)
            XCTAssertEqual(composed.nodes.first { $0.id == fixture.header }?.parent, .node(root.id))
            XCTAssertEqual(graph.nodes.first { $0.id == fixture.header }?.parent, .node(graph.rootNodeIDs[0]),
                           "Only the composed copy is reparented")
            XCTAssertNoThrow(try CanonicalPageFlow.validate(composed))

            let output = try SiteChromeProjection.output(page, in: document)
            XCTAssertEqual(output, try SiteChromeProjection.output(page, in: document), "Output is deterministic")
            let outputRoot = try XCTUnwrap(CanonicalSiteChrome.root(of: output))
            XCTAssertEqual(outputRoot.childIDs.first, SiteChromeProjection.outputNodeID(fixture.header, on: id))
            XCTAssertEqual(outputRoot.childIDs.last, SiteChromeProjection.outputNodeID(fixture.footer, on: id))
            XCTAssertFalse(outputRoot.properties.contains(where: CanonicalSiteChrome.ownsProperty))
            XCTAssertEqual(output.nodes.count, composed.nodes.count)
            XCTAssertNoThrow(try CanonicalPageFlow.validate(output))
            outputIDs.append(Set(output.nodes.map(\.id)).subtracting(page.nodes.map(\.id)))
        }
        let documentIDs = Set(document.pages.flatMap(\.nodes).map(\.id))
        for (index, ids) in outputIDs.enumerated() {
            XCTAssertFalse(ids.isEmpty)
            XCTAssertTrue(ids.isDisjoint(with: documentIDs), "Output identities never collide with canonical ones")
            for other in outputIDs[(index + 1)...] { XCTAssertTrue(ids.isDisjoint(with: other), "Per-page identities are disjoint") }
        }
    }

    // Review R3-F03 / R3-F12 (ADR-0165 D10): a deterministic clone (site chrome
    // output) keeps each interaction's identity, so the same input always gives
    // the same output; an editing (random) clone still renews it. Targets follow.
    func testDeterministicCloneKeepsInteractionIdentitiesAndRandomCloneRenewsThem() throws {
        let pageID = PageID(), rootID = NodeID(), buttonID = NodeID()
        let interaction = CanonicalInteraction(id: UUID(), trigger: .click,
                                               actions: [CanonicalInteraction.Action(kind: .hide, target: buttonID)])
        let text = try XCTUnwrap(CanonicalEventGraph.encode([interaction]))
        let button = DocumentNode(id: buttonID, kind: .button, name: "Menu", parent: .node(rootID),
            properties: [NodeProperty(key: PropertyKey(rawValue: CanonicalEventGraph.interactionsKey), value: .string(text))])
        let root = DocumentNode(id: rootID, kind: .frame, name: "Root", parent: .page(pageID), childIDs: [buttonID])
        let page = DocumentPage(id: pageID, name: "Home", route: .init(rawValue: "/"), role: .home,
                                rootNodeIDs: [rootID], nodes: [root, button])
        let destination = PageID(), namespace = UUID()
        func clonedInteractions(_ result: CanonicalPageGraphClone.Result) throws -> [CanonicalInteraction] {
            let mapped = try XCTUnwrap(result.nodeIDs[buttonID])
            let clone = try XCTUnwrap(result.nodes.first(where: { $0.id == mapped }))
            let property = try XCTUnwrap(clone.properties.first(where: { $0.key.rawValue == CanonicalEventGraph.interactionsKey }))
            guard case .string(let raw) = property.value else {
                XCTFail("The clone keeps its interactions")
                return []
            }
            return try CanonicalEventGraph.decode(raw)
        }
        let deterministic = try CanonicalPageGraphClone.prepare(page: page, destinationPageID: destination,
                                                                identity: .deterministic(namespace: namespace))
        let again = try CanonicalPageGraphClone.prepare(page: page, destinationPageID: destination,
                                                        identity: .deterministic(namespace: namespace))
        let first = try clonedInteractions(deterministic)
        XCTAssertEqual(first, try clonedInteractions(again), "The same input gives the same interactions")
        XCTAssertEqual(first.map(\.id), [interaction.id])
        XCTAssertEqual(first.first?.actions.first?.target, deterministic.nodeIDs[buttonID], "The target follows the clone")
        let random = try clonedInteractions(CanonicalPageGraphClone.prepare(page: page, destinationPageID: destination))
        XCTAssertEqual(random.count, 1)
        XCTAssertNotEqual(random.map(\.id), [interaction.id], "Editing copies get fresh interaction identities")
    }

    // MARK: Static output

    func testStaticBuildOfSitePagesEqualsIndependentDeterministicCopies() throws {
        let fixture = try sharedSiteChrome()
        let session = fixture.session
        let graph = try XCTUnwrap(CanonicalSiteChrome.graph(in: session.document))
        // The hamburger menu (and its script) is part of the comparison.
        let header = try XCTUnwrap(graph.nodes.first { $0.id == fixture.header })
        var hamburger = try XCTUnwrap(header.insertionProperty(CanonicalPageFlow.hamburgerKey))
        hamburger.value = .boolean(true)
        try session.execute(.setProperty(SetPropertyCommand(pageID: graph.id, nodeID: fixture.header,
            property: hamburger)))
        let document = session.document
        let shared = try MultiPageStaticBuildPlanner.plan(document: document)
        let copies = try MultiPageStaticBuildPlanner.plan(document: try independentDeterministicCopies(of: document))
        XCTAssertEqual(shared.files.map(\.path), copies.files.map(\.path))
        XCTAssertEqual(shared.files, copies.files)
        XCTAssertEqual(shared.binaryFiles, copies.binaryFiles)
        let notFoundPath = try MultiPageStaticBuildPlanner.outputPath(for: try sitePage(fixture.notFound, in: document))
        let notFoundFile = try XCTUnwrap(shared.files.first { $0.path == notFoundPath })
        XCTAssertTrue(notFoundFile.contents.contains("sf-node-\(SiteChromeProjection.outputNodeID(fixture.header, on: fixture.notFound))"),
                      "The 404 page writes the site header too (D6)")
    }

    func testEveryLanguageTreeWritesTheSharedHeaderLikeDeterministicCopies() throws {
        var document = try sharedSiteChrome().session.document
        let english = SiteLocale(code: "en", name: "English"), french = SiteLocale(code: "fr", name: "Français")
        document.localization = SiteLocalization(defaultLocaleID: english.id, locales: [english, french])
        try document.validate()
        let shared = try MultiPageStaticBuildPlanner.plan(document: document)
        XCTAssertTrue(shared.files.contains { $0.path.hasPrefix("fr/") })
        let copies = try MultiPageStaticBuildPlanner.plan(document: try independentDeterministicCopies(of: document))
        XCTAssertEqual(shared.files, copies.files)
    }

    func testSharedNavigationMarksTheCurrentPageOnEveryPage() throws {
        let fixture = try sharedSiteChrome()
        let document = fixture.session.document
        let graph = try XCTUnwrap(CanonicalSiteChrome.graph(in: document))
        let links = graph.nodes.filter { CanonicalPageFlow.isNavigationLink($0) }
        XCTAssertFalse(links.isEmpty)
        let plan = try MultiPageStaticBuildPlanner.plan(document: document)
        for pageID in [fixture.home, fixture.about] {
            let path = try MultiPageStaticBuildPlanner.outputPath(for: try sitePage(pageID, in: document))
            let html = try XCTUnwrap(plan.files.first { $0.path == path }).contents
            for link in links {
                let target = link.insertionStringProperty(CanonicalLinkTarget.namespace + "pageID")
                let outputID = SiteChromeProjection.outputNodeID(link.id, on: pageID)
                let tag = try XCTUnwrap(siteChromeAnchorTag(containing: "data-siteforge-nav-link=\"\(outputID)\"", in: html))
                XCTAssertEqual(tag.contains("aria-current=\"page\""), target == pageID.description, tag)
            }
        }
    }

    func testAPageThatDoesNotUseTheSiteChromeWritesByteIdenticalOutput() throws {
        let fixture = try sharedSiteChrome()
        let session = fixture.session, registry = SiteChromeCommandRegistry()
        for role in [PageFlowRole.header, PageFlowRole.footer] {
            try session.execute(registry.prepare(.detach(role, fixture.about), document: session.document).command)
        }
        let withSite = session.document
        var without = withSite
        without.pages.removeAll { $0.role == .siteChrome }
        for pageIndex in without.pages.indices {
            for nodeIndex in without.pages[pageIndex].nodes.indices {
                without.pages[pageIndex].nodes[nodeIndex].properties.removeAll(where: CanonicalSiteChrome.ownsProperty)
            }
        }
        try without.validate()
        let path = try MultiPageStaticBuildPlanner.outputPath(for: try sitePage(fixture.about, in: withSite))
        let lhs = try MultiPageStaticBuildPlanner.plan(document: withSite).files.first { $0.path == path }
        let rhs = try MultiPageStaticBuildPlanner.plan(document: without).files.first { $0.path == path }
        XCTAssertNotNil(lhs)
        XCTAssertEqual(lhs, rhs)
    }

    func testCheckWebsiteNoticeForSitePagesWhoseContentIsNotInSections() throws {
        let fixture = try sharedSiteChrome()
        let session = fixture.session
        XCTAssertTrue(SiteChromeOutputAudit.findings(session.document).isEmpty)
        XCTAssertTrue(SiteChromeOutputAudit.issueFindings(session.document).isEmpty)
        let about = try sitePage(fixture.about, in: session.document)
        let root = try XCTUnwrap(CanonicalSiteChrome.root(of: about))
        let link = siteChromeLink(.page(fixture.home), name: "Free link", parent: root.id)
        try session.execute(.insertNode(InsertNodeCommand(pageID: about.id, node: link, index: 0)))
        let findings = SiteChromeOutputAudit.findings(session.document)
        XCTAssertEqual(findings.map(\.code), ["site-chrome-free-layout"])
        XCTAssertEqual(findings.first?.severity, .warning)
        XCTAssertEqual(findings.first?.affectedNodeID, root.id)
    }

    // MARK: Commands

    func testMakeSiteHeaderIsOneUndoableTransactionThatKeepsIdentities() throws {
        let fixture = try siteChromePages()
        let session = fixture.session
        let original = session.document
        let prepared = try SiteChromeCommandRegistry().prepare(
            .makeSite(.header, from: fixture.home, apply: [fixture.about], replace: false), document: original)
        XCTAssertEqual(prepared.title, "Make Site Header")
        XCTAssertEqual(prepared.affectedPageIDs, [fixture.home, fixture.about])
        try session.execute(prepared.command)
        let shared = session.document
        XCTAssertEqual(CanonicalSiteChrome.siteRoot(.header, in: shared)?.id, fixture.header)
        XCTAssertNil(CanonicalSiteChrome.ownNode(.header, in: try sitePage(fixture.home, in: shared)))
        XCTAssertNotNil(CanonicalSiteChrome.ownNode(.footer, in: try sitePage(fixture.home, in: shared)), "The footer stays This page only")
        try session.undo()
        XCTAssertEqual(session.document.pages, original.pages)
        try session.redo()
        XCTAssertEqual(session.document.pages, shared.pages)
    }

    func testDetachMakesAnIndependentCopyThatMatchesTheSiteHeader() throws {
        let fixture = try sharedSiteChrome()
        let session = fixture.session, before = session.document
        try session.execute(SiteChromeCommandRegistry().prepare(.detach(.header, fixture.about), document: before).command)
        let document = session.document
        let about = try sitePage(fixture.about, in: document)
        let copy = try XCTUnwrap(CanonicalSiteChrome.ownNode(.header, in: about))
        XCTAssertNotEqual(copy, fixture.header)
        XCTAssertFalse(CanonicalSiteChrome.usesSite(.header, page: about))
        XCTAssertEqual(CanonicalSiteChrome.usage(document)[.header], [fixture.home, fixture.notFound])
        let graphID = try XCTUnwrap(CanonicalSiteChrome.graph(in: document)).id
        XCTAssertTrue(SiteChromeComparison.matches(copy, on: fixture.about, fixture.header, on: graphID, in: document))
        var renamed = document
        let pageIndex = try XCTUnwrap(renamed.pages.firstIndex { $0.id == fixture.about })
        let nodeIndex = try XCTUnwrap(renamed.pages[pageIndex].nodes.firstIndex { $0.id == copy })
        renamed.pages[pageIndex].nodes[nodeIndex].name = "Renamed header"
        XCTAssertFalse(SiteChromeComparison.matches(copy, on: fixture.about, fixture.header, on: graphID, in: renamed))
        try session.undo()
        XCTAssertEqual(session.document.pages, before.pages)
    }

    func testUseSiteHeaderIsRefusedWhileSomethingPointsIntoThePageCopy() throws {
        let fixture = try sharedSiteChrome()
        let session = fixture.session, registry = SiteChromeCommandRegistry()
        try session.execute(registry.prepare(.detach(.header, fixture.about), document: session.document).command)
        let about = try sitePage(fixture.about, in: session.document)
        let copy = try XCTUnwrap(CanonicalSiteChrome.ownNode(.header, in: about))
        let home = try sitePage(fixture.home, in: session.document)
        let homeRoot = try XCTUnwrap(CanonicalSiteChrome.root(of: home))
        let link = siteChromeLink(.section(pageID: about.id, nodeID: copy), name: "To About header", parent: homeRoot.id)
        try session.execute(.insertNode(InsertNodeCommand(pageID: home.id, node: link, index: homeRoot.childIDs.count)))
        let before = session.document
        XCTAssertThrowsError(try registry.prepare(.useSite(.header, fixture.about), document: before)) {
            XCTAssertEqual($0 as? SiteChromeEditError, .inboundReferences(.header, names: ["To About header"]))
        }
        XCTAssertEqual(session.document, before, "A refusal changes nothing")
        try session.execute(.removeNode(RemoveNodeCommand(pageID: home.id, nodeID: link.id)))
        try session.execute(registry.prepare(.useSite(.header, fixture.about), document: session.document).command)
        XCTAssertEqual(CanonicalSiteChrome.mode(.header, page: try sitePage(fixture.about, in: session.document),
                                                document: session.document), .site)
    }

    func testPromotingOverAnExistingSiteHeaderNeedsReplaceAndPagesFollow() throws {
        let fixture = try sharedSiteChrome()
        let session = fixture.session, registry = SiteChromeCommandRegistry()
        try session.execute(registry.prepare(.detach(.header, fixture.about), document: session.document).command)
        let copy = try XCTUnwrap(CanonicalSiteChrome.ownNode(.header, in: try sitePage(fixture.about, in: session.document)))
        XCTAssertThrowsError(try registry.prepare(.makeSite(.header, from: fixture.about, apply: [], replace: false),
                                                  document: session.document)) {
            XCTAssertEqual($0 as? SiteChromeEditError, .siteExists(.header, usedOn: 2))
        }
        try session.execute(registry.prepare(.makeSite(.header, from: fixture.about, apply: [], replace: true),
                                             document: session.document).command)
        XCTAssertEqual(CanonicalSiteChrome.siteRoot(.header, in: session.document)?.id, copy)
        XCTAssertEqual(CanonicalSiteChrome.usage(session.document)[.header], [fixture.home, fixture.about, fixture.notFound])
    }

    func testSetNoneAndRefusalsChangeNothingElse() throws {
        let fixture = try sharedSiteChrome()
        let session = fixture.session, registry = SiteChromeCommandRegistry()
        try session.execute(registry.prepare(.setNone(.header, fixture.about), document: session.document).command)
        XCTAssertEqual(CanonicalSiteChrome.mode(.header, page: try sitePage(fixture.about, in: session.document),
                                                document: session.document), .none)
        XCTAssertThrowsError(try registry.prepare(.setNone(.header, fixture.about), document: session.document)) {
            XCTAssertEqual($0 as? SiteChromeEditError, .alreadyNone(.header))
        }
        XCTAssertThrowsError(try registry.prepare(.makeSite(.footer, from: fixture.home, apply: [], replace: false),
                                                  document: session.document)) {
            XCTAssertEqual($0 as? SiteChromeEditError, .noOwnSection(.footer))
        }
        let graphID = try XCTUnwrap(CanonicalSiteChrome.graph(in: session.document)).id
        XCTAssertThrowsError(try registry.prepare(.useSite(.header, graphID), document: session.document)) {
            XCTAssertEqual($0 as? SiteChromeEditError, .notAWebsitePage)
        }
        XCTAssertThrowsError(try registry.prepare(.useSite(.body, fixture.about), document: session.document)) {
            XCTAssertEqual($0 as? SiteChromeEditError, .unsupportedRole)
        }
        XCTAssertThrowsError(try registry.prepare(.useSite(.header, fixture.about), document: session.document,
                                                  revision: session.document.revision + 1)) {
            XCTAssertEqual($0 as? SiteChromeEditError, .stale)
        }
    }

    func testRemoveSiteHeaderEverywhereOrKeepingCopiesIsOneTransaction() throws {
        for keepCopies in [false, true] {
            let fixture = try sharedSiteChrome()
            let session = fixture.session, before = session.document
            try session.execute(SiteChromeCommandRegistry().prepare(.removeSite(.header, keepCopies: keepCopies),
                                                                    document: before).command)
            let after = session.document
            XCTAssertNil(CanonicalSiteChrome.siteRoot(.header, in: after))
            XCTAssertNotNil(CanonicalSiteChrome.siteRoot(.footer, in: after), "The site footer stays")
            for id in [fixture.home, fixture.about, fixture.notFound] {
                let page = try sitePage(id, in: after)
                XCTAssertFalse(CanonicalSiteChrome.usesSite(.header, page: page))
                XCTAssertEqual(CanonicalSiteChrome.ownNode(.header, in: page) != nil, keepCopies)
            }
            try session.undo()
            XCTAssertEqual(session.document.pages, before.pages)
        }
    }

    func testRemovingBothSiteRolesRemovesTheSiteChromeGraph() throws {
        let fixture = try sharedSiteChrome()
        let session = fixture.session, registry = SiteChromeCommandRegistry()
        try session.execute(registry.prepare(.removeSite(.header, keepCopies: false), document: session.document).command)
        try session.execute(registry.prepare(.removeSite(.footer, keepCopies: false), document: session.document).command)
        XCTAssertNil(CanonicalSiteChrome.graph(in: session.document))
        XCTAssertThrowsError(try registry.prepare(.useSite(.header, fixture.about), document: session.document)) {
            XCTAssertEqual($0 as? SiteChromeEditError, .noSite(.header))
        }
    }

    func testNewPagesUseTheSiteHeaderAndFooterWhenTheSiteHasThem() throws {
        let plain = try siteChromePages().session.document
        let blank = try PageCommandRegistry().prepare(.create(name: "Contact", route: "/contact"),
            identity: PageEditIdentity(documentID: plain.id, revision: plain.revision, pageID: plain.pages[0].id),
            in: plain, isAvailable: true)
        guard case .insertPage(let insertion) = blank.command else { return XCTFail("Expected one page insertion") }
        XCTAssertFalse(insertion.page.nodes.flatMap(\.properties).contains(where: CanonicalSiteChrome.ownsProperty),
                       "Without a site header a new page stays blank, as before")

        let shared = try sharedSiteChrome().session.document
        let prepared = try PageCommandRegistry().prepare(.create(name: "Contact", route: "/contact"),
            identity: PageEditIdentity(documentID: shared.id, revision: shared.revision, pageID: shared.pages[0].id),
            in: shared, isAvailable: true)
        let session = DocumentSession(document: shared)
        try session.execute(prepared.command)
        let created = try sitePage(prepared.selectedPageID, in: session.document)
        XCTAssertEqual(CanonicalSiteChrome.mode(.header, page: created, document: session.document), .site)
        XCTAssertEqual(CanonicalSiteChrome.mode(.footer, page: created, document: session.document), .site)

        // R3-F05: the New Page "None" choice starts without the site header and footer.
        let bare = try PageCommandRegistry().prepare(.create(name: "Legal", route: "/legal", chrome: .none),
            identity: PageEditIdentity(documentID: session.document.id, revision: session.document.revision,
                                       pageID: session.document.pages[0].id),
            in: session.document, isAvailable: true)
        try session.execute(bare.command)
        let legal = try sitePage(bare.selectedPageID, in: session.document)
        XCTAssertEqual(CanonicalSiteChrome.mode(.header, page: legal, document: session.document), PageChromeMode.none)
        XCTAssertEqual(CanonicalSiteChrome.mode(.footer, page: legal, document: session.document), PageChromeMode.none)
        XCTAssertFalse(legal.nodes.flatMap(\.properties).contains(where: CanonicalSiteChrome.ownsProperty))
        XCTAssertEqual(NewPageChrome.allCases.map(\.title), ["Site", "None"])
    }

    func testCopyHeaderFooterSkipsTheSiteChromeGraphAndTreatsSiteRolesAsExisting() throws {
        let fixture = try sharedSiteChrome()
        let session = fixture.session
        try session.execute(SiteChromeCommandRegistry().prepare(.detach(.header, fixture.home), document: session.document).command)
        let document = session.document
        let graphID = try XCTUnwrap(CanonicalSiteChrome.graph(in: document)).id
        let targets = PageChromeCopyRegistry.targets(document: document, sourcePageID: fixture.home)
        XCTAssertFalse(targets.contains { $0.id == graphID })
        let about = try XCTUnwrap(targets.first { $0.id == fixture.about })
        XCTAssertEqual(about.existingRoles, [.header, .footer], "Add-missing never replaces a Site role")
    }
    // MARK: Lane C3b — editor routing, mode choices, sheets and hint (S4 steps 7-9)

    func testEditingGraphResolverRoutesSharedNodesToTheSiteChromeGraph() throws {
        let fixture = try sharedSiteChrome()
        let document = fixture.session.document
        let graphID = try XCTUnwrap(CanonicalSiteChrome.graph(in: document)).id
        let about = try sitePage(fixture.about, in: document)
        XCTAssertEqual(EditingGraphResolver.graphID(for: fixture.header, activePage: fixture.about, document: document), graphID)
        XCTAssertEqual(EditingGraphResolver.graphID(for: about.rootNodeIDs[0], activePage: fixture.about, document: document), fixture.about)
        XCTAssertNil(EditingGraphResolver.graphID(for: NodeID(), activePage: fixture.about, document: document))
        XCTAssertEqual(EditingGraphResolver.editableGraphIDs(activePage: fixture.about, document: document), [graphID])
        XCTAssertEqual(EditingGraphResolver.editableGraphIDs(activePage: graphID, document: document), [], "Edit Site Header needs no routing")
        let shared = EditingGraphResolver.sharedNodeIDs(on: about, in: document)
        XCTAssertTrue(shared.contains(fixture.header))
        XCTAssertTrue(shared.contains(fixture.footer))
        XCTAssertEqual(EditingGraphResolver.sharedRole(of: fixture.footer, on: about, in: document), .footer)
        let composed = SiteChromeProjection.composed(about, in: document)
        XCTAssertEqual(Set(composed.nodes.map(\.id)).subtracting(about.nodes.map(\.id)), shared,
                       "The resolver names exactly what the projection splices in")

        try fixture.session.execute(SiteChromeCommandRegistry().prepare(.detach(.header, fixture.about), document: document).command)
        let detached = fixture.session.document
        let aboutDetached = try sitePage(fixture.about, in: detached)
        XCTAssertNil(EditingGraphResolver.sharedRole(of: fixture.header, on: aboutDetached, in: detached))
        XCTAssertEqual(EditingGraphResolver.sharedRole(of: fixture.footer, on: aboutDetached, in: detached), .footer)

        let plain = try siteChromePages()
        XCTAssertEqual(EditingGraphResolver.editableGraphIDs(activePage: plain.home, document: plain.session.document), [])
    }

    func testValidationContextAcceptsTheActivePageAndEditableGraphsOnly() {
        let page = PageID(), graph = PageID(), other = PageID()
        let base = TransformValidationContext(activePageID: page, currentSceneID: CanvasViewportSceneID(), rendererGeneration: 1,
            selectedNodeIDs: [], availableNodeIDs: [], isLifecycleAvailable: true, lifecycleDisabledReason: nil)
        XCTAssertTrue(base.editableGraphIDs.isEmpty, "Existing memberwise inits keep today's single-page behavior")
        XCTAssertTrue(base.accepts(page))
        XCTAssertFalse(base.accepts(graph))
        let routed = TransformValidationContext(activePageID: page, currentSceneID: CanvasViewportSceneID(), rendererGeneration: 1,
            selectedNodeIDs: [], availableNodeIDs: [], isLifecycleAvailable: true, lifecycleDisabledReason: nil,
            editableGraphIDs: [graph])
        XCTAssertTrue(routed.accepts(page))
        XCTAssertTrue(routed.accepts(graph))
        XCTAssertFalse(routed.accepts(other))
    }

    func testInspectorFillOfASharedHeaderOnAPageChangesTheGraphInOneUndoableStep() throws {
        let fixture = try sharedSiteChrome()
        let session = fixture.session, before = session.document
        let graphID = try XCTUnwrap(CanonicalSiteChrome.graph(in: before)).id
        let sceneID = CanvasViewportSceneID()
        func context(_ graphs: Set<PageID>) -> TransformValidationContext {
            TransformValidationContext(activePageID: fixture.about, currentSceneID: sceneID, rendererGeneration: before.revision,
                selectedNodeIDs: [fixture.header], availableNodeIDs: [fixture.header], isLifecycleAvailable: true,
                lifecycleDisabledReason: nil, editableGraphIDs: graphs)
        }
        let command = DesignInspectorCommand(
            identity: .init(documentID: before.id, pageID: fixture.about, revision: before.revision,
                            sceneID: sceneID, rendererGeneration: before.revision),
            orderedNodeIDs: [fixture.header], edit: .fill(CanonicalSolidColor(red: 1, green: 0, blue: 0, alpha: 1)),
            provenance: .picker, cancelled: false)
        XCTAssertThrowsError(try DesignInspectorCommandRegistry().prepare(command, in: before, context: context([])),
                             "Without routing the page has no such object and nothing changes")
        let prepared = try DesignInspectorCommandRegistry().prepare(command, in: before,
            context: context(EditingGraphResolver.editableGraphIDs(activePage: fixture.about, document: before)))
        XCTAssertEqual(prepared.applicableNodeIDs, [fixture.header])
        try session.execute(prepared.documentCommand)
        let after = session.document
        XCTAssertEqual(after.pages.first { $0.id == fixture.about }, before.pages.first { $0.id == fixture.about },
                       "The page itself is unchanged")
        XCTAssertNotEqual(after.pages.first { $0.id == graphID }, before.pages.first { $0.id == graphID })
        let graphHeader = try XCTUnwrap(CanonicalSiteChrome.siteRoot(.header, in: after))
        let homeHeader = try XCTUnwrap(SiteChromeProjection.composed(try sitePage(fixture.home, in: after), in: after)
            .nodes.first { $0.id == fixture.header })
        XCTAssertEqual(homeHeader.properties, graphHeader.properties, "Every page using the site header shows the edit")
        try session.undo()
        XCTAssertEqual(session.document.pages, before.pages)
    }

    func testDraggingSharedSiteChromeObjectsOnAPageIsRefusedWithTheSiteHeaderReason() throws {
        let fixture = try sharedSiteChrome()
        let document = fixture.session.document
        let about = try sitePage(fixture.about, in: document)
        let root = about.rootNodeIDs[0]
        let sceneID = CanvasViewportSceneID()
        let context = DragDropValidationContext(activePageID: fixture.about, sceneID: sceneID, rendererGeneration: 1,
            availableNodeIDs: [root, fixture.header], isLifecycleAvailable: true, lifecycleDisabledReason: nil)
        func command(_ source: NodeID, _ destination: DragDestination) -> DragDropCommand {
            DragDropCommand(identity: .init(sessionID: DragSessionID(), documentID: document.id, pageID: fixture.about,
                revision: document.revision, sceneID: sceneID, rendererGeneration: 1),
                sourceNodeID: source, destination: destination, provenance: .pointer)
        }
        XCTAssertTrue(DragDropCommandRegistry.isSiteChromeNode(fixture.header, in: document))
        XCTAssertFalse(DragDropCommandRegistry.isSiteChromeNode(root, in: document))
        XCTAssertThrowsError(try DragDropCommandRegistry().prepare(command(fixture.header, .root(fixture.about, index: 0)),
                                                                   in: document, context: context)) {
            XCTAssertEqual($0 as? DragDropError, .sharedSiteChrome)
        }
        XCTAssertThrowsError(try DragDropCommandRegistry().prepare(command(root, .container(fixture.header, index: 0)),
                                                                   in: document, context: context)) {
            XCTAssertEqual($0 as? DragDropError, .sharedSiteChrome)
        }
        XCTAssertEqual(DragDropError.sharedSiteChrome.errorDescription,
                       "This is part of the site header or footer, which every page using it shares. Choose Edit Site Header to move or nest its objects. Nothing changed.")
    }

    func testHistoryFollowStaysOnAPageThatShowsTheSiteHeaderElseShowsTheFirstUser() throws {
        let fixture = try sharedSiteChrome()
        let session = fixture.session
        try session.execute(SiteChromeCommandRegistry().prepare(.detach(.header, fixture.about), document: session.document).command)
        try session.execute(SiteChromeCommandRegistry().prepare(.detach(.footer, fixture.about), document: session.document).command)
        let document = session.document
        let graphID = try XCTUnwrap(CanonicalSiteChrome.graph(in: document)).id
        XCTAssertEqual(EditingGraphResolver.historyFollowPageIDs([graphID], current: fixture.notFound, document: document),
                       [fixture.notFound])
        XCTAssertEqual(EditingGraphResolver.historyFollowPageIDs([graphID], current: fixture.about, document: document),
                       [fixture.home], "About no longer uses the site header: show the first page that does")
        XCTAssertEqual(EditingGraphResolver.historyFollowPageIDs([fixture.about, graphID], current: fixture.home, document: document),
                       [fixture.about, fixture.home])
        let unrelated = [fixture.about]
        XCTAssertEqual(EditingGraphResolver.historyFollowPageIDs(unrelated, current: fixture.home, document: document), unrelated)
    }

    func testModeChoicesMapToOneCommandAConfirmationOrARefusal() {
        let page = PageID()
        XCTAssertEqual(SiteChromeModeChoice.allCases.map(\.title), ["Site", "This page only", "None"])
        XCTAssertEqual(SiteChromeModeChoice(.thisPageOnly(NodeID())), .thisPageOnly)
        XCTAssertEqual(SiteChromeModeAction.resolve(from: .site, to: .site, role: .header, pageID: page, hasSite: true), .nothing)
        XCTAssertEqual(SiteChromeModeAction.resolve(from: .site, to: .thisPageOnly, role: .header, pageID: page, hasSite: true),
                       .perform(.detach(.header, page)))
        XCTAssertEqual(SiteChromeModeAction.resolve(from: .site, to: .none, role: .footer, pageID: page, hasSite: true),
                       .perform(.setNone(.footer, page)))
        XCTAssertEqual(SiteChromeModeAction.resolve(from: .thisPageOnly(NodeID()), to: .site, role: .header, pageID: page, hasSite: true),
                       .confirm(.useSite(.header, page)), "D8: replacing a page copy asks first")
        XCTAssertEqual(SiteChromeModeAction.resolve(from: .thisPageOnly(NodeID()), to: .site, role: .header, pageID: page, hasSite: false),
                       .confirm(.promote(.header, from: page)))
        XCTAssertEqual(SiteChromeModeAction.resolve(from: .thisPageOnly(NodeID()), to: .none, role: .header, pageID: page, hasSite: true),
                       .confirm(.removeOwn(.header, page)))
        XCTAssertEqual(SiteChromeModeAction.resolve(from: .none, to: .site, role: .header, pageID: page, hasSite: true),
                       .perform(.useSite(.header, page)))
        XCTAssertEqual(SiteChromeModeAction.resolve(from: .none, to: .site, role: .header, pageID: page, hasSite: false),
                       .refuse("The site has no shared header yet. On a page with its own header, choose Make this the site header…. Nothing changed."))
        XCTAssertEqual(SiteChromeModeAction.resolve(from: .none, to: .thisPageOnly, role: .footer, pageID: page, hasSite: true),
                       .refuse("Insert a Footer from the Insert menu to give this page its own footer. Nothing changed."))
    }

    func testPromoteSheetPreTicksMatchingPagesAndTheHintCountsThem() throws {
        let fixture = try siteChromePages()
        let session = fixture.session
        // About gets an independent copy of Home's header (same after ID normalization).
        let copy = try PageChromeCopyRegistry().prepare(PageChromeCopyRequest(documentID: session.document.id,
            revision: session.document.revision, sourcePageID: fixture.home,
            sourceRoles: PageChromeCopyRegistry.sourceRoles(try sitePage(fixture.home, in: session.document)),
            roles: [.header], targetPageIDs: [fixture.about]), document: session.document)
        try session.execute(copy.command)
        let document = session.document
        let candidates = SiteChromePromotePlan.candidates(.header, source: fixture.home, document: document)
        XCTAssertEqual(candidates.map(\.id), [fixture.about, fixture.notFound])
        XCTAssertEqual(candidates.first { $0.id == fixture.about }?.state, .same)
        XCTAssertEqual(candidates.first { $0.id == fixture.notFound }?.state, .noOwn)
        XCTAssertEqual(candidates.first { $0.id == fixture.about }?.label(.header), "same as this one")
        XCTAssertEqual(SiteChromePromotePlan.applyPageIDs(candidates, ticked: Set(candidates.filter(\.isTickedByDefault).map(\.id))),
                       [fixture.about])
        let hint = try XCTUnwrap(SiteChromeHintPolicy.hint(for: document))
        XCTAssertEqual(hint.role, .header)
        XCTAssertEqual(hint.sourcePageID, fixture.home)
        XCTAssertEqual(hint.matchingPageCount, 2)
        XCTAssertEqual(hint.text, "2 pages have the same header. Make it the site header?")
        XCTAssertNil(SiteChromeHintPolicy.hint(for: try siteChromePages().session.document), "One header is not a pattern")
        let shared = try sharedSiteChrome().session.document
        XCTAssertNil(SiteChromeHintPolicy.hint(for: shared), "No hint once the site has its header and footer")
    }

    func testNavigatorAndInspectorOwnershipSeamsReportSiteRows() throws {
        let fixture = try sharedSiteChrome()
        let document = fixture.session.document
        let about = try sitePage(fixture.about, in: document)
        XCTAssertEqual(PageChromeOwnership.resolve(.header, in: about, document: document), .site)
        XCTAssertEqual(PageChromeOwnership.site.title, "Site")
        XCTAssertEqual(PageChromeOwnership.resolve(.header, in: about), .none, "Without the document the Site mode is invisible")
        XCTAssertEqual(NavigatorChromeOwnership.site.badgeText, "Site")
        XCTAssertEqual(EditingGraphResolver.bannerText(.header, usedOn: 3), "Site header · used on 3 pages · edits change every page")
        XCTAssertEqual(EditingGraphResolver.sharedDirectManipulationMessage(.footer, usedOn: 1),
                       "This is the site footer, used on 1 page. Choose Edit Site Footer to move, resize or add objects. Nothing changed.")
    }
}
