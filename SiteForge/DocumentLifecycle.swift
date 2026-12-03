import AppKit
import Combine
import CryptoKit
import Foundation
import UniformTypeIdentifiers

extension UTType {
    static let siteForgeProject = UTType(exportedAs: "app.siteforge.project-package", conformingTo: .data)
}

enum DocumentLifecyclePhase: String, Equatable, Sendable {
    case clean, modified, saving, autosaving, failed, conflicted, recovered
}

enum DocumentLifecycleFailure: Error, Equatable, LocalizedError, Sendable {
    case permissionDenied, staleSecurityScope, externalModification, conflict
    case malformedPackage, incompatiblePackage, malformedRecovery, ioFailure
    case unsafeFileMetadata, recoveryArtifactConflict, recoveryDeletionFailed
    /// A save or autosave was refused because the project's page data exceeds
    /// the package v1 member limit (ADR-0001/ADR-0012). Nothing was written.
    case projectTooLarge

    var errorDescription: String? {
        switch self {
        case .permissionDenied: "Permission was denied. Choose another location or review access in System Settings."
        case .staleSecurityScope: "File access has expired. Locate the project again."
        case .externalModification: "The project changed on disk. Reopen it or use Save As to preserve both versions."
        case .conflict: "A newer save superseded this operation. The current document is unchanged."
        case .malformedPackage: "The project could not be validated. The current document is unchanged."
        case .incompatiblePackage: "This project was created by an incompatible SiteForge version. Choose another project or update SiteForge."
        case .malformedRecovery: "Recovery data is invalid. Discard it or continue with the last saved project."
        case .unsafeFileMetadata: "The file has unsupported ownership or security metadata. Choose another location."
        case .recoveryArtifactConflict: "The recovery location contains an artifact SiteForge does not own. It was preserved; inspect the recovery folder and try again."
        case .recoveryDeletionFailed: "The recovery artifact could not be removed. It remains available; correct access and retry Discard."
        case .ioFailure: "The project could not be read or written. Check access and free space, then try again."
        case .projectTooLarge: "This project is too large to save: a project file holds up to 8 MB and each page up to 4 MB. Nothing was written and the last saved version is unchanged. Remove pages or content you no longer need, or split a very large page, then save again."
        }
    }
}

enum LifecycleOperationIntent: String, Equatable, Sendable {
    case new
    case open
    case save
    case saveAs
    case revert
    case autosave
    case restore
    case discardRecovery
    case close
    case discoverRecovery
}

typealias LifecycleOperation = LifecycleOperationIntent

struct LifecycleEpoch: Equatable, Hashable, Sendable {
    let rawValue: UUID

    init(_ rawValue: UUID = UUID()) {
        self.rawValue = rawValue
    }
}

struct LifecycleOperationID: Equatable, Hashable, Sendable {
    let rawValue: UUID

    init(_ rawValue: UUID = UUID()) {
        self.rawValue = rawValue
    }
}

enum LifecycleDestinationKind: String, Equatable, Sendable {
    case none
    case source
    case durable
    case recovery
}

struct LifecycleDestinationIdentity: Equatable, Sendable {
    let kind: LifecycleDestinationKind
    let sanitizedToken: String?

    static let none = LifecycleDestinationIdentity(kind: .none, sanitizedToken: nil)

    static func file(_ url: URL, kind: LifecycleDestinationKind) -> LifecycleDestinationIdentity {
        // A lifecycle operation owns the lexical URL selected before it
        // suspends. `standardizedFileURL` may re-spell macOS's `/var` ↔
        // `/private/var` system alias after file coordination, which would
        // make an otherwise identical operation appear to target a different
        // destination. Do not resolve or normalize symlinks for an operation
        // identity; descriptor-bound package I/O supplies the actual file
        // identity proof separately.
        return LifecycleDestinationIdentity(
            kind: kind,
            sanitizedToken: DiagnosticStableIdentifier.sanitize(
                url.path,
                domain: .lifecycleDestination,
                kind: "destination"
            )
        )
    }
}

struct LifecycleOperationIdentity: Equatable, Sendable {
    let id: LifecycleOperationID
    let epoch: LifecycleEpoch
    let documentID: DocumentID
    let projectID: ProjectID
    let revision: UInt64
    let destination: LifecycleDestinationIdentity
    let intent: LifecycleOperationIntent
}

/// A recovery-directory entry is trusted only after its canonical filename
/// supplies the project identity expected by the descriptor-bound read.  The
/// public URL alone is never an ownership capability.
struct RecoveryArtifactReference: Equatable, Sendable {
    let url: URL
    let expectedProjectID: ProjectID
}

enum LifecycleBackendCheckpoint: Equatable, Sendable {
    case beforeRead
    case afterRead
    case beforeWritePreparation
    case beforeFilesystemWrite
    case afterFilesystemWrite
    case beforeRecoveryDeletion
    case afterRecoveryDeletion
}

protocol LifecycleBackendObserving: Sendable {
    func reached(_ checkpoint: LifecycleBackendCheckpoint, operation: LifecycleOperationIdentity) async
}

protocol LifecycleAutosaveDebouncing: Sendable {
    func wait() async throws
}

struct ContinuousLifecycleAutosaveDebouncer: LifecycleAutosaveDebouncing {
    let duration: Duration

    init(duration: Duration = .milliseconds(250)) {
        self.duration = duration
    }

    func wait() async throws {
        try await Task.sleep(for: duration)
    }
}

struct LifecycleClock: Sendable {
    let now: @Sendable () -> Date

    static let continuous = LifecycleClock(now: Date.init)
}

/// A small, lock-protected handoff used only at destructive lifecycle seams.
/// The controller is main-actor isolated, while the package backend performs
/// I/O off that actor. Claiming and checking the typed attempt synchronously
/// prevents a transition that has already been superseded at a testable
/// pre-commit checkpoint from entering identity-bound recovery retirement.
/// It is not a substitute for filesystem identity checks: macOS does not
/// offer an expected-inode rename/unlink primitive for the final syscall.
final class LifecycleTransitionGate: @unchecked Sendable {
    private let lock = NSLock()
    private var activeAttempt: LifecycleOperationID?

    func claim(_ attempt: LifecycleOperationID) {
        lock.lock()
        activeAttempt = attempt
        lock.unlock()
    }

    func finish(_ attempt: LifecycleOperationID) {
        lock.lock()
        if activeAttempt == attempt { activeAttempt = nil }
        lock.unlock()
    }

    func isCurrent(_ attempt: LifecycleOperationID) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return activeAttempt == attempt
    }

    /// The final rename is a transition linearization point. Hold the gate
    /// only for that syscall, never across awaitable package preparation, so a
    /// newer transition either supersedes it before the commit or starts after
    /// the committed retirement has completed.
    func commitIfCurrent(
        _ attempt: LifecycleOperationID,
        operation: @Sendable () throws -> Void
    ) throws {
        lock.lock()
        defer { lock.unlock() }
        guard activeAttempt == attempt, !Task.isCancelled else {
            throw CancellationError()
        }
        try operation()
    }
}

private final class LifecycleTransitionCommitAuthorizer: ProjectPackageConditionalCommitAuthorizing, @unchecked Sendable {
    private let gate: LifecycleTransitionGate
    private let attempt: LifecycleOperationID

    init(gate: LifecycleTransitionGate, attempt: LifecycleOperationID) {
        self.gate = gate
        self.attempt = attempt
    }

    func commitIfAuthorized(_ operation: @Sendable () throws -> Void) throws {
        try gate.commitIfCurrent(attempt, operation: operation)
    }
}

enum LifecycleResult: String, Sendable { case success, failure, cancelled, stale }
struct LifecycleDiagnostic: Equatable, Sendable {
    let requirementIDs: [String]
    let operation: LifecycleOperation
    let sanitizedOperationID: String
    let sanitizedEpoch: String
    let sanitizedDocumentID: String
    let sanitizedProjectID: String?
    let revision: UInt64
    let destinationKind: LifecycleDestinationKind
    let sanitizedDestination: String?
    let durationNanoseconds: UInt64
    let result: LifecycleResult
    let failure: String?
}

actor DocumentLifecycleDiagnostics {
    private var buffer: BoundedDiagnosticBuffer<LifecycleDiagnostic>

    init(capacity: Int = DiagnosticRetentionPolicy.defaultCapacity) {
        buffer = BoundedDiagnosticBuffer(capacity: capacity)
    }

    var records: [LifecycleDiagnostic] { buffer.snapshot() }
    func append(_ record: LifecycleDiagnostic) { buffer.append(record) }
    func droppedRecordCount() -> UInt64 { buffer.droppedRecordCount }
}

struct LoadedProject: Sendable {
    let package: ProjectPackage
    let fingerprint: PackageFingerprint
    let history: PersistedHistoryLoadResult
    let sourceURL: URL
    /// SF-0309: set when the stored document uses an older schema.
    var migration: DocumentMigrationCandidate? = nil
    /// SF-0301-007 / SF-0206-007 (ADR-0140): how full the opened file is, so
    /// the status bar can warn before the first save. Nil when not measured.
    var capacity: ProjectFileCapacity? = nil
}

struct CompletedPackageWrite: Sendable {
    let fingerprint: PackageFingerprint
    let destinationURL: URL
    /// What the committed file measures, for project-file capacity.
    let measurement: ProjectPackageMeasurement
}

/// How full the project file is, measured on every successful save or
/// autosave. Two limits apply (OD-032, ADR-0030): the whole file
/// (`ProjectPackageStore.maximumPackageBytes`) and each page, which is never
/// split across package members (`maximumMemberBytes`). They are security
/// boundaries (ADR-0012), so SiteForge warns before them rather than relaxing them.
struct ProjectFileCapacity: Equatable, Sendable {
    enum Level: String, Equatable, Sendable { case normal, nearLimit, exceeded }

    /// Warn with this much room left: enough for ordinary editing to finish
    /// and save while the user removes content.
    static let warningFraction = ProjectPackageStore.pageMeasurementFraction
    static var fileLimitBytes: Int { ProjectPackageStore.maximumPackageBytes }
    /// A page member is a JSON array, so one page may use the member limit less its brackets.
    static var pageLimitBytes: Int { ProjectPackageStore.maximumMemberBytes - 2 }

    /// `nil` when a save was refused before the file could be written.
    let fileBytes: Int?
    /// The largest page, when it was measured (nil: no page is near its limit).
    let largestPageBytes: Int?
    let level: Level

    init(fileBytes: Int, largestPageBytes: Int? = nil) {
        self.fileBytes = fileBytes
        self.largestPageBytes = largestPageBytes
        let exceeded = fileBytes > Self.fileLimitBytes || (largestPageBytes ?? 0) > Self.pageLimitBytes
        let fraction = Self.fraction(fileBytes: fileBytes, largestPageBytes: largestPageBytes)
        level = exceeded ? .exceeded : (fraction >= Self.warningFraction ? .nearLimit : .normal)
    }

    init(_ measurement: ProjectPackageMeasurement) {
        self.init(fileBytes: measurement.fileBytes, largestPageBytes: measurement.largestPageBytes)
    }

    private init(exceededWithoutMeasurement: Void) { fileBytes = nil; largestPageBytes = nil; level = .exceeded }
    static let exceededLimit = ProjectFileCapacity(exceededWithoutMeasurement: ())

    /// The file as it was opened (ADR-0140). Its pages are measured, as a save
    /// measures them, only when the file is near one package member or larger,
    /// so opening a small project does no extra work. The next save or
    /// autosave measures what it writes and replaces this value.
    static func opened(fileBytes: Int, document: CanonicalDocument) -> ProjectFileCapacity {
        let measuresPages = Double(fileBytes) >= Double(ProjectPackageStore.maximumMemberBytes) * warningFraction
        let largestPageBytes = measuresPages
            ? try? ProjectPackageStore.largestEncodedPageSize(in: document)
            : nil
        return ProjectFileCapacity(fileBytes: fileBytes, largestPageBytes: largestPageBytes)
    }

    private static func fraction(fileBytes: Int, largestPageBytes: Int?) -> Double {
        max(Double(fileBytes) / Double(fileLimitBytes), Double(largestPageBytes ?? 0) / Double(pageLimitBytes))
    }

    /// True when the largest page, not the whole file, is closest to its limit.
    var isPageLimited: Bool {
        guard let fileBytes, let largestPageBytes else { return false }
        return Double(largestPageBytes) / Double(Self.pageLimitBytes) > Double(fileBytes) / Double(Self.fileLimitBytes)
    }

    /// Whole percent of the closer limit in use, when measured.
    var percentUsed: Int? {
        fileBytes.map { Int((Self.fraction(fileBytes: $0, largestPageBytes: largestPageBytes) * 100).rounded(.down)) }
    }

    /// Status-bar text, shown only when the project needs attention.
    var statusText: String? {
        switch level {
        case .normal: nil
        case .nearLimit: isPageLimited ? "Largest page \(percentUsed ?? 0)% full" : "Project file \(percentUsed ?? 0)% full"
        case .exceeded: "Project too large to save"
        }
    }

    var detail: String {
        let used = isPageLimited
            ? "The largest page uses \(percentUsed ?? 0)% of the 4 MB page limit."
            : "This project uses \(percentUsed ?? 0)% of the 8 MB project-file limit."
        switch level {
        case .normal: return used
        case .nearLimit:
            return used + " Saving stops working above 100%. Remove pages or content you no longer need"
                + (isPageLimited ? ", or move some of the largest page's content to another page." : ".")
        case .exceeded:
            return DocumentLifecycleFailure.projectTooLarge.localizedDescription
        }
    }
}

/// Test seams only. `migrationRefusal` stands in for a dry run that refuses
/// an upgrade (SF-0309-004), which no valid fixture can trigger on purpose.
enum LifecycleBackendFault: Sendable { case none, permission, staleScope, io, migrationRefusal(DocumentMigrationRefusal) }

actor DocumentLifecycleBackend {
    private let store: ProjectPackageStore
    private let diagnostics: DocumentLifecycleDiagnostics
    private let historyStore: PersistedHistoryStore
    private let fileAccess: FileAccessService
    private let observer: (any LifecycleBackendObserving)?
    private let recoverySession: RecoverySessionEvidence
    private var fault: LifecycleBackendFault = .none
    private var delayNanoseconds: UInt64 = 0
    private var lastMigrationRefusal: (operation: LifecycleOperationID, refusal: DocumentMigrationRefusal)?

    init(
        store: ProjectPackageStore = ProjectPackageStore(),
        diagnostics: DocumentLifecycleDiagnostics = DocumentLifecycleDiagnostics(),
        historyStore: PersistedHistoryStore = PersistedHistoryStore(),
        fileAccess: FileAccessService = FileAccessService(),
        observer: (any LifecycleBackendObserving)? = nil,
        recoverySession: RecoverySessionEvidence = .shared
    ) {
        self.store = store
        self.diagnostics = diagnostics
        self.historyStore = historyStore
        self.fileAccess = fileAccess
        self.observer = observer
        self.recoverySession = recoverySession
    }

    func configureForTesting(fault: LifecycleBackendFault = .none, delayNanoseconds: UInt64 = 0) {
        self.fault = fault
        self.delayNanoseconds = delayNanoseconds
    }

    func validateCreationResources(document: CanonicalDocument, members: [ProjectPackageMember]) throws {
        try Task.checkCancellation()
        try ProjectCreationResources.validate(document: document, members: members)
    }

    func diagnosticRecords() async -> [LifecycleDiagnostic] { await diagnostics.records }
    func qualifiesForAutomaticRecovery(_ package: ProjectPackage, in directory: URL) -> Bool {
        recoverySession.qualifiesForAutomaticRecovery(package, in: directory)
    }
    func historyDiagnosticRecords() async -> [HistoryDiagnosticRecord] { await historyStore.diagnosticRecords() }
    func fileAccessDiagnosticRecords() async -> [FileAccessDiagnostic] { await fileAccess.diagnosticRecords() }

    func resolveAuthorizedProject(bookmarkKey: String) async throws -> URL {
        do { return try await fileAccess.resolveAuthorizedProject(bookmarkKey: bookmarkKey) }
        catch { throw Self.map(error) }
    }

    func recordEvent(
        _ identity: LifecycleOperationIdentity,
        result: LifecycleResult,
        failure: DocumentLifecycleFailure? = nil
    ) async {
        await record(identity, nil, .now, result, failure)
    }

    func authorizeUserSelection(_ url: URL) async throws {
        do { try await fileAccess.authorizeUserSelection(url) }
        catch { throw Self.map(error) }
    }

    func recordRelocation(from oldURL: URL, to newURL: URL) async throws {
        do { try await fileAccess.recordRelocation(from: oldURL, to: newURL) }
        catch { throw Self.map(error) }
    }

    func read(
        from url: URL,
        identity: LifecycleOperationIdentity,
        progress: (@Sendable (ProjectLoadUpdate) async -> Void)? = nil
    ) async throws -> LoadedProject {
        let start = ContinuousClock.now
        do {
            try throwFault()
            try Task.checkCancellation()
            await observer?.reached(.beforeRead, operation: identity)
            try Task.checkCancellation()
            await progress?(.readingPackage)
            if delayNanoseconds > 0 { try await Task.sleep(nanoseconds: delayNanoseconds) }
            let accessed = try await fileAccess.withAccess(
                to: url,
                intent: identity.intent == .revert ? .revert : .open
            ) { [store] coordinatedURL in
                let read = try await store.readSnapshot(from: coordinatedURL)
                let package = try await Self.attachAvailableResources(
                    to: read.package,
                    beside: coordinatedURL
                )
                return (coordinatedURL, read, package)
            }
            let (sourceURL, read, package) = accessed
            try Task.checkCancellation()
            await progress?(.validatingCanonicalDocument)
            let migration = try Self.migrationCandidate(for: read)
            try Task.checkCancellation()
            // Measured here, off the main actor, from the bytes just validated.
            let capacity = ProjectFileCapacity.opened(fileBytes: read.file.bytes.count, document: read.package.document)
            try Task.checkCancellation()
            await progress?(.validatingHistory)
            let storedHistory = try await historyStore.load(from: package)
            let history = Self.historyAfterUpgrade(storedHistory, migration: migration, document: package.document)
            try Task.checkCancellation()
            await progress?(.preparingWorkspace)
            await observer?.reached(.afterRead, operation: identity)
            try Task.checkCancellation()
            await record(identity, read.package.projectID, start, .success, nil)
            return LoadedProject(
                package: package,
                fingerprint: read.file.fingerprint,
                history: history,
                sourceURL: sourceURL,
                migration: migration,
                capacity: capacity
            )
        } catch is CancellationError {
            await record(identity, nil, start, .cancelled, nil)
            throw CancellationError()
        } catch {
            if let refusal = error as? DocumentMigrationRefusal { lastMigrationRefusal = (identity.id, refusal) }
            let failure = Self.map(error)
            await record(identity, nil, start, .failure, failure)
            throw failure
        }
    }

    /// SF-0309: a dry run for a package stored with an older document schema.
    /// A refusal fails the open before adoption, so the file and the current
    /// document stay unchanged. Current-schema packages skip the extra work.
    /// SF-0309-004: the refusal behind a failed open, handed over once so the
    /// controller can show the specific reason and its recovery step.
    func takeMigrationRefusal(for operation: LifecycleOperationID) -> DocumentMigrationRefusal? {
        guard let last = lastMigrationRefusal, last.operation == operation else { return nil }
        lastMigrationRefusal = nil
        return last.refusal
    }

    /// Review R21-F3 / R14-F3 (OD-167): undo entries persisted before the
    /// schema-29 upgrade can replay with a different meaning on a converted
    /// content box (Design padding became Inner spacing: the same property IDs,
    /// and a container value that used to be ignored now lays the content out).
    /// Such a project opens with a clean history baseline instead; upgrades
    /// that convert no Design padding and current-schema projects keep theirs.
    static func historyAfterUpgrade(_ history: PersistedHistoryLoadResult, migration: DocumentMigrationCandidate?,
                                    document: CanonicalDocument) -> PersistedHistoryLoadResult {
        guard let migration, migration.report.sourceSchemaVersion < CanonicalInnerSpacing.documentSchema else { return history }
        let converted = document.pages.contains { page in
            page.nodes.contains { node in
                node.properties.contains { $0.key.rawValue.hasSuffix(CanonicalInnerSpacing.contentBoxKey) }
            }
        }
        return converted ? .cleanBaseline(.upgradedDocument(fromSchema: migration.report.sourceSchemaVersion)) : history
    }

    static func migrationCandidate(for read: ValidatedProjectPackageRead) throws -> DocumentMigrationCandidate? {
        // The package parser already validated these exact bytes, including
        // ordered page members. Current-schema reads need no second parse.
        guard let stored = read.legacyDocumentData else { return nil }
        let started = ContinuousClock.now
        let report = try DocumentMigrations.dryRun(stored)
        let elapsed = started.duration(to: .now).components
        let nanoseconds = UInt64(max(0, elapsed.seconds)) * 1_000_000_000
            + UInt64(max(0, elapsed.attoseconds / 1_000_000_000))
        return DocumentMigrationCandidate(report: report, sourceDocument: stored, dryRunNanoseconds: nanoseconds)
    }

    func readRecovery(
        from url: URL,
        expectedProjectID: ProjectID? = nil,
        identity: LifecycleOperationIdentity
    ) async throws -> LoadedProject {
        let start = ContinuousClock.now
        do {
            try throwFault()
            try Task.checkCancellation()
            await observer?.reached(.beforeRead, operation: identity)
            try Task.checkCancellation()
            if delayNanoseconds > 0 { try await Task.sleep(nanoseconds: delayNanoseconds) }
            let accessed = try await fileAccess.withAccess(to: url, intent: .recovery) { [store] coordinatedURL in
                let read = try await store.readOwnedRecoverySnapshot(
                    from: coordinatedURL,
                    expectedProjectID: expectedProjectID
                )
                let package = try await Self.attachAvailableResources(
                    to: read.package,
                    beside: coordinatedURL
                )
                return (coordinatedURL, read, package)
            }
            let (sourceURL, read, package) = accessed
            try Task.checkCancellation()
            let migration = try Self.migrationCandidate(for: read)
            try Task.checkCancellation()
            let storedHistory = try await historyStore.load(from: package)
            let history = Self.historyAfterUpgrade(storedHistory, migration: migration, document: package.document)
            try Task.checkCancellation()
            await observer?.reached(.afterRead, operation: identity)
            try Task.checkCancellation()
            await record(identity, read.package.projectID, start, .success, nil)
            return LoadedProject(
                package: package,
                fingerprint: read.file.fingerprint,
                history: history,
                sourceURL: sourceURL
            )
        } catch is CancellationError {
            await record(identity, nil, start, .cancelled, nil)
            throw CancellationError()
        } catch {
            let failure = Self.map(error)
            await record(identity, nil, start, .failure, failure)
            throw failure
        }
    }

    func write(
        _ package: ProjectPackage,
        history: PersistedHistorySnapshot,
        recoveryBoundary: UInt64? = nil,
        to url: URL,
        expected: PackageFingerprint?,
        identity: LifecycleOperationIdentity
    ) async throws -> CompletedPackageWrite {
        let start = ContinuousClock.now
        do {
            try throwFault()
            try Task.checkCancellation()
            await observer?.reached(.beforeWritePreparation, operation: identity)
            try Task.checkCancellation()
            try throwFault()
            if delayNanoseconds > 0 { try await Task.sleep(nanoseconds: delayNanoseconds) }
            try Task.checkCancellation()
            let historySnapshot: PersistedHistorySnapshot
            if let recoveryBoundary {
                historySnapshot = await historyStore.recoverySnapshot(history, durableRevision: recoveryBoundary)
            } else {
                historySnapshot = history
            }
            try Task.checkCancellation()
            let historyPackage = try await historyStore.package(
                RecoverySessionEvidence.removingEvidence(from: package), with: historySnapshot)
            let packageWithHistory = identity.intent == .autosave
                ? try recoverySession.tagging(historyPackage, in: url.deletingLastPathComponent())
                : historyPackage
            try Task.checkCancellation()
            let policy: ProjectPackageArtifactPolicy = identity.intent == .autosave ? .recovery(package.projectID) : .durable
            // The controller captured this fingerprint from the exact validated
            // recovery snapshot it owns. Re-reading the path here would turn a
            // same-project collision into an implicit authorization to replace
            // someone else's artifact.
            let replacementExpectation = expected
            try Task.checkCancellation()
            await observer?.reached(.beforeFilesystemWrite, operation: identity)
            try Task.checkCancellation()
            let accessIntent: FileAccessIntent = identity.intent == .autosave ? .autosave : .save
            let completed = try await fileAccess.withAccess(to: url, intent: accessIntent) { [store] coordinatedURL in
                try await Self.persistAvailableResources(
                    from: packageWithHistory,
                    beside: coordinatedURL
                )
                let written = try await store.writeMeasured(
                    packageWithHistory,
                    to: coordinatedURL,
                    expected: replacementExpectation,
                    policy: policy
                )
                return CompletedPackageWrite(fingerprint: written.fingerprint, destinationURL: coordinatedURL,
                                             measurement: written.measurement)
            }
            await observer?.reached(.afterFilesystemWrite, operation: identity)
            await record(identity, package.projectID, start, .success, nil)
            return completed
        } catch is CancellationError {
            await record(identity, package.projectID, start, .cancelled, nil)
            throw CancellationError()
        } catch {
            let failure: DocumentLifecycleFailure
            if identity.intent == .autosave,
               (error as? ProjectPackageError) == .fileIdentityChanged {
                // A recovery write never treats an unexpected existing name as
                // permission to replace it. Classify a fresh, coordinated
                // read only after the failed conditional write so the UI can
                // distinguish a foreign artifact from malformed bytes without
                // using that read as overwrite authorization.
                failure = await classifyRecoveryWriteConflict(at: url, projectID: package.projectID)
            } else if (error as? ProjectPackageError) == .oversizedInput {
                // Every other member of a written package is bounded far below
                // the package limits (history 512 KiB, resource index), so an
                // oversized write is the document itself: report the size
                // limit, not a validation fault.
                failure = .projectTooLarge
            } else {
                failure = Self.map(error)
            }
            await record(identity, package.projectID, start, failure == .conflict ? .stale : .failure, failure)
            throw failure
        }
    }

    /// Resource bytes remain in the existing content-addressed sidecar. A
    /// missing or corrupt blob does not destroy canonical AssetID intent when
    /// opening: the document adopts with no transient bytes and the renderer
    /// presents its in-bounds recovery placeholder.
    private static func attachAvailableResources(
        to package: ProjectPackage,
        beside packageURL: URL
    ) async throws -> ProjectPackage {
        guard let index = try ProjectResourceIndex.decode(from: package) else { return package }
        let resourceStore = ProjectResourceStore(root: ProjectResourceStore.sidecarURL(for: packageURL))
        var resources: [ResourceID: Data] = [:]
        for descriptor in index.resources {
            do { resources[descriptor.id] = try await resourceStore.data(for: descriptor) }
            catch ProjectResourceError.missingBlob { continue }
            catch ProjectResourceError.corruptBlob { continue }
        }
        return try package.attachingResourceData(resources)
    }

    private static func persistAvailableResources(
        from package: ProjectPackage,
        beside packageURL: URL
    ) async throws {
        guard let index = try ProjectResourceIndex.decode(from: package) else { return }
        let resourceStore = ProjectResourceStore(root: ProjectResourceStore.sidecarURL(for: packageURL))
        for descriptor in index.resources {
            let path = ProjectResourceIndex.blobMemberPath(for: descriptor.sha256)
            guard let member = package.optionalMembers.first(where: { $0.path == path }) else {
                // Missing-resource projects remain saveable without erasing
                // their canonical reference or pretending bytes exist.
                continue
            }
            let stored = try await resourceStore.put(
                id: descriptor.id,
                filename: descriptor.filename,
                mediaType: descriptor.mediaType,
                data: member.data
            )
            guard stored == descriptor else { throw ProjectResourceError.corruptBlob }
        }
    }

    private func classifyRecoveryWriteConflict(
        at url: URL,
        projectID: ProjectID
    ) async -> DocumentLifecycleFailure {
        do {
            _ = try await fileAccess.withAccess(to: url, intent: .autosave) { [store] coordinatedURL in
                try await store.readOwnedRecoverySnapshot(
                    from: coordinatedURL,
                    expectedProjectID: projectID
                )
            }
            return .recoveryArtifactConflict
        } catch let error as ProjectPackageError {
            switch error {
            case .unsafeRecoveryArtifact, .fileIdentityChanged:
                return .recoveryArtifactConflict
            default:
                return Self.map(error)
            }
        } catch {
            return Self.map(error)
        }
    }

    func removeRecovery(
        _ url: URL,
        projectID: ProjectID,
        expected: PackageFingerprint? = nil,
        transitionGate: LifecycleTransitionGate? = nil,
        transitionAttempt: LifecycleOperationID? = nil,
        identity: LifecycleOperationIdentity
    ) async throws {
        let start = ContinuousClock.now
        do {
            try Task.checkCancellation()
            await observer?.reached(.beforeRecoveryDeletion, operation: identity)
            try Task.checkCancellation()
            if let transitionGate, let transitionAttempt,
               !transitionGate.isCurrent(transitionAttempt) {
                throw CancellationError()
            }
            let commitAuthorizer: (any ProjectPackageConditionalCommitAuthorizing)? = if let transitionGate, let transitionAttempt {
                LifecycleTransitionCommitAuthorizer(gate: transitionGate, attempt: transitionAttempt)
            } else {
                nil
            }
            try await fileAccess.withAccess(to: url, intent: .autosave) { [store] coordinatedURL in
                try await store.removeOwnedRecovery(
                    at: coordinatedURL,
                    projectID: projectID,
                    expected: expected,
                    commitAuthorizer: commitAuthorizer
                )
            }
            await observer?.reached(.afterRecoveryDeletion, operation: identity)
            await record(identity, projectID, start, .success, nil)
        } catch let error as ProjectPackageError where error == .packageUnavailable {
            guard expected == nil else {
                let failure = Self.map(error)
                await record(identity, projectID, start, .failure, failure)
                throw failure
            }
            await record(identity, projectID, start, .success, nil)
            return
        } catch is CancellationError {
            await record(identity, projectID, start, .cancelled, nil)
            throw CancellationError()
        } catch {
            let failure = Self.map(error)
            await record(identity, projectID, start, .failure, failure)
            throw failure
        }
    }

    func prepareRecoveryDirectory(
        _ directory: URL,
        identity: LifecycleOperationIdentity
    ) async throws {
        do {
            try Task.checkCancellation()
            try await store.prepareRecoveryDirectory(directory)
            try Task.checkCancellation()
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw Self.map(error)
        }
    }

    func isRetiredRecoveryTombstone(
        at url: URL,
        projectID: ProjectID
    ) async throws -> Bool {
        do {
            return try await store.isRetiredRecoveryTombstone(at: url, projectID: projectID)
        } catch {
            throw Self.map(error)
        }
    }

    func recoveryURLs(
        in directory: URL,
        identity: LifecycleOperationIdentity
    ) async throws -> [RecoveryArtifactReference] {
        do {
            try Task.checkCancellation()
            guard FileManager.default.fileExists(atPath: directory.path) else { return [] }
            try await store.validateRecoveryDirectory(directory)
            try Task.checkCancellation()
            let discovered = try FileManager.default.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: [.isRegularFileKey, .isSymbolicLinkKey],
                options: [.skipsHiddenFiles]
            )
            .filter { $0.pathExtension == "siteforge-recovery" }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
            var artifacts: [RecoveryArtifactReference] = []
            for url in discovered {
                try Task.checkCancellation()
                // A canonical filename is the only safe source of the
                // expected project identity during untitled discovery.  A
                // malformed or noncanonical name is deliberately preserved
                // but cannot become a recovery candidate without an exact
                // filename-to-package identity binding.
                guard let expectedProjectID = Self.recoveryProjectID(from: url) else {
                    continue
                }
                if try await store.isRetiredRecoveryTombstone(
                    at: url,
                    projectID: expectedProjectID
                ) {
                    continue
                }
                artifacts.append(.init(url: url, expectedProjectID: expectedProjectID))
            }
            try Task.checkCancellation()
            return artifacts
        } catch is CancellationError {
            throw CancellationError()
        } catch {
            throw Self.map(error)
        }
    }

    nonisolated static func recoveryURL(for projectID: ProjectID, in directory: URL) -> URL {
        directory.appendingPathComponent("\(projectID.description).siteforge-recovery", isDirectory: false)
    }

    nonisolated private static func recoveryProjectID(from url: URL) -> ProjectID? {
        guard url.pathExtension == "siteforge-recovery" else { return nil }
        guard let projectID = ProjectID(uuidString: url.deletingPathExtension().lastPathComponent),
              url.lastPathComponent == "\(projectID.description).siteforge-recovery" else {
            return nil
        }
        return projectID
    }

    private func throwFault() throws {
        switch fault {
        case .none: break
        case .permission: throw DocumentLifecycleFailure.permissionDenied
        case .staleScope: throw DocumentLifecycleFailure.staleSecurityScope
        case .io: throw DocumentLifecycleFailure.ioFailure
        case .migrationRefusal(let refusal): throw refusal
        }
    }

    private nonisolated static func map(_ error: Error) -> DocumentLifecycleFailure {
        if let error = error as? DocumentLifecycleFailure { return error }
        if let error = error as? FileAccessFailure {
            switch error {
            case .permissionDenied: return .permissionDenied
            case .missingBookmark, .corruptBookmarkStore, .staleBookmarkRepairFailed:
                return .staleSecurityScope
            case .coordinationFailed: return .ioFailure
            }
        }
        if let error = error as? ProjectPackageError {
            switch error {
            case .fileIdentityChanged: return .externalModification
            case .unsafeFileMetadata: return .unsafeFileMetadata
            case .unsafeRecoveryArtifact: return .recoveryArtifactConflict
            case .recoveryDeletionFailed: return .recoveryDeletionFailed
            case .ioFailure, .packageUnavailable: return .ioFailure
            case .unsupportedPackageVersion, .unsupportedDocumentSchema, .incompatibleReaderVersion:
                return .incompatiblePackage
            default: return .malformedPackage
            }
        }
        if let error = error as? DocumentMigrationRefusal {
            switch error {
            case .newerSchema, .unsupportedSchema: return .incompatiblePackage
            case .malformed, .lostContent, .unstableResult: return .malformedPackage
            }
        }
        return .ioFailure
    }

    private func record(
        _ identity: LifecycleOperationIdentity,
        _ completedProjectID: ProjectID?,
        _ start: ContinuousClock.Instant,
        _ result: LifecycleResult,
        _ failure: DocumentLifecycleFailure?
    ) async {
        let duration = start.duration(to: .now).components
        let nanos = UInt64(max(0, duration.seconds)) * 1_000_000_000 + UInt64(max(0, duration.attoseconds / 1_000_000_000))
        let projectID = completedProjectID ?? identity.projectID
        await diagnostics.append(LifecycleDiagnostic(
            requirementIDs: ["SF-0301-008", "SF-0306-008", "SF-1504-008"],
            operation: identity.intent,
            sanitizedOperationID: DiagnosticStableIdentifier.sanitize(
                identity.id.rawValue.uuidString,
                domain: .lifecycleOperation,
                kind: "operation"
            ),
            sanitizedEpoch: DiagnosticStableIdentifier.sanitize(
                identity.epoch.rawValue.uuidString,
                domain: .lifecycleEpoch,
                kind: "epoch"
            ),
            sanitizedDocumentID: DiagnosticStableIdentifier.sanitize(
                identity.documentID.description,
                domain: .lifecycleDocument,
                kind: "document"
            ),
            sanitizedProjectID: DiagnosticStableIdentifier.sanitize(
                projectID.description,
                domain: .lifecycleProject,
                kind: "project"
            ),
            revision: identity.revision,
            destinationKind: identity.destination.kind,
            sanitizedDestination: identity.destination.sanitizedToken,
            durationNanoseconds: nanos,
            result: result,
            failure: failure.map(\.diagnosticCategory)
        ))
    }
}

extension DocumentLifecycleFailure {
    var diagnosticCategory: String {
        switch self {
        case .permissionDenied: "permission-denied"
        case .staleSecurityScope: "stale-security-scope"
        case .externalModification: "external-modification"
        case .conflict: "conflict"
        case .malformedPackage: "malformed-package"
        case .incompatiblePackage: "incompatible-package"
        case .malformedRecovery: "malformed-recovery"
        case .ioFailure: "io-failure"
        case .unsafeFileMetadata: "unsafe-file-metadata"
        case .recoveryArtifactConflict: "recovery-artifact-conflict"
        case .recoveryDeletionFailed: "recovery-deletion-failed"
        case .projectTooLarge: "project-too-large"
        }
    }
}

struct RecoveryCandidate: Equatable, Sendable {
    let package: ProjectPackage
    let url: URL
    let durableURL: URL?
    let history: PersistedHistoryLoadResult
    let fingerprint: PackageFingerprint
    var summary: String { "Revision \(package.document.revision), newer than the durable revision." }
}

private struct OwnedRecoveryArtifact: Equatable, Sendable {
    let projectID: ProjectID
    let fingerprint: PackageFingerprint
    /// The revision that produced these bytes orders recovery ownership even
    /// when an older autosave completes after a newer task was scheduled.
    let revision: UInt64
}

enum DestructiveDocumentTransition: String, Equatable, Sendable {
    case newDocument, openProject, revertToSaved, restoreRecovery, closeWindow

    var title: String {
        switch self {
        case .newDocument: "Save changes before creating a new project?"
        case .openProject: "Save changes before opening another project?"
        case .revertToSaved: "Save changes before reverting?"
        case .restoreRecovery: "Save changes before restoring recovery?"
        case .closeWindow: "Save changes before closing?"
        }
    }

    var consequence: String {
        switch self {
        case .newDocument: "Creating a new project"
        case .openProject: "Opening another project"
        case .revertToSaved: "Reverting to the durable project"
        case .restoreRecovery: "Restoring the recovery candidate"
        case .closeWindow: "Closing this window"
        }
    }
}

enum UnsavedChangesDecision: Equatable, Sendable { case save, discard, cancel }

struct UnsavedChangesPrompt: Identifiable, Equatable, Sendable {
    let id: UUID
    let transition: DestructiveDocumentTransition
    let documentName: String

    var message: String {
        "\(transition.consequence) will discard unsaved changes in \(documentName) unless you save them first."
    }
}

enum DocumentTransitionResult: Equatable, Sendable {
    case completed
    case cancelled
    case failed(DocumentLifecycleFailure)
}

struct DocumentLifecycleStateSnapshot: Equatable, Sendable {
    let document: CanonicalDocument
    let history: PersistedHistorySnapshot
    let projectID: ProjectID
    let fileURL: URL?
    let durableFingerprint: PackageFingerprint?
    let phase: DocumentLifecyclePhase
    let displayName: String
    let failure: DocumentLifecycleFailure?
    let recoveryCandidate: RecoveryCandidate?
    let lifecycleEpoch: LifecycleEpoch
}

private enum ReplacementAuthorization: Equatable {
    case proceed(discardingChanges: Bool)
    case cancelled
    case failed(DocumentLifecycleFailure)
}

private enum LifecycleReadOutcome: Sendable {
    case success(LoadedProject)
    case cancelled
    case failure(DocumentLifecycleFailure)
    /// SF-0309-004: an upgrade the dry run refused; the failure is the
    /// generic category, the refusal the reason shown to the user.
    case refused(DocumentLifecycleFailure, DocumentMigrationRefusal)
}

private struct StableSavePresentation: Sendable {
    let phase: DocumentLifecyclePhase
    let failure: DocumentLifecycleFailure?
}

/// OD-130 (ADR-0170): one original-byte resource staged with others for a
/// single commit boundary (`installingProjectResources`).
struct StagedProjectResource: Sendable {
    let descriptor: ProjectResourceDescriptor
    let data: Data
}

typealias SaveDestinationProvider = @MainActor (_ suggestedFilename: String) -> URL?

@MainActor
final class DocumentLifecycleController: ObservableObject {
    static let requirementIDs: Set<String> = [
        "SF-0203-004", "SF-0203-005", "SF-0203-006",
        "SF-0301-002", "SF-0301-004", "SF-0301-005", "SF-0301-006", "SF-0301-008",
        "SF-0306-001", "SF-0306-002", "SF-0306-003", "SF-0306-004", "SF-0306-005", "SF-0306-006", "SF-0306-008",
        "SF-1504-001", "SF-1504-003", "SF-1504-004", "SF-1504-006", "SF-1504-008",
        "SF-1603-004", "SF-1604-004", "SF-1702-004",
        "SF-1902-004", "SF-1902-005", "SF-1902-006",
    ]

    @Published private(set) var phase: DocumentLifecyclePhase = .clean
    @Published private(set) var displayName = "Untitled"
    @Published private(set) var failure: DocumentLifecycleFailure?
    @Published private(set) var recoveryCandidate: RecoveryCandidate?
    @Published private(set) var historyNotice: String?
    @Published private(set) var fileActionNotice: String?
    /// SF-0309: the dry-run report of the open project's upgrade (nil for a
    /// current-schema project) and a one-line status for the status bar.
    @Published private(set) var migrationReport: DocumentMigrationReport?
    @Published private(set) var migrationNotice: String?
    /// The snapshot keeping the original document, when one was kept, and
    /// whether the upgrade details sheet is open (SF-0309-002/006).
    @Published private(set) var migrationBackupID: ProjectSnapshotID?
    @Published var isMigrationDetailsPresented = false
    /// SF-0309-004: why the last open was refused. Cleared by a later
    /// failure or a successful open.
    @Published private(set) var migrationRefusal: DocumentMigrationRefusal?
    /// The refusal and its recovery step, for the status bar and VoiceOver.
    var migrationRefusalText: String? {
        migrationRefusal.map { [$0.errorDescription, $0.recoverySuggestion].compactMap { $0 }.joined(separator: " ") }
    }
    private(set) var migrationDiagnostics = BoundedDiagnosticBuffer<DocumentMigrationDiagnosticRecord>()
    var migrationDiagnosticRecords: [DocumentMigrationDiagnosticRecord] { migrationDiagnostics.snapshot() }
    /// Measured on each successful save or autosave; `nil` until the first
    /// write of the current project.
    @Published private(set) var capacity: ProjectFileCapacity?
    @Published private(set) var pendingUnsavedChangesPrompt: UnsavedChangesPrompt?
    @Published private(set) var transitionFailure: DocumentLifecycleFailure?
    @Published var isRecoveryDetailsPresented = false

    let session: DocumentSession
    let backend: DocumentLifecycleBackend
    private var project: ProjectPackage { didSet { projectGeneration &+= 1 } }
    /// Advances whenever the in-memory package (and so its resource blobs,
    /// snapshots and library records) is replaced or changed: open, Save and
    /// Save As adoption, Revert, recovery restore, external replacement,
    /// resource import/replace and snapshot/library edits. Not persisted.
    /// Main-actor caches of verified resource bytes key on it (U2, SF-1601-007).
    private(set) var projectGeneration: UInt64 = 0
    private var durableFingerprint: PackageFingerprint?
    private(set) var fileURL: URL?
    private let recoveryDirectory: URL
    private let saveDestinationProvider: SaveDestinationProvider
    private let autosaveDebouncer: any LifecycleAutosaveDebouncing
    private let clock: LifecycleClock
    private var lifecycleEpoch = LifecycleEpoch()
    private let transitionGate = LifecycleTransitionGate()
    /// A standalone recovery retirement holds the same final-commit gate used
    /// by destructive transitions.  It is deliberately separate from the
    /// UI-operation identity: a new document transition must be able to
    /// invalidate the filesystem exchange before it adopts another document.
    private var activeRecoveryRetirementAttempt: LifecycleOperationID?
    /// A lifecycle epoch scopes background work once an adoption boundary is
    /// active. This separate attempt token also scopes the asynchronous
    /// authorization/cleanup period *before* that boundary. Without it, an
    /// older Open/Restore could resume after an awaited cleanup and adopt over
    /// a newer user-requested transition.
    private var activeTransitionAttempt: LifecycleOperationID?
    private var autosaveTask: Task<Void, Never>?
    private var activeSaveTask: Task<Bool, Never>?
    private var activeReadTask: Task<LifecycleReadOutcome, Never>?
    private var activeReadOperation: LifecycleOperationIdentity?
    private var activeSaveOperation: LifecycleOperationIdentity?
    private var autosaveOperation: LifecycleOperationIdentity?
    private var activeRecoveryOperation: LifecycleOperationIdentity?
    /// The exact recovery artifact written for the document currently hosted
    /// by this scene. It is the only artifact an autosave may conditionally
    /// replace or a durable save may retire.
    private var currentRecoveryArtifact: OwnedRecoveryArtifact?
    /// The separately presented recovery candidate. At launch this can belong
    /// to a different untitled project than the blank document in this scene,
    /// so it must never share the current document's ownership proof.
    private var candidateRecoveryArtifact: OwnedRecoveryArtifact?
    private var observing = false
    private var hasUnsavedChanges = false
    private var observation: AnyCancellable?
    private var allowNextClose = false
    private var pendingDecisionContinuation: CheckedContinuation<UnsavedChangesDecision, Never>?
    private var filePresenter: ProjectFilePresenter?

    init(
        session: DocumentSession,
        backend: DocumentLifecycleBackend = DocumentLifecycleBackend(),
        recoveryDirectory: URL = DocumentLifecycleController.defaultRecoveryDirectory,
        saveDestinationProvider: @escaping SaveDestinationProvider = DocumentLifecycleController.nativeSaveDestination,
        autosaveDebouncer: any LifecycleAutosaveDebouncing = ContinuousLifecycleAutosaveDebouncer(),
        clock: LifecycleClock = .continuous
    ) {
        self.session = session
        self.backend = backend
        self.recoveryDirectory = recoveryDirectory
        self.saveDestinationProvider = saveDestinationProvider
        self.autosaveDebouncer = autosaveDebouncer
        self.clock = clock
        let now = ProjectTimestamp(date: clock.now())
        project = ProjectPackage(createdAt: now, document: session.document)
        observation = session.$document.dropFirst().sink { [weak self] document in
            self?.documentDidChange(document)
        }
        session.commitGuard = { [weak self] old, new in
            try self?.checkLibraryCopies(from: old, to: new)
        }
    }

    var isModified: Bool { hasUnsavedChanges }
    var title: String { displayName + (isModified ? " — Edited" : "") }
    var statusText: String {
        switch phase {
        case .clean: fileURL == nil ? "Not saved yet" : "Saved"
        case .modified: "Modified"
        case .saving: "Saving…"
        case .autosaving: "Autosaving recovery…"
        case .failed: migrationRefusalText ?? failure?.localizedDescription ?? "Save failed"
        case .conflicted: failure?.localizedDescription ?? "File conflict"
        case .recovered: "Recovered — save to make durable"
        }
    }
    // Recovery autosave is not a durable save. The native Save command must
    // remain available while recovery runs: save() already cancels and drains
    // that work before committing. Disabling it can freeze a disabled menu
    // snapshot for the duration of AppKit menu tracking.
    var canSave: Bool { (fileURL == nil || isModified) && phase != .saving }
    var canRevert: Bool { fileURL != nil && isModified && phase != .saving && phase != .autosaving }
    var canRestoreRecovery: Bool {
        guard let recoveryCandidate else { return false }
        return fileURL == nil || recoveryCandidate.package.document.revision > project.document.revision
    }
    var currentProjectID: ProjectID { project.projectID }

    func resolveAuthorizedProject(bookmarkKey: String) async throws -> URL {
        try await backend.resolveAuthorizedProject(bookmarkKey: bookmarkKey)
    }

    /// Stages original bytes and the canonical asset command as one in-memory
    /// commit boundary. If validation or command execution rejects the asset,
    /// the prior package snapshot is restored so failed import/replace cannot
    /// leave an orphaned resource member behind.
    func installingProjectResource<Result>(
        _ descriptor: ProjectResourceDescriptor,
        data: Data,
        perform mutation: () throws -> Result
    ) throws -> Result {
        try installingProjectResources([.init(descriptor: descriptor, data: data)], perform: mutation)
    }

    /// OD-130 (ADR-0170): several resources and one mutation as one commit
    /// boundary. Every blob is staged first; if staging, validation or the
    /// command fails, the prior package is restored, so a refused batch leaves
    /// no orphaned resource member behind and the document is unchanged.
    func installingProjectResources<Result>(
        _ resources: [StagedProjectResource],
        perform mutation: () throws -> Result
    ) throws -> Result {
        // A durable save will adopt its earlier package snapshot on return.
        // Keep a competing import from committing an asset without its bytes.
        guard resources.isEmpty || activeSaveOperation == nil else { throw ProjectResourceError.saveInProgress }
        let prior = project
        do {
            var staged = project
            for resource in resources {
                staged = try staged.withResource(resource.descriptor, data: resource.data)
            }
            project = staged
            return try mutation()
        } catch {
            project = prior
            throw error
        }
    }

    func projectResourceData(for resourceID: ResourceID) throws -> Data {
        guard let index = try ProjectResourceIndex.decode(from: project),
              let descriptor = index.resources.first(where: { $0.id == resourceID }) else {
            throw ProjectResourceError.missingBlob
        }
        return try project.resourceData(for: descriptor)
    }

    /// Immutable package bytes may be validated and decoded by a build worker
    /// without retaining the main-actor lifecycle or granting filesystem access.
    func staticBuildResourceSnapshot() -> ProjectPackage { project }

    func projectResourceDescriptor(for resourceID: ResourceID) throws -> ProjectResourceDescriptor {
        guard let index = try ProjectResourceIndex.decode(from: project),
              let descriptor = index.resources.first(where: { $0.id == resourceID }) else {
            throw ProjectResourceError.missingBlob
        }
        return descriptor
    }

    // MARK: Local named snapshots (OD-043, SF-1301, ADR-0038)

    /// Snapshots are optional members of the in-memory project package, like
    /// resource changes: they become durable with the next save or Save As.
    private(set) var snapshotDiagnostics = BoundedDiagnosticBuffer<ProjectSnapshotDiagnosticRecord>()
    var snapshotDiagnosticRecords: [ProjectSnapshotDiagnosticRecord] { snapshotDiagnostics.snapshot() }

    func projectSnapshots() throws -> [ProjectSnapshotEntry] {
        try ProjectSnapshots.list(in: project, documentID: session.document.id)
    }

    @discardableResult
    func createProjectSnapshot(named name: String) throws -> ProjectSnapshotEntry {
        try performSnapshotOperation(.create, snapshotID: nil) {
            let created = try ProjectSnapshots.creating(named: name, from: session.document, in: project,
                                                        at: ProjectTimestamp(date: clock.now()))
            project = created.package
            noteSnapshotsChanged()
            return created.entry
        }
    }

    func renameProjectSnapshot(_ id: ProjectSnapshotID, to name: String) throws {
        try performSnapshotOperation(.rename, snapshotID: id) {
            project = try ProjectSnapshots.renaming(id, to: name, documentID: session.document.id, in: project)
            noteSnapshotsChanged()
        }
    }

    func deleteProjectSnapshot(_ id: ProjectSnapshotID) throws {
        try performSnapshotOperation(.delete, snapshotID: id) {
            project = try ProjectSnapshots.deleting(id, documentID: session.document.id, in: project)
            if id == migrationBackupID { forgetMigrationBackup() }
            noteSnapshotsChanged()
        }
    }

    /// Recovery action for damaged or foreign snapshot storage.
    func deleteAllProjectSnapshots() throws {
        try performSnapshotOperation(.deleteAll, snapshotID: nil) {
            let cleared = ProjectSnapshots.removingAll(in: project)
            guard cleared != project else { throw ProjectSnapshotError.notFound }
            project = cleared
            if migrationBackupID != nil { forgetMigrationBackup() }
            noteSnapshotsChanged()
        }
    }

    /// SF-0309-004 / SF-1301-004: once the snapshot keeping the upgrade's
    /// original is deleted, Restore Original is no longer offered and the
    /// notice stops saying the original was kept.
    private func forgetMigrationBackup() {
        migrationBackupID = nil
        if let report = migrationReport {
            migrationNotice = "Upgraded from schema \(report.sourceSchemaVersion); the kept original snapshot was deleted"
        }
    }

    /// Restores a snapshot as one new undoable transaction; the current head
    /// is never deleted. With `keepingCurrentAs`, the current document is first
    /// kept as a named snapshot; if either step fails, nothing changes.
    func restoreProjectSnapshot(_ id: ProjectSnapshotID, keepingCurrentAs keepName: String? = nil) throws {
        try performSnapshotOperation(.restore, snapshotID: id) {
            let current = session.document
            let snapshot = try ProjectSnapshots.document(for: id, documentID: current.id, in: project)
            // Opening a package retains descriptors even when the sidecar
            // is missing. Only blobs verified on attachment or installation
            // can bring an absent asset back into the live document.
            let attachedBlobs = Set(project.optionalMembers.lazy.filter { $0.role == .resource }.map(\.path))
            let attachedResources = (try? ProjectResourceIndex.decode(from: project)).map { index in
                ProjectResourceIndex(resources: index.resources.filter {
                    attachedBlobs.contains(ProjectResourceIndex.blobMemberPath(for: $0.sha256))
                })
            }
            let command = try ProjectSnapshots.restoreCommand(
                to: snapshot, from: current, resources: attachedResources)
            let prior = project
            if let keepName {
                project = try ProjectSnapshots.creating(named: keepName, from: current, in: project,
                                                        at: ProjectTimestamp(date: clock.now())).package
            }
            do {
                try session.execute(command)
            } catch {
                project = prior
                throw error
            }
            if keepName != nil { noteSnapshotsChanged() }
        }
    }

    // MARK: Automatic snapshots (OD-050a, ADR-0169)
    // Optional package members like named snapshots. Save records them (see
    // `save`); the setting and deletions become durable with the next Save.

    /// Shown once per session when Save had no room for an automatic snapshot.
    private var hasReportedAutomaticSnapshotSkip = false

    /// Oldest first.
    func automaticProjectSnapshots() throws -> [ProjectSnapshotEntry] {
        try ProjectAutoSnapshots.list(in: project, documentID: session.document.id)
    }

    /// The per-project setting (OD-050a D1 A); off by default.
    var automaticSnapshotsEnabled: Bool {
        ProjectAutoSnapshots.isEnabled(in: project, documentID: session.document.id)
    }

    func setAutomaticSnapshotsEnabled(_ enabled: Bool) throws {
        try performSnapshotOperation(.setAutomatic, snapshotID: nil) {
            let updated = try ProjectAutoSnapshots.settingEnabled(enabled, documentID: session.document.id, in: project)
            guard updated.optionalMembers != project.optionalMembers else { return }
            project = updated
            noteSnapshotsChanged()
        }
    }

    func deleteAutomaticProjectSnapshot(_ id: ProjectSnapshotID) throws {
        try performSnapshotOperation(.deleteAutomatic, snapshotID: id) {
            project = try ProjectAutoSnapshots.deleting(id, documentID: session.document.id, in: project)
            noteSnapshotsChanged()
        }
    }

    /// Keeps the setting. For damaged or foreign automatic storage it is the
    /// recovery action (the storage and its setting are removed).
    func deleteAllAutomaticProjectSnapshots() throws {
        try performSnapshotOperation(.deleteAllAutomatic, snapshotID: nil) {
            let cleared = ProjectAutoSnapshots.removingAll(documentID: session.document.id, in: project)
            guard cleared.optionalMembers != project.optionalMembers else { throw ProjectSnapshotError.notFound }
            project = cleared
            noteSnapshotsChanged()
        }
    }

    /// Moves an automatic snapshot into the named list (named limits apply).
    @discardableResult
    func keepAutomaticProjectSnapshot(_ id: ProjectSnapshotID, asNamed name: String) throws -> ProjectSnapshotEntry {
        try performSnapshotOperation(.keep, snapshotID: id) {
            let kept = try ProjectAutoSnapshots.keepingAsNamed(id, named: name, documentID: session.document.id, in: project)
            project = kept.package
            noteSnapshotsChanged()
            return kept.entry
        }
    }

    /// SF-1301-008: value-free records for what Save did with automatic
    /// snapshots (skips that are the normal case are not recorded).
    private func noteAutomaticSnapshotRecording(
        _ recording: ProjectAutoSnapshots.Recording,
        saved: Bool,
        durationNanoseconds: UInt64
    ) {
        if saved, recording.skipped == .tooLarge, !hasReportedAutomaticSnapshotSkip {
            hasReportedAutomaticSnapshotSkip = true
            fileActionNotice = ProjectAutoSnapshots.tooLargeNotice
        }
        guard recording.entry != nil || recording.skipped == .tooLarge || recording.skipped == .unreadable else { return }
        let recorded = saved && recording.entry != nil
        snapshotDiagnostics.append(ProjectSnapshotDiagnosticRecord(
            requirementID: "SF-1301-008",
            operation: .automatic,
            sanitizedSnapshotID: recording.entry.map {
                DiagnosticStableIdentifier.sanitize($0.id.description, domain: .projectPackage, kind: "snapshot")
            },
            durationNanoseconds: durationNanoseconds,
            result: recorded ? .success : .failure,
            failureCategory: recorded ? nil : (saved ? recording.skipped?.rawValue : "save-not-completed")
        ))
        guard recorded, !recording.pruned.isEmpty else { return }
        snapshotDiagnostics.append(ProjectSnapshotDiagnosticRecord(
            requirementID: "SF-1301-008", operation: .prune, sanitizedSnapshotID: nil,
            durationNanoseconds: 0, result: .success, failureCategory: nil
        ))
    }

    @discardableResult
    private func performSnapshotOperation<Result>(
        _ operation: ProjectSnapshotOperation,
        snapshotID: ProjectSnapshotID?,
        _ body: () throws -> Result
    ) throws -> Result {
        let started = ContinuousClock.now
        func recordSnapshotDiagnostic(_ error: Error?) {
            let elapsed = started.duration(to: .now)
            let nanoseconds = UInt64(max(0, elapsed.components.seconds)) * 1_000_000_000
                + UInt64(max(0, elapsed.components.attoseconds / 1_000_000_000))
            snapshotDiagnostics.append(ProjectSnapshotDiagnosticRecord(
                requirementID: "SF-1301-008",
                operation: operation,
                sanitizedSnapshotID: snapshotID.map {
                    DiagnosticStableIdentifier.sanitize($0.description, domain: .projectPackage, kind: "snapshot")
                },
                durationNanoseconds: nanoseconds,
                result: error == nil ? .success : .failure,
                failureCategory: error.map { ($0 as? ProjectSnapshotError)?.diagnosticCategory ?? "command" }
            ))
        }
        do {
            guard activeSaveOperation == nil, activeReadOperation == nil, activeTransitionAttempt == nil,
                  phase != .saving else {
                throw ProjectSnapshotError.unavailable
            }
            let result = try body()
            recordSnapshotDiagnostic(nil)
            return result
        } catch {
            recordSnapshotDiagnostic(error)
            throw error
        }
    }

    // MARK: Shared component libraries (OD-046, SF-0906, ADR-0041)
    // The library record is an optional package member, like snapshots; the
    // copied definitions and tokens are ordinary document content changed by
    // one command each, so Undo reverts an import or update.

    private(set) var libraryDiagnostics = BoundedDiagnosticBuffer<ComponentLibraryDiagnosticRecord>()
    var libraryDiagnosticRecords: [ComponentLibraryDiagnosticRecord] { libraryDiagnostics.snapshot() }
    private var libraryGuardBypassed = false
    private var libraryProtectionCache: (
        documentID: DocumentID, members: [ProjectPackageMember], protection: ComponentLibraryProtection
    )?

    func componentLibraryIndex() throws -> ComponentLibraryIndex? {
        try ComponentLibraries.index(in: project, documentID: session.document.id)
    }

    /// The package members holding library records. Cheap to compare, so the
    /// workspace re-reads library damage after Revert or reopening a project
    /// with the same document identity (SF-0906-004, R5-F4).
    var componentLibraryRecordMembers: [ProjectPackageMember] {
        project.optionalMembers.filter { $0.path.hasPrefix(ComponentLibraryIndex.memberPrefix) }
    }

    func componentLibraryRows() throws -> [ComponentLibraryRow] {
        ComponentLibraries.rows(try componentLibraryIndex(), in: session.document)
    }

    /// Builds the library file, hands it to `write`, and only then records the
    /// published version. A failed write changes nothing.
    @discardableResult
    func exportComponentLibrary(
        named name: String,
        version: ComponentLibraryVersion,
        write: (Data) throws -> Void
    ) throws -> ComponentLibraryFile {
        try performLibraryOperation(.export, libraryID: nil) {
            // OD-050c: images and project fonts the components use travel (version 2 file).
            let result = try ComponentLibraries.exporting(named: name, version: version, from: session.document,
                                                          in: project, at: ProjectTimestamp(date: clock.now()),
                                                          includingResources: true)
            do { try write(result.data) }
            catch { throw ComponentLibraryError.writeFailed }
            project = result.package
            noteSnapshotsChanged()
            return result.file
        }
    }

    /// Adds the library as a read-only copy in one undoable command.
    @discardableResult
    func importComponentLibrary(_ data: Data) throws -> ComponentLibraryImport {
        try performLibraryOperation(.import, libraryID: nil) {
            let (file, content) = try ComponentLibraries.reading(data)
            let result = try ComponentLibraries.importing(file, content, into: session.document, package: project,
                                                          at: ProjectTimestamp(date: clock.now()))
            // OD-050c: carried files are staged with the command as one commit boundary.
            let staged = try ComponentLibraries.resourcesToInstall(content, into: session.document)
                .map { StagedProjectResource(descriptor: $0.descriptor, data: $0.data) }
            var package = result.package
            for resource in staged { package = try package.withResource(resource.descriptor, data: resource.data) }
            _ = try installingProjectResources(staged) { try session.execute(result.command) }
            project = package
            noteSnapshotsChanged()
            return result.record
        }
    }

    func previewComponentLibraryUpdate(_ data: Data) throws -> ComponentLibraryUpdatePreview {
        try performLibraryOperation(.previewUpdate, libraryID: nil) {
            let (file, content) = try ComponentLibraries.reading(data)
            return try ComponentLibraries.previewingUpdate(file, content, in: session.document, package: project)
        }
    }

    /// Replaces the library's items with the file's version in one undoable
    /// command (the only edit the read-only rule lets through).
    func updateComponentLibrary(_ data: Data) throws {
        try performLibraryOperation(.update, libraryID: nil) {
            let (file, content) = try ComponentLibraries.reading(data)
            let result = try ComponentLibraries.updating(file, content, in: session.document, package: project)
            let staged = try ComponentLibraries.resourcesToInstall(content, into: session.document)
                .map { StagedProjectResource(descriptor: $0.descriptor, data: $0.data) }
            var package = result.package
            for resource in staged { package = try package.withResource(resource.descriptor, data: resource.data) }
            if let command = result.command {
                libraryGuardBypassed = true
                defer { libraryGuardBypassed = false }
                _ = try installingProjectResources(staged) { try session.execute(command) }
            }
            project = package
            noteSnapshotsChanged()
        }
    }

    /// The items stay as ordinary editable content and stop receiving updates.
    func detachComponentLibrary(_ id: ComponentLibraryID) throws {
        try performLibraryOperation(.detach, libraryID: id) {
            project = try ComponentLibraries.detaching(id, documentID: session.document.id, in: project)
            noteSnapshotsChanged()
        }
    }

    /// Recovery action for damaged or foreign library records.
    func removeAllComponentLibraryRecords() throws {
        try performLibraryOperation(.removeAll, libraryID: nil) {
            let cleared = ComponentLibraries.removingAll(in: project)
            guard cleared != project else { throw ComponentLibraryError.notImported }
            project = cleared
            noteSnapshotsChanged()
        }
    }

    /// Installed as the session's commit guard in `init`; reads the current
    /// package, so it follows open, revert and Save As without re-installing.
    /// SF-0906-004/005: a project without library records edits normally;
    /// damaged, unsupported or foreign records keep every component definition
    /// and color token protected until Remove All Library Records (audit finding 5).
    private func checkLibraryCopies(from old: CanonicalDocument, to new: CanonicalDocument) throws {
        guard !libraryGuardBypassed else { return }
        let members = project.optionalMembers.filter { $0.path.hasPrefix(ComponentLibraryIndex.memberPrefix) }
        guard !members.isEmpty else { return }
        let protection: ComponentLibraryProtection
        if let cache = libraryProtectionCache, cache.documentID == old.id, cache.members == members {
            protection = cache.protection
        } else {
            protection = ComponentLibraries.protection(in: project, documentID: old.id)
            libraryProtectionCache = (old.id, members, protection)
        }
        if let message = ComponentLibraries.readOnlyViolationMessage(from: old, to: new, under: protection) {
            throw CommandExecutionError.disabled(message)
        }
    }

    @discardableResult
    private func performLibraryOperation<Result>(
        _ operation: ComponentLibraryOperation,
        libraryID: ComponentLibraryID?,
        _ body: () throws -> Result
    ) throws -> Result {
        let started = ContinuousClock.now
        func recordLibraryDiagnostic(_ error: Error?) {
            let elapsed = started.duration(to: .now)
            let nanoseconds = UInt64(max(0, elapsed.components.seconds)) * 1_000_000_000
                + UInt64(max(0, elapsed.components.attoseconds / 1_000_000_000))
            libraryDiagnostics.append(ComponentLibraryDiagnosticRecord(
                requirementID: "SF-0906-008",
                operation: operation,
                sanitizedLibraryID: libraryID.map {
                    DiagnosticStableIdentifier.sanitize($0.description, domain: .projectPackage, kind: "component-library")
                },
                durationNanoseconds: nanoseconds,
                result: error == nil ? .success : .failure,
                failureCategory: error.map { ($0 as? ComponentLibraryError)?.diagnosticCategory ?? "command" }
            ))
        }
        do {
            guard activeSaveOperation == nil, activeReadOperation == nil, activeTransitionAttempt == nil,
                  phase != .saving else {
                throw ComponentLibraryError.unavailable
            }
            let result = try body()
            recordLibraryDiagnostic(nil)
            return result
        } catch {
            recordLibraryDiagnostic(error)
            throw error
        }
    }

    /// SF-0309-004: keeps the stored original as a named snapshot before the
    /// upgraded document can replace it on the next save. The snapshot lives in
    /// the in-memory project until then, so closing without saving leaves the
    /// file exactly as it was; after saving it is restorable from Snapshots.
    private func adoptMigration(_ migration: DocumentMigrationCandidate?) {
        migrationReport = migration?.report
        migrationNotice = nil
        migrationBackupID = nil
        migrationRefusal = nil
        isMigrationDetailsPresented = false
        guard let migration, migration.report.needsMigration else { return }
        let report = migration.report
        migrationDiagnostics.append(DocumentMigrationDiagnosticRecord(
            requirementID: "SF-0309-008", operation: .dryRun,
            sourceSchemaVersion: report.sourceSchemaVersion, targetSchemaVersion: report.targetSchemaVersion,
            durationNanoseconds: migration.dryRunNanoseconds, failureCategory: nil))
        let started = ContinuousClock.now
        var failureCategory: String?
        do {
            let backup = try ProjectSnapshots.creatingMigrationBackup(
                of: migration.sourceDocument, schemaVersion: report.sourceSchemaVersion,
                documentID: session.document.id, in: project, at: ProjectTimestamp(date: clock.now())
            )
            project = backup.package
            migrationBackupID = backup.entry.id
            migrationNotice = "Upgraded from schema \(report.sourceSchemaVersion); original kept as a snapshot"
        } catch {
            failureCategory = (error as? ProjectSnapshotError)?.diagnosticCategory ?? "backup"
            migrationNotice = "Upgraded from schema \(report.sourceSchemaVersion); no backup kept, use Save As to keep the original"
        }
        // Review R21-F1 (OD-167): imported library copies whose Design padding
        // the upgrade converted keep their "Current" status.
        if report.sourceSchemaVersion < CanonicalInnerSpacing.documentSchema {
            project = ComponentLibraries.recordingUpgradedDigests(in: project, legacyDocument: migration.sourceDocument)
        }
        let elapsed = started.duration(to: .now).components
        let nanoseconds = UInt64(max(0, elapsed.seconds)) * 1_000_000_000
            + UInt64(max(0, elapsed.attoseconds / 1_000_000_000))
        migrationDiagnostics.append(DocumentMigrationDiagnosticRecord(
            requirementID: "SF-0309-008", operation: .backup,
            sourceSchemaVersion: report.sourceSchemaVersion, targetSchemaVersion: report.targetSchemaVersion,
            durationNanoseconds: nanoseconds, failureCategory: failureCategory))
    }

    private func noteSnapshotsChanged() {
        phase = .modified; failure = nil; hasUnsavedChanges = true
    }

    var stateSnapshot: DocumentLifecycleStateSnapshot {
        DocumentLifecycleStateSnapshot(
            document: session.document,
            history: session.historySnapshot(),
            projectID: project.projectID,
            fileURL: fileURL,
            durableFingerprint: durableFingerprint,
            phase: phase,
            displayName: displayName,
            failure: failure,
            recoveryCandidate: recoveryCandidate,
            lifecycleEpoch: lifecycleEpoch
        )
    }

    var currentLifecycleEpoch: LifecycleEpoch { lifecycleEpoch }
    var hasPendingAutosaveWork: Bool { autosaveTask != nil || autosaveOperation != nil }

    static var productionRecoveryDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base.appendingPathComponent("SiteForge/Recovery", isDirectory: true)
    }

    static var defaultRecoveryDirectory: URL {
        DebugTestComposition.current().value(after: "-SiteForgeRecoveryDirectory")
            .map { URL(fileURLWithPath: $0, isDirectory: true) }
            ?? productionRecoveryDirectory
    }

    static func nativeSaveDestination(suggestedFilename: String) -> URL? {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.siteForgeProject]
        panel.nameFieldStringValue = suggestedFilename
        panel.message = "Save an atomic SiteForge project package."
        return panel.runModal() == .OK ? panel.url : nil
    }

    @discardableResult
    func requestNewDocument(_ document: CanonicalDocument = ProjectCreation.blank(),
                            resourceMembers: [ProjectPackageMember] = []) async -> DocumentTransitionResult {
        // Validate the complete creation selection before authorization or a
        // document boundary. A malformed local template therefore cannot
        // disturb the current document, history, recovery ownership, or file
        // URL even if a caller reaches this API outside the launch surface.
        do {
            try document.validate()
        } catch {
            return .failed(.malformedPackage)
        }
        let attempt = beginTransitionAttempt()
        defer { finishTransitionAttempt(attempt) }
        if !resourceMembers.isEmpty {
            do { try await backend.validateCreationResources(document: document, members: resourceMembers) }
            catch is CancellationError { return .cancelled }
            catch { return .failed(.malformedPackage) }
            guard transitionStillMatches(attempt) else { return .cancelled }
        }
        let previousProjectID = project.projectID
        switch await authorize(.newDocument) {
        case .cancelled:
            finishTransitionAttempt(attempt)
            return .cancelled
        case .failed(let error):
            guard transitionStillMatches(attempt) else { return .cancelled }
            finishTransitionAttempt(attempt)
            return .failed(error)
        case .proceed(let discarding):
            guard transitionStillMatches(attempt) else { return .cancelled }
            let previousRecovery = currentRecoveryArtifact
            if discarding, let previousRecovery, previousRecovery.projectID == previousProjectID,
               !(await removeRecovery(previousRecovery, transitionAttempt: attempt)) {
                guard transitionStillMatches(attempt) else { return .cancelled }
                finishTransitionAttempt(attempt)
                return .failed(failure ?? .recoveryDeletionFailed)
            }
            guard transitionStillMatches(attempt) else { return .cancelled }
            let boundary = await beginDocumentBoundary()
            guard transitionStillMatches(attempt), lifecycleEpoch == boundary else { return .cancelled }
            do {
                try establishNewDocument(document, resourceMembers: resourceMembers)
            } catch {
                // Through setFailure, so an earlier upgrade refusal text is cleared.
                setFailure(.malformedPackage)
                finishTransitionAttempt(attempt)
                return .failed(.malformedPackage)
            }
            finishTransitionAttempt(attempt)
            return .completed
        }
    }

    private func establishNewDocument(_ document: CanonicalDocument, resourceMembers: [ProjectPackageMember]) throws {
        stopPresentingDurableFile()
        observing = true
        do {
            try session.establishBaseline(document)
        } catch {
            observing = false
            throw error
        }
        observing = false
        let now = ProjectTimestamp(date: clock.now())
        project = ProjectPackage(createdAt: now, document: document, optionalMembers: resourceMembers)
        currentRecoveryArtifact = nil
        candidateRecoveryArtifact = nil
        fileURL = nil; durableFingerprint = nil; displayName = "Untitled"; capacity = nil
        failure = nil; recoveryCandidate = nil; phase = .clean; hasUnsavedChanges = false
        historyNotice = nil; transitionFailure = nil
        migrationReport = nil; migrationNotice = nil; migrationBackupID = nil; migrationRefusal = nil
        isMigrationDetailsPresented = false
    }

    @discardableResult
    func requestOpen(
        _ url: URL,
        userSelected: Bool = false,
        progress: (@Sendable (ProjectLoadUpdate) async -> Void)? = nil
    ) async -> DocumentTransitionResult {
        let attempt = beginTransitionAttempt()
        defer { finishTransitionAttempt(attempt) }
        switch await authorize(.openProject) {
        case .cancelled:
            finishTransitionAttempt(attempt)
            return .cancelled
        case .failed(let error):
            guard transitionStillMatches(attempt) else { return .cancelled }
            finishTransitionAttempt(attempt)
            return .failed(error)
        case .proceed(let discarding):
            guard transitionStillMatches(attempt) else { return .cancelled }
            if userSelected {
                do { try await backend.authorizeUserSelection(url) }
                catch let error as DocumentLifecycleFailure {
                    guard transitionStillMatches(attempt) else { return .cancelled }
                    setFailure(error)
                    finishTransitionAttempt(attempt)
                    return .failed(error)
                } catch {
                    guard transitionStillMatches(attempt) else { return .cancelled }
                    setFailure(.permissionDenied)
                    finishTransitionAttempt(attempt)
                    return .failed(.permissionDenied)
                }
            }
            guard transitionStillMatches(attempt) else { return .cancelled }
            // Do not delete a valid recovery until the incoming project has
            // been completely read and validated. A malformed Open must leave
            // the prior canonical document *and* its recovery artifact intact.
            let recoveryToDiscard = discarding ? currentRecoveryArtifact : nil
            let boundary = await beginDocumentBoundary()
            guard transitionStillMatches(attempt), lifecycleEpoch == boundary else { return .cancelled }
            let result = await loadAndAdopt(
                url,
                intent: .open,
                recoveryToDiscardAfterValidation: recoveryToDiscard,
                transitionAttempt: attempt,
                progress: progress
            )
            finishTransitionAttempt(attempt)
            return result
        }
    }

    private func loadAndAdopt(
        _ url: URL,
        intent: LifecycleOperationIntent,
        recoveryToDiscardAfterValidation: OwnedRecoveryArtifact? = nil,
        transitionAttempt: LifecycleOperationID,
        progress: (@Sendable (ProjectLoadUpdate) async -> Void)? = nil
    ) async -> DocumentTransitionResult {
        guard transitionStillMatches(transitionAttempt) else { return .cancelled }
        let identity = makeOperation(
            intent: intent,
            destination: .file(url, kind: .source)
        )
        let readTask = Task<LifecycleReadOutcome, Never> { [backend] in
            do {
                return .success(try await backend.read(from: url, identity: identity, progress: progress))
            } catch is CancellationError {
                return .cancelled
            } catch let error as DocumentLifecycleFailure {
                if let refusal = await backend.takeMigrationRefusal(for: identity.id) { return .refused(error, refusal) }
                return .failure(error)
            } catch {
                return .failure(.ioFailure)
            }
        }
        activeReadTask = readTask
        activeReadOperation = identity
        let outcome = await withTaskCancellationHandler {
            await readTask.value
        } onCancel: {
            readTask.cancel()
        }
        guard activeReadOperation == identity, transitionStillMatches(transitionAttempt) else {
            // A newer boundary may already own the active read slot. Clear
            // only this operation's completed bookkeeping; never disturb the
            // newer operation's task or identity.
            if activeReadOperation == identity {
                activeReadTask = nil
                activeReadOperation = nil
            }
            return .cancelled
        }
        activeReadTask = nil
        activeReadOperation = nil

        guard operationStillMatches(identity, requireRevision: true),
              transitionStillMatches(transitionAttempt),
              !Task.isCancelled else {
            return .cancelled
        }

        switch outcome {
        case .success(let loaded):
            // This is the last point at which a rejected cleanup can preserve
            // the complete old document/recovery state. Only a validated
            // incoming package is allowed to reach this conditional cleanup.
            if let recoveryToDiscardAfterValidation,
               !(await removeRecovery(recoveryToDiscardAfterValidation, transitionAttempt: transitionAttempt)) {
                guard transitionStillMatches(transitionAttempt) else { return .cancelled }
                return .failed(failure ?? .recoveryDeletionFailed)
            }
            guard transitionStillMatches(transitionAttempt) else { return .cancelled }
            let adoptionBoundary = await beginDocumentBoundary()
            guard transitionStillMatches(transitionAttempt), lifecycleEpoch == adoptionBoundary else {
                return .cancelled
            }
            observing = true
            do {
                try session.establishBaseline(loaded.package.document)
                switch loaded.history {
                case .restored(let snapshot):
                    try session.installValidatedHistory(snapshot)
                    historyNotice = nil
                case .cleanBaseline(let reason):
                    historyNotice = reason.localizedDescription
                }
            } catch {
                observing = false
                setFailure(.malformedPackage)
                return .failed(.malformedPackage)
            }
            observing = false
            project = loaded.package; fileURL = loaded.sourceURL; durableFingerprint = loaded.fingerprint
            capacity = loaded.capacity
            adoptMigration(loaded.migration)
            displayName = loaded.sourceURL.deletingPathExtension().lastPathComponent
            startPresentingDurableFile(loaded.sourceURL)
            failure = nil; phase = .clean; hasUnsavedChanges = false
            await progress?(.checkingRecovery)
            guard transitionStillMatches(transitionAttempt) else { return .cancelled }
            await findRecoveryCandidate(transitionAttempt: transitionAttempt)
            guard transitionStillMatches(transitionAttempt) else { return .cancelled }
            transitionFailure = nil
            return .completed
        case .cancelled:
            return .cancelled
        case .failure(let error):
            guard transitionStillMatches(transitionAttempt) else { return .cancelled }
            setFailure(error)
            return .failed(error)
        case .refused(let error, let refusal):
            guard transitionStillMatches(transitionAttempt) else { return .cancelled }
            setFailure(error)
            migrationRefusal = refusal
            return .failed(error)
        }
    }

    @discardableResult func save(to destination: URL? = nil, userSelected: Bool = false) async -> Bool {
        fileActionNotice = nil
        let invocationEpoch = lifecycleEpoch
        await cancelAndDrainAutosave()
        if let priorSave = activeSaveTask {
            _ = await priorSave.value
        }
        await cancelAndDrainAutosave()
        // A drained autosave may have been cancelled after it published
        // `.autosaving`; nothing is autosaving now, so never capture or
        // restore that transient phase (same rule as a transition boundary).
        if phase == .autosaving, autosaveTask == nil {
            phase = hasUnsavedChanges ? .modified : .clean
        }
        guard lifecycleEpoch == invocationEpoch, !Task.isCancelled else { return false }
        guard let target = destination ?? fileURL else { return false }
        if userSelected {
            do { try await backend.authorizeUserSelection(target) }
            catch let error as DocumentLifecycleFailure { setFailure(error); return false }
            catch { setFailure(.permissionDenied); return false }
        }
        session.endCoalescing()
        let snapshot = session.document
        let historySnapshot = session.historySnapshot()
        let now = ProjectTimestamp(date: clock.now())
        // OD-050a (ADR-0169): a due automatic snapshot travels in the written
        // package only. `project` adopts it with the rest of the package when
        // the write succeeds (performSave); a failed or cancelled save leaves
        // `project` as it was. Recording never fails the save.
        let recordingStarted = ContinuousClock.now
        let automatic = ProjectAutoSnapshots.recordingIfDue(document: snapshot, in: project, at: now)
        let recordingElapsed = recordingStarted.duration(to: .now).components
        let recordingNanoseconds = UInt64(max(0, recordingElapsed.seconds)) * 1_000_000_000
            + UInt64(max(0, recordingElapsed.attoseconds / 1_000_000_000))
        let package = ProjectPackage(projectID: project.projectID, createdAt: project.createdAt, modifiedAt: now,
                                     document: snapshot, optionalMembers: automatic.package.optionalMembers,
                                     compatibility: project.compatibility)
        let intent: LifecycleOperationIntent = destination == nil ? .save : .saveAs
        let identity = makeOperation(
            intent: intent,
            destination: .file(target, kind: .durable),
            revision: snapshot.revision
        )
        let expected = (destination == nil || target == fileURL) ? durableFingerprint : nil
        let stablePresentation = StableSavePresentation(phase: phase, failure: failure)
        // Claim the operation before creating the unstructured task. A task
        // inherited by the main actor is allowed to begin as soon as this
        // method next suspends; publishing after creation left a tiny
        // scheduler-dependent interval where `performSave` could correctly
        // reject its own operation as inactive without producing a failure.
        activeSaveOperation = identity
        let saveTask = Task { @MainActor [weak self] in
            guard let self else { return false }
            return await self.performSave(
                package,
                history: historySnapshot,
                to: target,
                expected: expected,
                identity: identity,
                stablePresentation: stablePresentation
            )
        }
        activeSaveTask = saveTask
        let saved = await withTaskCancellationHandler {
            await saveTask.value
        } onCancel: {
            saveTask.cancel()
        }
        if activeSaveOperation == identity {
            activeSaveTask = nil
            activeSaveOperation = nil
        }
        // Review R1-F5: a save can adopt the written package and still return
        // false (a cancellation after the commit, or a refused recovery
        // retirement): record what the project now holds, not only the result.
        let keptAutomatic = automatic.entry.map { entry in
            project.optionalMembers.contains { $0.path == ProjectAutoSnapshotIndex.memberPath(for: entry.id) }
        } ?? saved
        noteAutomaticSnapshotRecording(automatic, saved: keptAutomatic, durationNanoseconds: recordingNanoseconds)
        return saved
    }

    private func performSave(
        _ package: ProjectPackage,
        history: PersistedHistorySnapshot,
        to target: URL,
        expected: PackageFingerprint?,
        identity: LifecycleOperationIdentity,
        stablePresentation: StableSavePresentation
    ) async -> Bool {
        guard operationStillMatches(identity, requireRevision: true),
              activeSaveOperation == identity else { return false }
        phase = .saving
        failure = nil
        do {
            let completed = try await backend.write(
                package,
                history: history,
                to: target,
                expected: expected,
                identity: identity
            )
            // `identity.destination` was frozen before this task was created.
            // Rebuilding a token from a Foundation URL after coordination is
            // unsound because the framework may re-spell system aliases. The
            // backend has already committed via the exact requested access
            // boundary, and the returned fingerprint binds the committed file.
            guard operationStillMatches(identity, requireRevision: false),
                  activeSaveOperation == identity else {
                return false
            }
            guard !Task.isCancelled else {
                // Cancellation reached this Save after its bytes became the
                // durable file, so it cannot undo the commit. As for a
                // recovery write, retain the exact ownership proof for the
                // same destination so the next conditional Save does not
                // report SiteForge's own bytes as an external change. Keep the
                // unsaved presentation and owned recovery; never leave the
                // transient saving phase behind.
                if target == fileURL {
                    project = package
                    durableFingerprint = completed.fingerprint
                    capacity = ProjectFileCapacity(completed.measurement)
                }
                restorePresentationIfCurrent(identity, stablePresentation)
                return false
            }
            project = package
            fileURL = completed.destinationURL
            durableFingerprint = completed.fingerprint
            capacity = ProjectFileCapacity(completed.measurement)
            displayName = completed.destinationURL.deletingPathExtension().lastPathComponent
            startPresentingDurableFile(completed.destinationURL)
            if session.document.revision == identity.revision {
                hasUnsavedChanges = false
                // A durable package can be committed while retirement of an
                // older recovery artifact is rejected by its identity proof.
                // That is not a fully successful Save operation: retain the
                // artifact and surface its typed, retryable failure instead
                // of claiming the entire save completed.
                guard await removeRecovery(for: package.projectID) else {
                    return false
                }
                phase = .clean
            } else {
                phase = .modified
                hasUnsavedChanges = true
            }
            transitionFailure = nil
            return true
        } catch is CancellationError {
            restorePresentationIfCurrent(identity, stablePresentation)
            return false
        } catch let error as DocumentLifecycleFailure {
            guard operationStillMatches(identity, requireRevision: true),
                  activeSaveOperation == identity else { return false }
            if error == .projectTooLarge { capacity = .exceededLimit }
            setFailure(error)
            return false
        } catch {
            guard operationStillMatches(identity, requireRevision: true),
                  activeSaveOperation == identity else { return false }
            setFailure(.ioFailure)
            return false
        }
    }

    @discardableResult
    func requestRevert() async -> DocumentTransitionResult {
        guard let fileURL else { return .cancelled }
        let attempt = beginTransitionAttempt()
        defer { finishTransitionAttempt(attempt) }
        switch await authorize(.revertToSaved) {
        case .cancelled:
            finishTransitionAttempt(attempt)
            return .cancelled
        case .failed(let error):
            guard transitionStillMatches(attempt) else { return .cancelled }
            finishTransitionAttempt(attempt)
            return .failed(error)
        case .proceed(let discarding):
            guard transitionStillMatches(attempt) else { return .cancelled }
            // Revert reads through the same pre-adoption boundary as Open.
            // Never discard a valid recovery just because the durable package
            // later proves malformed or unavailable.
            let recoveryToDiscard = discarding ? currentRecoveryArtifact : nil
            let boundary = await beginDocumentBoundary()
            guard transitionStillMatches(attempt), lifecycleEpoch == boundary else { return .cancelled }
            let result = await loadAndAdopt(
                fileURL,
                intent: .revert,
                recoveryToDiscardAfterValidation: recoveryToDiscard,
                transitionAttempt: attempt
            )
            finishTransitionAttempt(attempt)
            return result
        }
    }

    func noteCancellation() { /* Native panel cancellation is intentionally state-neutral. */ }

    @discardableResult
    func requestRestoreRecovery() async -> DocumentTransitionResult {
        guard let candidate = recoveryCandidate else { return .cancelled }
        guard canRestoreRecovery else {
            setFailure(.recoveryDeletionFailed)
            return .failed(.recoveryDeletionFailed)
        }
        let attempt = beginTransitionAttempt()
        defer { finishTransitionAttempt(attempt) }
        // Authorization may save or otherwise cross a lifecycle boundary. Keep
        // this presentation identity only for an authorization outcome; create
        // the actual read/adoption identity after the new boundary is active.
        let authorizationIdentity = makeOperation(
            intent: .restore,
            destination: .file(candidate.url, kind: .recovery),
            documentID: candidate.package.document.id,
            projectID: candidate.package.projectID,
            revision: candidate.package.document.revision
        )
        let previousProjectID = project.projectID
        switch await authorize(.restoreRecovery) {
        case .cancelled:
            finishTransitionAttempt(attempt)
            await backend.recordEvent(authorizationIdentity, result: .cancelled)
            return .cancelled
        case .failed(let error):
            guard transitionStillMatches(attempt) else { return .cancelled }
            finishTransitionAttempt(attempt)
            await backend.recordEvent(authorizationIdentity, result: .failure, failure: error)
            return .failed(error)
        case .proceed(let discarding):
            guard transitionStillMatches(attempt) else { return .cancelled }
            let recoveryToDiscard = discarding && previousProjectID != candidate.package.projectID
                ? currentRecoveryArtifact
                : nil
            let boundary = await beginDocumentBoundary()
            guard transitionStillMatches(attempt), lifecycleEpoch == boundary,
                  recoveryCandidate == candidate else {
                await backend.recordEvent(authorizationIdentity, result: .cancelled)
                return .cancelled
            }
            let identity = makeOperation(
                intent: .restore,
                destination: .file(candidate.url, kind: .recovery),
                documentID: candidate.package.document.id,
                projectID: candidate.package.projectID,
                revision: candidate.package.document.revision
            )
            activeRecoveryOperation = identity
            do {
                // A candidate is a presentation snapshot, not an adoption right.
                // Re-read the exact app-owned bytes immediately before adoption.
                let loaded = try await backend.readRecovery(
                    from: candidate.url,
                    expectedProjectID: candidate.package.projectID,
                    identity: identity
                )
                guard recoveryOperationStillMatches(identity, candidate: candidate),
                      transitionStillMatches(attempt) else {
                    finishRecoveryOperation(identity)
                    await backend.recordEvent(identity, result: .cancelled)
                    return .cancelled
                }
                let refreshed = RecoveryCandidate(
                    package: loaded.package,
                    url: loaded.sourceURL,
                    durableURL: candidate.durableURL,
                    history: loaded.history,
                    fingerprint: loaded.fingerprint
                )
                guard refreshed.fingerprint == candidate.fingerprint else {
                    let priorCandidateOwnership = candidateRecoveryArtifact
                    // If this was the current document's candidate, the
                    // public recovery name has changed beneath its old
                    // fingerprint. Do not carry that stale expectation into a
                    // later autosave after the refreshed candidate is
                    // discarded. A foreign untitled candidate must not affect
                    // the current document's independent proof.
                    if currentRecoveryArtifact == priorCandidateOwnership {
                        currentRecoveryArtifact = nil
                    }
                    setRecoveryCandidate(refreshed)
                    activeRecoveryOperation = nil
                    setFailure(.recoveryArtifactConflict)
                    finishTransitionAttempt(attempt)
                    await backend.recordEvent(identity, result: .stale, failure: .recoveryArtifactConflict)
                    return .failed(.recoveryArtifactConflict)
                }
                // Restore has now re-read and identity-validated the incoming
                // candidate. If it replaces a different project, only now may
                // the old project's exact owned recovery be discarded.
                if let recoveryToDiscard, !(await removeRecovery(recoveryToDiscard, transitionAttempt: attempt)) {
                    guard transitionStillMatches(attempt) else {
                        finishRecoveryOperation(identity)
                        return .cancelled
                    }
                    finishRecoveryOperation(identity)
                    await backend.recordEvent(identity, result: .failure, failure: failure ?? .recoveryDeletionFailed)
                    return .failed(failure ?? .recoveryDeletionFailed)
                }
                guard transitionStillMatches(attempt) else {
                    finishRecoveryOperation(identity)
                    return .cancelled
                }
                installRecovery(refreshed)
                activeRecoveryOperation = nil
                finishTransitionAttempt(attempt)
                await backend.recordEvent(identity, result: .success)
                return .completed
            } catch is CancellationError {
                finishRecoveryOperation(identity)
                finishTransitionAttempt(attempt)
                await backend.recordEvent(identity, result: .cancelled)
                return .cancelled
            } catch let error as DocumentLifecycleFailure {
                guard recoveryOperationStillMatches(identity, candidate: candidate),
                      transitionStillMatches(attempt) else {
                    finishRecoveryOperation(identity)
                    return .cancelled
                }
                activeRecoveryOperation = nil
                setFailure(error)
                finishTransitionAttempt(attempt)
                await backend.recordEvent(identity, result: .failure, failure: error)
                return .failed(error)
            } catch {
                guard recoveryOperationStillMatches(identity, candidate: candidate),
                      transitionStillMatches(attempt) else {
                    finishRecoveryOperation(identity)
                    return .cancelled
                }
                activeRecoveryOperation = nil
                setFailure(.malformedRecovery)
                finishTransitionAttempt(attempt)
                await backend.recordEvent(identity, result: .failure, failure: .malformedRecovery)
                return .failed(.malformedRecovery)
            }
        }
    }

    private func installRecovery(_ candidate: RecoveryCandidate) {
        observing = true
        try? session.establishBaseline(candidate.package.document)
        switch candidate.history {
        case .restored(let snapshot):
            do { try session.installValidatedHistory(snapshot); historyNotice = nil }
            catch { try? session.establishBaseline(candidate.package.document); historyNotice = PersistedHistoryError.inverseMismatch.localizedDescription }
        case .cleanBaseline(let reason): historyNotice = reason.localizedDescription
        }
        observing = false
        project = candidate.package
        fileURL = candidate.durableURL
        capacity = nil
        if candidate.durableURL == nil { durableFingerprint = nil; displayName = "Untitled" }
        // The re-read candidate is now the document actually hosted by this
        // scene. Promote its exact ownership proof to the current-project
        // slot; an unrelated candidate must never become the current
        // document's autosave or retirement capability.
        currentRecoveryArtifact = OwnedRecoveryArtifact(
            projectID: candidate.package.projectID,
            fingerprint: candidate.fingerprint,
            revision: candidate.package.document.revision
        )
        clearRecoveryCandidate()
        failure = nil; phase = .recovered; hasUnsavedChanges = true
        transitionFailure = nil
        if let durableURL = candidate.durableURL { startPresentingDurableFile(durableURL) }
        else { stopPresentingDurableFile() }
    }

    func discardRecovery() async {
        guard let candidate = recoveryCandidate else { return }
        // A recovery action is unavailable while a document transition owns
        // the lifecycle.  Do not let a second UI action replace its commit
        // capability or race its adoption boundary.
        guard activeTransitionAttempt == nil else { return }
        let candidateOwnership = OwnedRecoveryArtifact(
            projectID: candidate.package.projectID,
            fingerprint: candidate.fingerprint,
            revision: candidate.package.document.revision
        )
        guard candidateRecoveryArtifact == candidateOwnership else {
            setFailure(.recoveryArtifactConflict)
            return
        }
        let identity = makeOperation(
            intent: .discardRecovery,
            destination: .file(candidate.url, kind: .recovery),
            documentID: candidate.package.document.id,
            projectID: candidate.package.projectID,
            revision: candidate.package.document.revision
        )
        activeRecoveryOperation = identity
        guard let retirementLease = acquireRecoveryRetirementLease(transitionAttempt: nil) else {
            return
        }
        defer { releaseRecoveryRetirementLease(retirementLease, transitionAttempt: nil) }
        do {
            try await backend.removeRecovery(
                candidate.url,
                projectID: candidate.package.projectID,
                expected: candidate.fingerprint,
                transitionGate: transitionGate,
                transitionAttempt: retirementLease,
                identity: identity
            )
            guard recoveryRetirementLeaseStillMatches(retirementLease, transitionAttempt: nil),
                  recoveryOperationStillMatches(identity, candidate: candidate) else {
                finishRecoveryOperation(identity)
                return
            }
            if currentRecoveryArtifact == candidateOwnership {
                currentRecoveryArtifact = nil
            }
            clearRecoveryCandidate()
            // Discarding an *external* untitled candidate must not rewrite the
            // modified state of the document currently hosted by this scene.
            // In particular, a blank document with pending edits must remain
            // modified and retain its own autosave ownership proof.
            failure = nil
            if !hasUnsavedChanges, phase != .recovered { phase = .clean }
            activeRecoveryOperation = nil
        } catch is CancellationError {
            finishRecoveryOperation(identity)
            return
        } catch let error as DocumentLifecycleFailure {
            guard recoveryRetirementLeaseStillMatches(retirementLease, transitionAttempt: nil),
                  recoveryOperationStillMatches(identity, candidate: candidate) else {
                finishRecoveryOperation(identity)
                return
            }
            activeRecoveryOperation = nil
            setFailure(error)
        } catch {
            guard recoveryRetirementLeaseStillMatches(retirementLease, transitionAttempt: nil),
                  recoveryOperationStillMatches(identity, candidate: candidate) else {
                finishRecoveryOperation(identity)
                return
            }
            activeRecoveryOperation = nil
            setFailure(.recoveryDeletionFailed)
        }
    }

    func consumeCloseAuthorization() -> Bool {
        guard allowNextClose else { return false }
        allowNextClose = false
        return true
    }

    @discardableResult
    func requestCloseTransition() async -> DocumentTransitionResult {
        let attempt = beginTransitionAttempt()
        defer { finishTransitionAttempt(attempt) }
        switch await authorize(.closeWindow) {
        case .cancelled:
            finishTransitionAttempt(attempt)
            return .cancelled
        case .failed(let error):
            guard transitionStillMatches(attempt) else { return .cancelled }
            finishTransitionAttempt(attempt)
            return .failed(error)
        case .proceed(let discarding):
            guard transitionStillMatches(attempt) else { return .cancelled }
            let priorRecovery = currentRecoveryArtifact
            if discarding, let priorRecovery, priorRecovery.projectID == project.projectID,
               !(await removeRecovery(priorRecovery, transitionAttempt: attempt)) {
                guard transitionStillMatches(attempt) else { return .cancelled }
                finishTransitionAttempt(attempt)
                return .failed(failure ?? .recoveryDeletionFailed)
            }
            guard transitionStillMatches(attempt) else { return .cancelled }
            let boundary = await beginDocumentBoundary()
            guard transitionStillMatches(attempt), lifecycleEpoch == boundary else { return .cancelled }
            stopPresentingDurableFile()
            finishTransitionAttempt(attempt)
            return .completed
        }
    }

    func closeAfterAuthorization(_ window: NSWindow) {
        allowNextClose = true
        window.performClose(nil)
    }

    private func documentDidChange(_ document: CanonicalDocument) {
        guard !observing else { return }
        // Keep a previously validated candidate actionable while the newer
        // revision is still only in memory or is crossing the recovery-write
        // boundary. Restore must be allowed to authorize against that exact
        // candidate; it is retired only after a replacement artifact has
        // committed and proved that the old fingerprint is no longer current.
        phase = .modified; failure = nil; hasUnsavedChanges = true
        scheduleAutosave(for: document)
    }

    private func scheduleAutosave(for document: CanonicalDocument) {
        let priorAutosave = autosaveTask
        priorAutosave?.cancel()
        let identity = makeOperation(
            intent: .autosave,
            destination: .file(recoveryURL(for: project.projectID), kind: .recovery),
            documentID: document.id,
            revision: document.revision
        )
        autosaveOperation = identity
        autosaveTask = Task { @MainActor [weak self, autosaveDebouncer] in
            do {
                // An older write may already have crossed the filesystem
                // commit boundary when it is cancelled. Drain it before a new
                // autosave captures its expected recovery fingerprint.
                if let priorAutosave { await priorAutosave.value }
                try await autosaveDebouncer.wait()
                try Task.checkCancellation()
                await self?.writeRecovery(identity)
            } catch {
                // Cancellation is the expected coalescing and transition path.
            }
            self?.finishAutosave(identity)
        }
    }

    private func writeRecovery(_ identity: LifecycleOperationIdentity) async {
        if let saveTask = activeSaveTask {
            _ = await saveTask.value
        }
        guard operationStillMatches(identity, requireRevision: true),
              autosaveOperation == identity,
              !Task.isCancelled else { return }
        session.endCoalescing()
        let snapshot = session.document
        let historySnapshot = session.historySnapshot()
        let package = ProjectPackage(projectID: project.projectID, createdAt: project.createdAt,
                                     modifiedAt: ProjectTimestamp(date: clock.now()), document: snapshot,
                                     optionalMembers: project.optionalMembers, compatibility: project.compatibility)
        phase = .autosaving
        do {
            try await backend.prepareRecoveryDirectory(recoveryDirectory, identity: identity)
            try Task.checkCancellation()
            let completed = try await backend.write(
                package,
                history: historySnapshot,
                recoveryBoundary: project.document.revision,
                to: recoveryURL(for: project.projectID),
                expected: expectedRecoveryFingerprint(for: package.projectID),
                identity: identity
            )
            // A completed write is durable even when cancellation/newer work
            // makes its UI result stale. Retain its exact ownership proof for
            // the next conditional recovery write, but never adopt stale UI
            // phase or document state.
            recordCompletedRecoveryArtifact(completed.fingerprint, identity: identity)
            guard operationStillMatches(identity, requireRevision: true),
                  autosaveOperation == identity,
                  !Task.isCancelled else { return }
            capacity = ProjectFileCapacity(completed.measurement)
            phase = .modified
        } catch is CancellationError {
            return
        } catch let error as DocumentLifecycleFailure {
            guard operationStillMatches(identity, requireRevision: true),
                  autosaveOperation == identity else { return }
            // Recovery could not be written either, so crash recovery is not
            // protecting the latest edits: say so with the same failure.
            if error == .projectTooLarge { capacity = .exceededLimit }
            setFailure(error)
        } catch {
            guard operationStillMatches(identity, requireRevision: true),
                  autosaveOperation == identity else { return }
            setFailure(.ioFailure)
        }
    }

    private func findRecoveryCandidate(transitionAttempt: LifecycleOperationID) async {
        guard self.transitionStillMatches(transitionAttempt) else { return }
        guard let fileURL else { return }
        let recoveryURL = recoveryURL(for: project.projectID)
        guard FileManager.default.fileExists(atPath: recoveryURL.path) else {
            clearRecoveryCandidate()
            currentRecoveryArtifact = nil
            return
        }
        let identity = makeOperation(
            intent: .discoverRecovery,
            destination: .file(recoveryURL, kind: .recovery)
        )
        activeRecoveryOperation = identity
        do {
            if try await backend.isRetiredRecoveryTombstone(
                at: recoveryURL,
                projectID: project.projectID
            ) {
                guard recoveryOperationStillMatches(identity, requireRevision: true) else {
                    finishRecoveryOperation(identity)
                    return
                }
                clearRecoveryCandidate()
                currentRecoveryArtifact = nil
                activeRecoveryOperation = nil
                return
            }
            let loaded = try await backend.readRecovery(
                from: recoveryURL,
                expectedProjectID: project.projectID,
                identity: identity
            )
            guard recoveryOperationStillMatches(identity, requireRevision: true) else {
                finishRecoveryOperation(identity)
                return
            }
            guard loaded.package.projectID == project.projectID,
                  loaded.package.document.revision > project.document.revision else {
                if loaded.package.projectID == project.projectID {
                    let staleCandidate = RecoveryCandidate(
                        package: loaded.package,
                        url: recoveryURL,
                        durableURL: fileURL,
                        history: loaded.history,
                        fingerprint: loaded.fingerprint
                    )
                    let staleOwnership = OwnedRecoveryArtifact(
                        projectID: loaded.package.projectID,
                        fingerprint: loaded.fingerprint,
                        revision: loaded.package.document.revision
                    )
                    currentRecoveryArtifact = staleOwnership
                    guard await removeRecovery(
                        staleOwnership,
                        transitionAttempt: transitionAttempt
                    ) else {
                        guard recoveryOperationStillMatches(identity, requireRevision: true),
                              transitionStillMatches(transitionAttempt) else {
                            finishRecoveryOperation(identity)
                            return
                        }
                        setRecoveryCandidate(staleCandidate)
                        activeRecoveryOperation = nil
                        if failure == nil { setFailure(.recoveryDeletionFailed) }
                        return
                    }
                    guard recoveryOperationStillMatches(identity, requireRevision: true),
                          transitionStillMatches(transitionAttempt) else {
                        finishRecoveryOperation(identity)
                        return
                    }
                    if currentRecoveryArtifact == staleOwnership { currentRecoveryArtifact = nil }
                } else {
                    setFailure(.recoveryArtifactConflict)
                }
                clearRecoveryCandidate()
                activeRecoveryOperation = nil
                return
            }
            let candidate = RecoveryCandidate(
                package: loaded.package,
                url: recoveryURL,
                durableURL: fileURL,
                history: loaded.history,
                fingerprint: loaded.fingerprint
            )
            let ownership = OwnedRecoveryArtifact(
                projectID: loaded.package.projectID,
                fingerprint: loaded.fingerprint,
                revision: loaded.package.document.revision
            )
            currentRecoveryArtifact = ownership
            setRecoveryCandidate(candidate, ownership: ownership)
            activeRecoveryOperation = nil
        } catch is CancellationError {
            finishRecoveryOperation(identity)
            return
        } catch let error as DocumentLifecycleFailure {
            guard recoveryOperationStillMatches(identity, requireRevision: true) else {
                finishRecoveryOperation(identity)
                return
            }
            activeRecoveryOperation = nil
            clearRecoveryCandidate()
            currentRecoveryArtifact = nil
            setFailure(error == .recoveryArtifactConflict ? error : .malformedRecovery)
        } catch {
            guard recoveryOperationStillMatches(identity, requireRevision: true) else {
                finishRecoveryOperation(identity)
                return
            }
            activeRecoveryOperation = nil
            clearRecoveryCandidate(); currentRecoveryArtifact = nil; setFailure(.malformedRecovery)
        }
    }

    func discoverUntitledRecoveryCandidate(automaticCrashOnly: Bool = false) async {
        guard fileURL == nil, !isModified else { return }
        let identity = makeOperation(
            intent: .discoverRecovery,
            destination: LifecycleDestinationIdentity(kind: .recovery, sanitizedToken: "recovery-directory")
        )
        activeRecoveryOperation = identity
        do {
            let artifacts = try await backend.recoveryURLs(in: recoveryDirectory, identity: identity)
            guard recoveryOperationStillMatches(identity, requireRevision: true) else {
                finishRecoveryOperation(identity)
                return
            }
            var candidates: [RecoveryCandidate] = []
            for artifact in artifacts {
                let url = artifact.url
                do {
                    let candidateIdentity = makeOperation(
                        intent: .discoverRecovery,
                        destination: .file(url, kind: .recovery),
                        projectID: artifact.expectedProjectID
                    )
                    let loaded = try await backend.readRecovery(
                        from: url,
                        expectedProjectID: artifact.expectedProjectID,
                        identity: candidateIdentity
                    )
                    // `candidateIdentity` intentionally names the recovered
                    // project, while the scene is still hosting an untitled
                    // blank project. The outer discovery identity is the
                    // lifecycle authority here; comparing the candidate's
                    // project ID to the current blank project's ID would
                    // reject every valid untitled recovery after a relaunch.
                    guard recoveryOperationStillMatches(identity, requireRevision: true) else {
                        finishRecoveryOperation(identity)
                        return
                    }
                    guard loaded.package.document.revision > 0 else { continue }
                    if automaticCrashOnly,
                       !(await backend.qualifiesForAutomaticRecovery(loaded.package, in: recoveryDirectory)) { continue }
                    candidates.append(RecoveryCandidate(
                        package: loaded.package,
                        url: url,
                        durableURL: nil,
                        history: loaded.history,
                        fingerprint: loaded.fingerprint
                    ))
                } catch {
                    continue
                }
            }
            guard recoveryOperationStillMatches(identity, requireRevision: true) else {
                finishRecoveryOperation(identity)
                return
            }
            let candidate = candidates.max {
                if $0.package.modifiedAt == $1.package.modifiedAt {
                    return $0.package.projectID.description < $1.package.projectID.description
                }
                return $0.package.modifiedAt < $1.package.modifiedAt
            }
            if let candidate {
                setRecoveryCandidate(candidate)
            } else {
                clearRecoveryCandidate()
            }
            activeRecoveryOperation = nil
        } catch is CancellationError {
            finishRecoveryOperation(identity)
            return
        } catch {
            guard recoveryOperationStillMatches(identity, requireRevision: true) else {
                finishRecoveryOperation(identity)
                return
            }
            activeRecoveryOperation = nil
            setFailure(.malformedRecovery)
        }
    }

    func resolveUnsavedChanges(_ decision: UnsavedChangesDecision, promptID: UUID) {
        guard pendingUnsavedChangesPrompt?.id == promptID else { return }
        let continuation = pendingDecisionContinuation
        pendingDecisionContinuation = nil
        pendingUnsavedChangesPrompt = nil
        continuation?.resume(returning: decision)
    }

    private func authorize(_ transition: DestructiveDocumentTransition) async -> ReplacementAuthorization {
        guard isModified else { return .proceed(discardingChanges: false) }
        let originalPhase = phase
        let originalFailure = failure
        let decision = await requestUnsavedChangesDecision(for: transition)
        switch decision {
        case .cancel:
            return .cancelled
        case .discard:
            return .proceed(discardingChanges: true)
        case .save:
            let target: URL?
            if let fileURL { target = fileURL }
            else { target = saveDestinationProvider(suggestedSaveFilename) }
            guard let target else { return .cancelled }
            let saved = await save(to: fileURL == nil ? target : nil)
            guard saved, !isModified else {
                let saveFailure = saved ? DocumentLifecycleFailure.conflict : (failure ?? .ioFailure)
                phase = originalPhase
                failure = originalFailure
                transitionFailure = saveFailure
                return .failed(saveFailure)
            }
            return .proceed(discardingChanges: false)
        }
    }

    @discardableResult
    private func beginDocumentBoundary() async -> LifecycleEpoch {
        let boundary = LifecycleEpoch()
        lifecycleEpoch = boundary

        invalidateRecoveryRetirementLease()

        let pendingAutosave = autosaveTask
        let pendingSave = activeSaveTask
        let pendingRead = activeReadTask
        autosaveTask = nil
        autosaveOperation = nil
        activeSaveTask = nil
        activeSaveOperation = nil
        activeReadTask = nil
        activeReadOperation = nil
        activeRecoveryOperation = nil

        pendingAutosave?.cancel()
        pendingSave?.cancel()
        pendingRead?.cancel()
        if let pendingAutosave { await pendingAutosave.value }
        if let pendingSave { _ = await pendingSave.value }
        if let pendingRead { _ = await pendingRead.value }

        if phase == .saving || phase == .autosaving {
            phase = hasUnsavedChanges ? .modified : .clean
        }
        return boundary
    }

    private func beginTransitionAttempt() -> LifecycleOperationID {
        // A standalone Discard or stale-recovery cleanup may be suspended at
        // the descriptor-bound final exchange.  Claiming a newer transition
        // first makes that old exchange and all of its later UI publication
        // neutral; it never deletes a recovery artifact for a new document.
        invalidateRecoveryRetirementLease()
        activeRecoveryOperation = nil
        let attempt = LifecycleOperationID()
        activeTransitionAttempt = attempt
        transitionGate.claim(attempt)
        return attempt
    }

    private func transitionStillMatches(_ attempt: LifecycleOperationID) -> Bool {
        activeTransitionAttempt == attempt && !Task.isCancelled
    }

    private func finishTransitionAttempt(_ attempt: LifecycleOperationID) {
        guard activeTransitionAttempt == attempt else { return }
        activeTransitionAttempt = nil
        transitionGate.finish(attempt)
    }

    /// Acquires the final-commit authorization for a recovery retirement.
    /// Transition-owned cleanup borrows its already-current transition token;
    /// standalone cleanup gets a distinct short-lived lease that a later
    /// transition can atomically supersede.
    private func acquireRecoveryRetirementLease(
        transitionAttempt: LifecycleOperationID?
    ) -> LifecycleOperationID? {
        if let transitionAttempt {
            guard transitionStillMatches(transitionAttempt),
                  transitionGate.isCurrent(transitionAttempt) else {
                return nil
            }
            return transitionAttempt
        }
        guard activeTransitionAttempt == nil else { return nil }
        invalidateRecoveryRetirementLease()
        let lease = LifecycleOperationID()
        activeRecoveryRetirementAttempt = lease
        transitionGate.claim(lease)
        return lease
    }

    private func recoveryRetirementLeaseStillMatches(
        _ lease: LifecycleOperationID,
        transitionAttempt: LifecycleOperationID?
    ) -> Bool {
        if let transitionAttempt {
            return lease == transitionAttempt
                && transitionStillMatches(transitionAttempt)
                && transitionGate.isCurrent(lease)
        }
        return activeRecoveryRetirementAttempt == lease
            && transitionGate.isCurrent(lease)
            && !Task.isCancelled
    }

    private func releaseRecoveryRetirementLease(
        _ lease: LifecycleOperationID,
        transitionAttempt: LifecycleOperationID?
    ) {
        guard transitionAttempt == nil,
              activeRecoveryRetirementAttempt == lease else { return }
        activeRecoveryRetirementAttempt = nil
        transitionGate.finish(lease)
    }

    private func invalidateRecoveryRetirementLease() {
        guard let lease = activeRecoveryRetirementAttempt else { return }
        activeRecoveryRetirementAttempt = nil
        transitionGate.finish(lease)
    }

    private func cancelAndDrainAutosave() async {
        guard let pendingAutosave = autosaveTask else { return }
        autosaveTask = nil
        autosaveOperation = nil
        pendingAutosave.cancel()
        await pendingAutosave.value
    }

    private func finishAutosave(_ identity: LifecycleOperationIdentity) {
        guard autosaveOperation == identity else { return }
        autosaveTask = nil
        autosaveOperation = nil
    }

    private func finishRecoveryOperation(_ identity: LifecycleOperationIdentity) {
        guard activeRecoveryOperation == identity else { return }
        activeRecoveryOperation = nil
    }

    private func makeOperation(
        intent: LifecycleOperationIntent,
        destination: LifecycleDestinationIdentity,
        documentID: DocumentID? = nil,
        projectID: ProjectID? = nil,
        revision: UInt64? = nil
    ) -> LifecycleOperationIdentity {
        LifecycleOperationIdentity(
            id: LifecycleOperationID(),
            epoch: lifecycleEpoch,
            documentID: documentID ?? session.document.id,
            projectID: projectID ?? project.projectID,
            revision: revision ?? session.document.revision,
            destination: destination,
            intent: intent
        )
    }

    private func operationStillMatches(
        _ identity: LifecycleOperationIdentity,
        requireRevision: Bool
    ) -> Bool {
        identity.epoch == lifecycleEpoch
            && identity.documentID == session.document.id
            && identity.projectID == project.projectID
            && (!requireRevision || identity.revision == session.document.revision)
    }

    private func recoveryOperationStillMatches(
        _ identity: LifecycleOperationIdentity,
        requireRevision: Bool
    ) -> Bool {
        activeRecoveryOperation == identity
            && operationStillMatches(identity, requireRevision: requireRevision)
    }

    private func recoveryOperationStillMatches(
        _ identity: LifecycleOperationIdentity,
        candidate: RecoveryCandidate
    ) -> Bool {
        activeRecoveryOperation == identity
            && identity.epoch == lifecycleEpoch
            && identity.documentID == candidate.package.document.id
            && identity.projectID == candidate.package.projectID
            && identity.revision == candidate.package.document.revision
            && identity.destination == .file(candidate.url, kind: .recovery)
            && recoveryCandidate == candidate
    }

    private func restorePresentationIfCurrent(
        _ identity: LifecycleOperationIdentity,
        _ presentation: StableSavePresentation
    ) {
        guard operationStillMatches(identity, requireRevision: true),
              activeSaveOperation == identity else { return }
        phase = presentation.phase
        failure = presentation.failure
    }

    private func requestUnsavedChangesDecision(
        for transition: DestructiveDocumentTransition
    ) async -> UnsavedChangesDecision {
        let id = UUID()
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                if let prior = pendingDecisionContinuation { prior.resume(returning: .cancel) }
                pendingDecisionContinuation = continuation
                pendingUnsavedChangesPrompt = UnsavedChangesPrompt(
                    id: id,
                    transition: transition,
                    documentName: displayName
                )
            }
        } onCancel: {
            Task { @MainActor [weak self] in
                self?.resolveUnsavedChanges(.cancel, promptID: id)
            }
        }
    }

    private var suggestedSaveFilename: String {
        displayName == "Untitled" ? "Untitled.siteforge" : "\(displayName).siteforge"
    }

    private func recoveryURL(for projectID: ProjectID) -> URL {
        DocumentLifecycleBackend.recoveryURL(for: projectID, in: recoveryDirectory)
    }

    @discardableResult
    private func removeRecovery(for projectID: ProjectID) async -> Bool {
        guard let owned = currentRecoveryArtifact, owned.projectID == projectID else { return true }
        return await removeRecovery(owned, transitionAttempt: activeTransitionAttempt)
    }

    /// An adoption boundary can replace the current-document recovery proof
    /// before prior-project cleanup runs. Carry the exact proof captured
    /// before that boundary instead of consulting mutable current-project
    /// state. A separately presented candidate may also be retired, but only
    /// its exact candidate proof may clear that presentation.
    @discardableResult
    private func removeRecovery(
        _ owned: OwnedRecoveryArtifact,
        transitionAttempt: LifecycleOperationID? = nil
    ) async -> Bool {
        // A transition may lose ownership while this identity-bound cleanup is
        // suspended. Its package operation remains conditional on `owned`, but
        // it must not then clear recovery presentation or publish a failure
        // into the newer transition's lifecycle state.
        if let transitionAttempt, !transitionStillMatches(transitionAttempt) {
            return false
        }
        guard let retirementLease = acquireRecoveryRetirementLease(
            transitionAttempt: transitionAttempt
        ) else {
            return false
        }
        defer {
            releaseRecoveryRetirementLease(
                retirementLease,
                transitionAttempt: transitionAttempt
            )
        }
        let url = recoveryURL(for: owned.projectID)
        let identity = makeOperation(
            intent: .discardRecovery,
            destination: .file(url, kind: .recovery),
            projectID: owned.projectID
        )
        do {
            try await backend.removeRecovery(
                url,
                projectID: owned.projectID,
                expected: owned.fingerprint,
                transitionGate: transitionGate,
                transitionAttempt: retirementLease,
                identity: identity
            )
            guard recoveryRetirementLeaseStillMatches(
                retirementLease,
                transitionAttempt: transitionAttempt
            ) else {
                return false
            }
            guard ownsRecoveryArtifact(owned) else { return false }
            if currentRecoveryArtifact == owned { currentRecoveryArtifact = nil }
            if candidateRecoveryArtifact == owned { clearRecoveryCandidate() }
            return true
        } catch let error as DocumentLifecycleFailure {
            // The artifact remains discoverable and retryable. Do not clear the
            // ownership proof until the identity-bound deletion has succeeded.
            guard recoveryRetirementLeaseStillMatches(
                retirementLease,
                transitionAttempt: transitionAttempt
            ) else {
                return false
            }
            guard ownsRecoveryArtifact(owned) else { return false }
            setFailure(error)
            return false
        } catch {
            guard recoveryRetirementLeaseStillMatches(
                retirementLease,
                transitionAttempt: transitionAttempt
            ) else {
                return false
            }
            guard ownsRecoveryArtifact(owned) else { return false }
            setFailure(.recoveryDeletionFailed)
            return false
        }
    }

    private func expectedRecoveryFingerprint(for projectID: ProjectID) -> PackageFingerprint? {
        guard let owned = currentRecoveryArtifact, owned.projectID == projectID else { return nil }
        return owned.fingerprint
    }

    private func recordCompletedRecoveryArtifact(
        _ fingerprint: PackageFingerprint,
        identity: LifecycleOperationIdentity
    ) {
        guard identity.epoch == lifecycleEpoch,
              identity.documentID == session.document.id,
              identity.projectID == project.projectID else { return }
        if let owned = currentRecoveryArtifact,
           owned.projectID == identity.projectID,
           owned.revision > identity.revision {
            return
        }
        currentRecoveryArtifact = OwnedRecoveryArtifact(
            projectID: identity.projectID,
            fingerprint: fingerprint,
            revision: identity.revision
        )
        // The completed bytes replace the candidate's exact recovered
        // snapshot. Do this at the post-commit ownership boundary rather than
        // at edit time, including when a later cancellation makes the UI
        // completion stale, so we never expose a fingerprint that no longer
        // names the recovery artifact on disk.
        if let candidate = recoveryCandidate,
           candidateRecoveryArtifact?.projectID == identity.projectID,
           identity.destination == .file(candidate.url, kind: .recovery),
           candidate.fingerprint != fingerprint {
            clearRecoveryCandidate()
        }
    }

    private func setRecoveryCandidate(
        _ candidate: RecoveryCandidate,
        ownership: OwnedRecoveryArtifact? = nil
    ) {
        recoveryCandidate = candidate
        candidateRecoveryArtifact = ownership ?? OwnedRecoveryArtifact(
            projectID: candidate.package.projectID,
            fingerprint: candidate.fingerprint,
            revision: candidate.package.document.revision
        )
    }

    private func clearRecoveryCandidate() {
        recoveryCandidate = nil
        candidateRecoveryArtifact = nil
    }

    private func ownsRecoveryArtifact(_ owned: OwnedRecoveryArtifact) -> Bool {
        currentRecoveryArtifact == owned || candidateRecoveryArtifact == owned
    }

    private func setFailure(_ error: DocumentLifecycleFailure) {
        failure = error
        migrationRefusal = nil
        phase = error == .externalModification || error == .conflict ? .conflicted : .failed
    }

    @discardableResult
    func presentSavePanel() -> Task<Bool, Never>? {
        let origin = (session.document.id, session.document.revision, lifecycleEpoch)
        fileActionNotice = nil
        let url = saveDestinationProvider(suggestedSaveFilename)
        // A native modal panel runs a nested event loop. Its destination is
        // consent for the originating document, not a replacement scene.
        guard session.document.id == origin.0, session.document.revision == origin.1, lifecycleEpoch == origin.2 else {
            noteNativePanelContextChanged(.saveAs, originatingDocumentID: origin.0)
            return nil
        }
        guard let url else { noteCancellation(); return nil }
        return Task { [weak self] in
            guard let self else { return false }
            guard session.document.id == origin.0, session.document.revision == origin.1, lifecycleEpoch == origin.2 else {
                noteNativePanelContextChanged(.saveAs, originatingDocumentID: origin.0)
                return false
            }
            return await save(to: url, userSelected: true)
        }
    }

    func noteNativePanelContextChanged(_ intent: LifecycleOperationIntent, originatingDocumentID: DocumentID) {
        guard session.document.id == originatingDocumentID, intent == .open || intent == .saveAs else { return }
        let action = intent == .open ? "Open" : "Save As"
        fileActionNotice = "\(action) paused because the document changed. Review the current edits and choose \(action) again."
    }

    private func startPresentingDurableFile(_ url: URL) {
        stopPresentingDurableFile()
        let presenter = ProjectFilePresenter(url: url) { [weak self] event in
            Task { @MainActor [weak self] in self?.receiveFilePresentation(event) }
        }
        filePresenter = presenter
        NSFileCoordinator.addFilePresenter(presenter)
    }

    private func stopPresentingDurableFile() {
        guard let filePresenter else { return }
        NSFileCoordinator.removeFilePresenter(filePresenter)
        self.filePresenter = nil
    }

    func receiveFilePresentation(_ event: ProjectFilePresentationEvent) {
        switch event {
        case .changed:
            guard phase != .saving, phase != .autosaving else { return }
            setFailure(.externalModification)
        case .moved(let newURL):
            guard let oldURL = fileURL else { return }
            fileURL = newURL
            displayName = newURL.deletingPathExtension().lastPathComponent
            Task { [backend] in try? await backend.recordRelocation(from: oldURL, to: newURL) }
        case .deleted:
            setFailure(.externalModification)
        }
    }
}
