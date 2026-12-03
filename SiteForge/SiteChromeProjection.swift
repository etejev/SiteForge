import Foundation

// MARK: - Site chrome projection (ADR-0165)
//
// Renderers never see a new structure: the projection splices the site
// Header (first) and Footer (last) under a page's root and returns an
// ordinary `DocumentPage` for today's pipeline.
// - `composed` keeps canonical identities (editor canvas, native Preview,
//   Check Website findings) so a shared node can be selected and edited.
// - `output` re-identifies the shared nodes deterministically per page
//   (static build, Browser Preview), so the global `.sf-node-<id>` CSS rules
//   never collide and a Site page writes exactly what an independent copy
//   with those identities would (OD-165 D10).
// Both return `page` unchanged when the document has no site chrome graph or
// the page uses neither shared role (identity invariant; every existing
// project's output stays byte-identical).
//
// No process-wide cache: language passes translate the whole document under
// the same document ID and revision, so an (id, revision, page) key would
// return the wrong language; the splice is O(page + chrome) and the output
// clone runs once per page per build, which is what independent copies cost.
enum SiteChromeProjection {
    /// The page as the editor and native Preview show it (canonical identities).
    static func composed(_ page: DocumentPage, in document: CanonicalDocument) -> DocumentPage {
        guard let plan = plan(page, document: document) else { return page }
        var result = page
        let rootID = page.rootNodeIDs[0]
        for (role, source) in plan.sources {
            if role == .header { result.nodes[plan.rootIndex].childIDs.insert(source, at: 0) }
            else { result.nodes[plan.rootIndex].childIDs.append(source) }
        }
        let sharedRoots = Set(plan.sources.map { $0.1 })
        result.nodes += plan.graph.nodes.filter { plan.included.contains($0.id) }.map { node -> DocumentNode in
            guard sharedRoots.contains(node.id) else { return node }
            var copy = node
            copy.parent = .node(rootID)
            return copy
        }
        return result
    }

    /// The page as the website writes it: shared nodes get identities derived
    /// from this page's ID and their canonical ID; the Site keys are dropped.
    static func output(_ page: DocumentPage, in document: CanonicalDocument) throws -> DocumentPage {
        guard let plan = plan(page, document: document) else { return page }
        let rootID = page.rootNodeIDs[0]
        let clone = try CanonicalPageGraphClone.prepare(page: plan.graph, included: plan.included,
            destinationPageID: page.id, destinationParent: rootID, preservePageLinks: true,
            identity: .deterministic(namespace: page.id.rawValue))
        var result = page
        result.nodes[plan.rootIndex].properties.removeAll(where: CanonicalSiteChrome.ownsProperty)
        for (role, source) in plan.sources {
            guard let mapped = clone.nodeIDs[source] else { throw PageAuthoringError.stale }
            if role == .header { result.nodes[plan.rootIndex].childIDs.insert(mapped, at: 0) }
            else { result.nodes[plan.rootIndex].childIDs.append(mapped) }
        }
        result.nodes += clone.nodes
        return result
    }

    /// The identity a shared node has in `pageID`'s published output.
    static func outputNodeID(_ canonical: NodeID, on pageID: PageID) -> NodeID {
        NodeID(CloneIdentitySource.deterministic(namespace: pageID.rawValue).identity("node", canonical.description))
    }

    private struct Plan {
        let graph: DocumentPage
        let rootIndex: Int
        let sources: [(PageFlowRole, NodeID)]
        let included: Set<NodeID>
    }

    private static func plan(_ page: DocumentPage, document: CanonicalDocument) -> Plan? {
        guard page.role.isWebsiteRoute, let graph = CanonicalSiteChrome.graph(in: document),
              page.rootNodeIDs.count == 1,
              let rootIndex = page.nodes.firstIndex(where: { $0.id == page.rootNodeIDs[0] }) else { return nil }
        let sources: [(PageFlowRole, NodeID)] = CanonicalSiteChrome.roles.compactMap { role in
            guard CanonicalSiteChrome.usesSite(role, page: page), CanonicalSiteChrome.ownNode(role, in: page) == nil,
                  let source = CanonicalSiteChrome.ownNode(role, in: graph) else { return nil }
            return (role, source)
        }
        guard !sources.isEmpty else { return nil }
        let included = Set(sources.flatMap { CanonicalSiteChrome.subtreeIDs($0.1, in: graph) })
        return Plan(graph: graph, rootIndex: rootIndex, sources: sources, included: included)
    }
}

/// Check Website findings for the shared header and footer (S4 step 10).
/// Rule violations are refused by validation; `issueFindings` names them when
/// a damaged document reaches preflight. `findings` adds the advisory notice
/// for a page whose content is not in page sections.
enum SiteChromeOutputAudit {
    static let requirementID = "SF-0308-004"

    static func issueFindings(_ document: CanonicalDocument) -> [StaticBuildFinding] {
        CanonicalSiteChrome.issues(document).map { issue in
            StaticBuildFinding(severity: .error, code: issue.code.rawValue, requirementID: requirementID,
                  affectedNodeID: issue.nodeID, explanation: issue.explanation, repair: issue.repair)
        }
    }

    static func findings(_ document: CanonicalDocument) -> [StaticBuildFinding] {
        guard CanonicalSiteChrome.graph(in: document) != nil else { return [] }
        var result: [StaticBuildFinding] = []
        for page in document.websitePages {
            guard CanonicalSiteChrome.roles.contains(where: { CanonicalSiteChrome.mode($0, page: page, document: document) == .site }),
                  let root = CanonicalSiteChrome.root(of: page), !root.childIDs.isEmpty else { continue }
            let children = page.nodes.filter { $0.parent == .node(root.id) }
            guard !children.contains(where: { CanonicalPageFlow.role($0) == .body }) else { continue }
            result.append(.init(severity: .warning, code: "site-chrome-free-layout", requirementID: requirementID,
                affectedNodeID: root.id, outputPath: page.route.rawValue,
                explanation: "This page uses the site header or footer, but its content is not in page sections, so the content keeps its own position and the shared header or footer can cover it.",
                repair: "Put the page content in sections, or choose This page only or None for this page's header and footer."))
        }
        return result
    }
}
