import Foundation

// MARK: - OD-141 nested component override paths (ADR-0168, document schema 29)

/// OD-141 (owner 2026-11-26 7:40 PM; design E1 §A approved 2026-12-01 3:47 PM
/// EST). A value for an instance nested inside a component is stored on an
/// outer copy as `component.path.v1.<s1>/<s2>/…/<sn>.<typed key>`:
/// - `s1` is a component instance node inside the copy's definition and each
///   next step one inside the definition the previous step links to
///   (1 ≤ n ≤ `maximumSteps`), canonical lowercase UUIDs separated by `/`;
/// - the typed key is the suffix of the one-level instance key
///   (`component.instance.v1.<typed key>`): `text.<id>`, `visibility.<id>`,
///   `choice.<id>`, `media.<id>`, `action.<id>`, `slot.<id>` and the inner
///   copy's variant choice `variant.<axisID>` (D-141-3 A), with the value type
///   of the one-level key.
/// Keys may live on any copy, also on a copy inside a definition (D-141-2 B,
/// OD-034). Precedence: the authoring site closest to the page wins.
/// Expansion pushes each path value one level down before it expands the
/// inner instance (`pushDown`), replacing the value authored inside the outer
/// definition, which itself replaces the inner default. A path that stops
/// resolving is retained and listed by `conflicts` (OD-019), never dropped.
/// Derived only at expansion: nothing here changes stored identities.
enum CanonicalComponentPaths {
    static let documentSchema = 29
    static let namespace = "component.path.v1."
    static let stepSeparator: Character = "/"
    /// A path has at most one step fewer than the deepest nesting chain.
    static let maximumSteps = CanonicalComponentGraph.maximumNestingDepth - 1

    enum TypedKind: String, CaseIterable, Sendable {
        case text, visibility, choice, media, action, slot, variant
        /// `appearance.<styleKey>` (per-instance appearance, ADR-0168 §B).
        case appearance
    }

    struct Key: Hashable, Sendable {
        let steps: [NodeID]
        /// The one-level suffix, e.g. `text.<id>` or `variant.<axisID>`.
        let typed: String

        var oneLevelKey: String { CanonicalComponentReference.namespace + typed }
        var rawValue: String { CanonicalComponentPaths.key(steps: steps, typed: typed) }
    }

    /// One retained path value whose chain no longer resolves (OD-019).
    struct Conflict: Equatable, Sendable {
        static let explanation = "The inner component this value was set on is unavailable. Your custom value is kept; reset it or restore the component."
        let instanceID: NodeID
        let key: Key
        let propertyID: PropertyID
    }

    static func key(steps: [NodeID], typed: String) -> String {
        namespace + steps.map(\.description).joined(separator: String(stepSeparator)) + "." + typed
    }

    static func isPathKey(_ raw: String) -> Bool { raw.hasPrefix(namespace) }

    /// Strict parse: canonical step UUIDs, 1…`maximumSteps` steps, a typed key
    /// a path may carry. Anything else is nil (and refused by `validate`).
    static func parse(_ raw: String) -> Key? {
        guard raw.hasPrefix(namespace) else { return nil }
        let rest = raw.dropFirst(namespace.count)
        guard let dot = rest.firstIndex(of: ".") else { return nil }
        let rawSteps = rest[..<dot].split(separator: stepSeparator, omittingEmptySubsequences: false)
        guard (1...maximumSteps).contains(rawSteps.count) else { return nil }
        var steps: [NodeID] = []
        for rawStep in rawSteps {
            guard let id = NodeID(uuidString: String(rawStep)), id.description == String(rawStep) else { return nil }
            steps.append(id)
        }
        let typed = String(rest[rest.index(after: dot)...])
        guard kind(ofTyped: typed) != nil else { return nil }
        return Key(steps: steps, typed: typed)
    }

    /// The kind of a typed key, or nil when it is not one a path may carry.
    static func kind(ofTyped typed: String) -> TypedKind? {
        let oneLevel = CanonicalComponentReference.namespace + typed
        if CanonicalComponentText.overrideID(oneLevel) != nil { return .text }
        if CanonicalComponentVisibility.overrideID(oneLevel) != nil { return .visibility }
        if CanonicalComponentChoice.overrideID(oneLevel) != nil { return .choice }
        if CanonicalComponentMedia.overrideID(oneLevel) != nil { return .media }
        if CanonicalComponentAction.overrideID(oneLevel) != nil { return .action }
        if CanonicalComponentSlot.overrideID(oneLevel) != nil { return .slot }
        if let styleKey = CanonicalInstanceAppearance.styleKey(oneLevel) {
            return CanonicalInstanceAppearance.isOverridable(styleKey) ? .appearance : nil
        }
        if CanonicalComponentVariants.isChoiceKey(oneLevel) {
            let raw = String(oneLevel.dropFirst(CanonicalComponentVariants.choicePrefix.count))
            if let axis = ComponentVariantAxisID(uuidString: raw), axis.description == raw { return .variant }
        }
        return nil
    }

    /// The value rules of the one-level key of the same kind. A path slot
    /// state is `empty` only in this build: supplying contents to an inner
    /// slot needs path membership of supplied roots (E1 §A3, not built yet).
    static func isValidValue(_ value: PropertyValue, kind: TypedKind) -> Bool {
        switch (kind, value) {
        case (.text, .string(let text)): return text.utf8.count <= CanonicalComponentText.maximumTextBytes
        case (.visibility, .boolean): return true
        case (.choice, .string(let raw)): return ImageFitMode(rawValue: raw) != nil
        case (.media, .string(let raw)): return AssetID(uuidString: raw)?.description == raw
        case (.action, .string(let raw)): return CanonicalComponentAction.decode(raw) != nil
        case (.slot, .string(let raw)): return raw == CanonicalComponentSlot.emptyValue
        case (.variant, .string(let raw)): return ComponentVariantValueID(uuidString: raw)?.description == raw
        // Appearance values are checked group by group (`validate`).
        case (.appearance, _): return true
        default: return false
        }
    }

    static func entries(on node: DocumentNode) -> [(key: Key, property: NodeProperty)] {
        node.properties.compactMap { property in parse(property.key.rawValue).map { (key: $0, property: property) } }
    }

    static func hasPathKeys(_ node: DocumentNode) -> Bool {
        node.properties.contains { isPathKey($0.key.rawValue) }
    }

    /// Whether any node stores a path key (the schema gate).
    static func usesPaths(_ pages: [DocumentPage]) -> Bool {
        pages.contains { page in page.nodes.contains(where: hasPathKeys) }
    }

    /// Structural rules per node: only on a copy, strict grammar, the value
    /// type of the one-level key, authored, and path keys share the copy's
    /// `CanonicalComponentOverrides.maximumOverridesPerInstance` budget
    /// (SF-0905-007). Unresolved chains are retained (see `conflicts`).
    static func validate(_ node: DocumentNode) throws {
        let owned = node.properties.filter { isPathKey($0.key.rawValue) }
        guard !owned.isEmpty || CanonicalInstanceAppearance.hasOverrides(node) else { return }
        guard node.kind == .component else { throw ModelValidationError.invalidComponentReference }
        guard budgetCount(node) <= CanonicalComponentOverrides.maximumOverridesPerInstance else {
            throw ModelValidationError.invalidComponentReference
        }
        var appearance: [String: [NodeProperty]] = [:]
        for property in owned {
            guard property.origin == .authored, let key = parse(property.key.rawValue),
                  let kind = kind(ofTyped: key.typed), isValidValue(property.value, kind: kind) else {
                throw ModelValidationError.invalidComponentReference
            }
            if kind == .appearance, let styleKey = CanonicalInstanceAppearance.styleKey(key.oneLevelKey),
               let group = CanonicalInstanceAppearance.group(of: styleKey) {
                let slotKey = key.steps.map(\.description).joined(separator: "/") + "#" + group.rawValue
                appearance[slotKey, default: []].append(NodeProperty(id: property.id, key: PropertyKey(rawValue: styleKey),
                                                                     value: property.value, origin: property.origin))
            }
        }
        // A group set by path obeys the same atomic group rules as on the copy.
        for properties in appearance.values where !CanonicalInstanceAppearance.isValid(properties, kind: .frame) {
            throw ModelValidationError.invalidComponentReference
        }
    }

    /// SF-0905-007: one budget per copy for one-level values, path values and
    /// appearance groups (each group set on the copy or by one path counts 1).
    static func budgetCount(_ node: DocumentNode) -> Int {
        var count = 0
        var pathGroups = Set<String>()
        for property in node.properties {
            let key = property.key.rawValue
            if CanonicalComponentText.overrideID(key) != nil || CanonicalComponentVisibility.overrideID(key) != nil
                || CanonicalComponentChoice.overrideID(key) != nil || CanonicalComponentMedia.overrideID(key) != nil
                || CanonicalComponentAction.overrideID(key) != nil || CanonicalComponentSlot.overrideID(key) != nil {
                count += 1
            } else if let path = parse(key) {
                if let styleKey = CanonicalInstanceAppearance.styleKey(path.oneLevelKey),
                   let group = CanonicalInstanceAppearance.group(of: styleKey) {
                    pathGroups.insert(path.steps.map(\.description).joined(separator: "/") + "#" + group.rawValue)
                } else {
                    count += 1
                }
            }
        }
        return count + pathGroups.count + CanonicalInstanceAppearance.overrides(on: node).count
    }

    /// The property that stores `value` at `key` on `instance`: the existing
    /// one keeps its identity (edits are a plain set/remove property command).
    static func property(_ key: Key, value: PropertyValue, on instance: DocumentNode) -> NodeProperty {
        let raw = key.rawValue
        let existing = instance.properties.first { $0.key.rawValue == raw }
        return NodeProperty(id: existing?.id ?? PropertyID(), key: PropertyKey(rawValue: raw), value: value, origin: .authored)
    }

    /// The push-down rule (E1 §A3): every path value on `instance` whose first
    /// step is `step` is written onto `inner` (the inner copy derived from
    /// definition node `step`) one level shorter — a one-level key when one
    /// step remains — replacing `inner`'s own value for the same key.
    static func pushDown(from instance: DocumentNode, step: NodeID, into inner: inout DocumentNode) {
        let pushed = instance.properties.compactMap { property -> (Key, NodeProperty)? in
            guard let key = parse(property.key.rawValue), key.steps.first == step else { return nil }
            return (key, property)
        }
        guard !pushed.isEmpty else { return }
        // Appearance groups are atomic: a group pushed down replaces the inner
        // copy's whole group at that level, not key by key.
        var replacedGroups = Set<String>()
        for (key, _) in pushed {
            guard let styleKey = CanonicalInstanceAppearance.styleKey(key.oneLevelKey),
                  let group = CanonicalInstanceAppearance.group(of: styleKey) else { continue }
            replacedGroups.insert(Array(key.steps.dropFirst()).map(\.description).joined(separator: "/") + "#" + group.rawValue)
        }
        if !replacedGroups.isEmpty {
            inner.properties.removeAll { property in
                let raw = property.key.rawValue
                if let styleKey = CanonicalInstanceAppearance.styleKey(raw), let group = CanonicalInstanceAppearance.group(of: styleKey) {
                    return replacedGroups.contains("#" + group.rawValue)
                }
                if let key = parse(raw), let styleKey = CanonicalInstanceAppearance.styleKey(key.oneLevelKey),
                   let group = CanonicalInstanceAppearance.group(of: styleKey) {
                    return replacedGroups.contains(key.steps.map(\.description).joined(separator: "/") + "#" + group.rawValue)
                }
                return false
            }
        }
        for (key, property) in pushed {
            let target = key.steps.count == 1 ? key.oneLevelKey : Self.key(steps: Array(key.steps.dropFirst()), typed: key.typed)
            if let index = inner.properties.firstIndex(where: { $0.key.rawValue == target }) {
                inner.properties[index].value = property.value
                inner.properties[index].origin = property.origin
            } else {
                inner.properties.append(NodeProperty(
                    id: PropertyID(DocumentPage.deterministicUUID(namespace: inner.id.rawValue, label: "component-path:" + target)),
                    key: PropertyKey(rawValue: target), value: property.value, origin: property.origin))
            }
        }
    }

    /// One expansion level with path values pushed onto its inner copies.
    /// `derivedID` gives a definition node's identity inside `instance`
    /// (`ComponentGraphResolver.derivedID`). Unchanged without path keys.
    static func pushingDown(_ level: [DocumentNode], from instance: DocumentNode, definition: DocumentPage,
                            derivedID: (NodeID) -> NodeID) -> [DocumentNode] {
        guard hasPathKeys(instance) else { return level }
        var sources: [NodeID: NodeID] = [:]
        for node in definition.nodes where node.kind == .component { sources[derivedID(node.id)] = node.id }
        return level.map { node in
            guard node.kind == .component, let step = sources[node.id] else { return node }
            var inner = node
            pushDown(from: instance, step: step, into: &inner)
            return inner
        }
    }

    /// The inner copy `steps` names, with the values expansion gives it (path
    /// values pushed down at every level), or nil when the chain is broken.
    static func innerInstance(at steps: [NodeID], from instance: DocumentNode,
                              definitions: [PageID: DocumentPage]) -> DocumentNode? {
        var current = instance
        for step in steps {
            guard let definitionID = CanonicalComponentReference.definitionID(for: current),
                  let definition = definitions[definitionID],
                  var next = definition.nodes.first(where: { $0.id == step }), next.kind == .component else { return nil }
            pushDown(from: current, step: step, into: &next)
            current = next
        }
        return current
    }

    /// Path values whose chain no longer resolves (retained intent, OD-019).
    /// A resolving chain whose property is gone is the inner copy's existing
    /// `missingProperty` conflict (`CanonicalComponentOverrides.conflicts` on
    /// `innerInstance`).
    static func conflicts(on instance: DocumentNode, definitions: [PageID: DocumentPage]) -> [Conflict] {
        entries(on: instance).compactMap { entry in
            innerInstance(at: entry.key.steps, from: instance, definitions: definitions) == nil
                ? Conflict(instanceID: instance.id, key: entry.key, propertyID: entry.property.id) : nil
        }
    }

    /// `ComponentDefinitionGraphCopy.remap` (duplicate definition, clipboard and
    /// library import): steps follow the copied definitions' node maps and the
    /// typed key's ID follows the same exposed-property map as its one-level
    /// form. An ID a map does not name belongs to a definition this copy does
    /// not change, so it is kept. Nil when `raw` is not a path key.
    static func remappedKey(_ raw: String, steps: [NodeID: NodeID],
                            text: [ComponentTextPropertyID: ComponentTextPropertyID],
                            visibility: [ComponentVisibilityPropertyID: ComponentVisibilityPropertyID],
                            choice: [ComponentChoicePropertyID: ComponentChoicePropertyID],
                            media: [ComponentMediaPropertyID: ComponentMediaPropertyID],
                            action: [ComponentActionPropertyID: ComponentActionPropertyID],
                            slot: [ComponentSlotPropertyID: ComponentSlotPropertyID]) -> String? {
        guard let key = parse(raw) else { return nil }
        let oneLevel = key.oneLevelKey
        let mapped: String
        if let id = CanonicalComponentText.overrideID(oneLevel) {
            mapped = CanonicalComponentText.overrideKey(text[id] ?? id)
        } else if let id = CanonicalComponentVisibility.overrideID(oneLevel) {
            mapped = CanonicalComponentVisibility.overrideKey(visibility[id] ?? id)
        } else if let id = CanonicalComponentChoice.overrideID(oneLevel) {
            mapped = CanonicalComponentChoice.overrideKey(choice[id] ?? id)
        } else if let id = CanonicalComponentMedia.overrideID(oneLevel) {
            mapped = CanonicalComponentMedia.overrideKey(media[id] ?? id)
        } else if let id = CanonicalComponentAction.overrideID(oneLevel) {
            mapped = CanonicalComponentAction.overrideKey(action[id] ?? id)
        } else if let id = CanonicalComponentSlot.overrideID(oneLevel) {
            mapped = CanonicalComponentSlot.overrideKey(slot[id] ?? id)
        } else {
            mapped = oneLevel
        }
        let typed = String(mapped.dropFirst(CanonicalComponentReference.namespace.count))
        return Self.key(steps: key.steps.map { steps[$0] ?? $0 }, typed: typed)
    }

    /// Copy paths that give definition nodes or property IDs new identities
    /// (duplicate definition, clipboard and library import) rewrite each
    /// step and the typed key's one-level form through the same maps.
    static func remapped(_ node: DocumentNode, step: (NodeID) -> NodeID, oneLevelKey: (String) -> String) -> DocumentNode {
        var copy = node
        for index in copy.properties.indices {
            guard let key = parse(copy.properties[index].key.rawValue) else { continue }
            let mapped = oneLevelKey(key.oneLevelKey)
            guard mapped.hasPrefix(CanonicalComponentReference.namespace) else { continue }
            let typed = String(mapped.dropFirst(CanonicalComponentReference.namespace.count))
            copy.properties[index].key = PropertyKey(rawValue: Self.key(steps: key.steps.map(step), typed: typed))
        }
        return copy
    }
}

// MARK: - Per-instance appearance overrides (ADR-0168 §B, document schema 29)

/// Owner 2026-12-01 3:20 PM default, design E1 §B approved 3:47 PM EST: a
/// component copy may change the Fill, Border & Corners and Shadow & Effects
/// of its outer element. Stored on the copy as
/// `component.instance.v1.appearance.<styleKey>` (the value is exactly what
/// the definition root stores under `<styleKey>`); on an inner copy through
/// a path (`component.path.v1.<path>.appearance.<styleKey>`). Groups are
/// atomic: a group with any key replaces the root's whole group, after the
/// variant. Colour tokens are allowed; image fill, reusable styles, layout
/// (inner spacing, clipping) and typography are not (D-APP-2 A). Default
/// state only: no hover/pressed (D-APP-4 A).
enum CanonicalInstanceAppearance {
    static let documentSchema = 29
    static let namespace = CanonicalComponentReference.namespace + "appearance."

    enum Group: String, CaseIterable, Sendable {
        case fill, borderCorners, shadowEffects

        var title: String {
            switch self {
            case .fill: "Fill"
            case .borderCorners: "Border & Corners"
            case .shadowEffects: "Shadow & Effects"
            }
        }
    }

    static func key(_ styleKey: String) -> String { namespace + styleKey }
    static func isAppearanceKey(_ key: String) -> Bool { key.hasPrefix(namespace) }

    /// Review R10-F11: a color-token binding inside an appearance override,
    /// one-level (`component.instance.v1.appearance.style.color.token.v2.<target>.id`)
    /// or by path (`component.path.v1.<steps>.appearance.style.color.token.v2.<target>.id`).
    /// Such values are color-token references: they travel and are remapped on
    /// copy/paste and library export, and count as uses of the token.
    static func isTokenReferenceKey(_ key: String) -> Bool {
        let appearancePrefix = "appearance."
        let styleKey: String
        if let stripped = self.styleKey(key) {
            styleKey = stripped
        } else if let path = CanonicalComponentPaths.parse(key), path.typed.hasPrefix(appearancePrefix) {
            styleKey = String(path.typed.dropFirst(appearancePrefix.count))
        } else {
            return false
        }
        return styleKey.hasPrefix(LocalColorTokenBinding.prefix) || styleKey == LocalColorTokenBinding.legacyKey
    }

    /// The color tokens the appearance overrides on `node` name, in property order.
    static func tokenReferences(on node: DocumentNode) -> [ColorTokenID] {
        node.properties.compactMap { property in
            guard isTokenReferenceKey(property.key.rawValue), case .string(let raw) = property.value else { return nil }
            return ColorTokenID(uuidString: raw)
        }
    }
    static func styleKey(_ key: String) -> String? {
        key.hasPrefix(namespace) ? String(key.dropFirst(namespace.count)) : nil
    }

    /// The group a root style key belongs to. Includes the legacy solid fill
    /// (`style.fill`) so a Fill override replaces it, though an override
    /// itself stores fill layers instead (`isOverridable`).
    static func group(of styleKey: String) -> Group? {
        let fillLayers = CanonicalFillLayerNamespaceValidator.root
        if styleKey == "style.fill" || styleKey == "style.opacity" || styleKey == LocalColorTokenBinding.key(for: .fill)
            || styleKey == fillLayers || styleKey.hasPrefix(fillLayers + ".")
            || styleKey.hasPrefix(CanonicalFlowGradient.namespace) || styleKey.hasPrefix(CanonicalGlassSurface.namespace) {
            return .fill
        }
        if styleKey.hasPrefix("style.box.v1.border.") || styleKey == "style.box.v1.radius.uniform"
            || styleKey == LocalColorTokenBinding.key(for: .border) {
            return .borderCorners
        }
        if styleKey.hasPrefix("style.box.v1.shadow.") || styleKey == LocalColorTokenBinding.key(for: .outerShadow) {
            return .shadowEffects
        }
        return nil
    }

    static func isOverridable(_ styleKey: String) -> Bool { group(of: styleKey) != nil && styleKey != "style.fill" }

    static func hasOverrides(_ node: DocumentNode) -> Bool {
        node.properties.contains { isAppearanceKey($0.key.rawValue) }
    }

    /// The copy's overrides per group, as root style properties (stripped
    /// keys; the stored property IDs, values and origins).
    static func overrides(on instance: DocumentNode) -> [Group: [NodeProperty]] {
        var result: [Group: [NodeProperty]] = [:]
        for property in instance.properties {
            guard let styleKey = Self.styleKey(property.key.rawValue), let group = Self.group(of: styleKey) else { continue }
            result[group, default: []].append(NodeProperty(id: property.id, key: PropertyKey(rawValue: styleKey),
                                                           value: property.value, origin: property.origin))
        }
        return result
    }

    /// The root's own values in `group` (the "original" Reset returns to).
    static func rootValues(_ group: Group, on root: DocumentNode) -> [String: PropertyValue] {
        var result: [String: PropertyValue] = [:]
        for property in root.properties where Self.group(of: property.key.rawValue) == group {
            result[property.key.rawValue] = property.value
        }
        return result
    }

    /// One group's values checked by the existing root validators on a probe
    /// of `kind` (the definition root's kind at expansion; a Frame when no
    /// definition is at hand).
    static func isValid(_ properties: [NodeProperty], kind: NodeKind) -> Bool {
        guard properties.allSatisfy({ isOverridable($0.key.rawValue) }) else { return false }
        let probe = DocumentNode(kind: kind, name: "Appearance", parent: .page(PageID()), properties: properties)
        do {
            try CanonicalFillLayerNamespaceValidator.validate(probe)
            try CanonicalBoxStyleNamespaceValidator.validate(probe)
            try LocalColorTokenBinding.validate(probe)
            _ = try CanonicalFlowGradient.resolve(probe)
            _ = try CanonicalGlassSurface.resolve(probe)
        } catch {
            return false
        }
        if let opacity = properties.first(where: { $0.key.rawValue == "style.opacity" }) {
            guard case .number(let value) = opacity.value, value.isFinite, (0...1).contains(value) else { return false }
        }
        return Set(properties.map(\.key)).count == properties.count
    }

    /// Only on a copy, authored, overridable keys, each group valid on its own.
    static func validate(_ node: DocumentNode) throws {
        let owned = node.properties.filter { isAppearanceKey($0.key.rawValue) }
        guard !owned.isEmpty else { return }
        guard node.kind == .component, owned.allSatisfy({ $0.origin == .authored }) else {
            throw ModelValidationError.invalidComponentReference
        }
        for property in owned {
            guard let styleKey = Self.styleKey(property.key.rawValue), isOverridable(styleKey) else {
                throw ModelValidationError.invalidComponentReference
            }
        }
        for properties in overrides(on: node).values where !isValid(properties, kind: .frame) {
            throw ModelValidationError.invalidComponentReference
        }
    }

    /// The expanded root's properties with every valid group the copy sets
    /// in place of the root's group. A group the root's kind can't show is
    /// kept on the copy and not drawn (the Inspector explains why).
    static func apply(_ instance: DocumentNode, toRoot properties: [NodeProperty], kind: NodeKind,
                      rootID: NodeID) -> [NodeProperty] {
        let groups = overrides(on: instance)
        guard !groups.isEmpty else { return properties }
        var result = properties
        for section in Group.allCases {
            guard let override = groups[section], isValid(override, kind: kind) else { continue }
            result.removeAll { Self.group(of: $0.key.rawValue) == section }
            result += override.map { property in
                NodeProperty(id: PropertyID(DocumentPage.deterministicUUID(namespace: rootID.rawValue,
                    label: "component-appearance:" + property.key.rawValue)),
                    key: property.key, value: property.value, origin: .authored)
            }
        }
        return result
    }

    /// Reset to original: removes the copy's `group` in one undoable step;
    /// nil when the group is not overridden.
    static func resetCommand(_ group: Group, instance: DocumentNode, pageID: PageID) -> DocumentCommand? {
        let ids = instance.properties.filter { property in
            styleKey(property.key.rawValue).flatMap(Self.group(of:)) == group
        }.map(\.id)
        guard !ids.isEmpty else { return nil }
        return .batch(ids.map { .removeProperty(.init(pageID: pageID, nodeID: instance.id, propertyID: $0)) })
    }

    /// An edit of `group` made on the presented root (`values`, root style
    /// keys): one undoable step that stores the whole group on the copy
    /// (stored property IDs kept), or resets it when the values equal the
    /// definition root's own. Nil when nothing would change or a value is
    /// not overridable.
    static func editCommand(_ group: Group, values: [String: PropertyValue], definitionRoot: DocumentNode,
                            instance: DocumentNode, pageID: PageID) -> DocumentCommand? {
        guard values.keys.allSatisfy({ isOverridable($0) && Self.group(of: $0) == group }) else { return nil }
        if values == rootValues(group, on: definitionRoot) { return resetCommand(group, instance: instance, pageID: pageID) }
        let stored = instance.properties.filter { property in
            styleKey(property.key.rawValue).flatMap(Self.group(of:)) == group
        }
        var commands: [DocumentCommand] = stored.compactMap { property in
            guard let styleKey = Self.styleKey(property.key.rawValue), values[styleKey] == nil else { return nil }
            return .removeProperty(.init(pageID: pageID, nodeID: instance.id, propertyID: property.id))
        }
        for (styleKey, value) in values.sorted(by: { $0.key < $1.key }) {
            let existing = stored.first { $0.key.rawValue == key(styleKey) }
            guard existing?.value != value else { continue }
            commands.append(.setProperty(.init(pageID: pageID, nodeID: instance.id, property: NodeProperty(
                id: existing?.id ?? PropertyID(), key: PropertyKey(rawValue: key(styleKey)), value: value, origin: .authored))))
        }
        return commands.isEmpty ? nil : .batch(commands)
    }
}
