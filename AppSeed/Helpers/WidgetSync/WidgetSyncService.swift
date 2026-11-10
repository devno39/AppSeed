//
//  WidgetSyncService.swift
//  AppSeed
//
//  Created by Claude on 26.07.2026.
//

import Foundation

// Orchestrates widget AppGroup writes + WidgetCenter reloads via a handler registry.
// Add a new widget kind by adding a WidgetSyncHandler file + one `register` call at launch.
final class WidgetSyncService {
    static let shared = WidgetSyncService()

    private var handlers: [WidgetSyncKind: WidgetSyncHandler.Type] = [:]
    private var inFlight: Set<WidgetSyncKind> = []
    // A sync requested while the same kind is in flight was silently dropped — remember it
    // and rerun on release so the freshest state always lands. Turned-away callers wait for the rerun.
    private var pendingResync: [WidgetSyncKind: (reason: SyncReason, waiters: [(SyncResult) -> Void])] = [:]
    // Bumped per run; a run that timed out writes only if no newer one has started since.
    private var generations: [WidgetSyncKind: Int] = [:]
    private let lock = NSLock()

    private var appearanceSubscribed = false
    private var appearanceObservers: [NSObjectProtocol] = []

    private init() {}

    // MARK: - Registry
    static func register(_ handlerTypes: [WidgetSyncHandler.Type]) {
        shared.lock.lock()
        for type in handlerTypes {
            shared.handlers[type.kind] = type
        }
        shared.lock.unlock()
        shared.subscribeAppearanceIfNeeded()
    }

    // Palette/theme change triggers resync of color-sensitive kinds.
    private func subscribeAppearanceIfNeeded() {
        guard !appearanceSubscribed else { return }
        appearanceSubscribed = true
        let names: [Notification.Name] = [.paletteDidChange, .themeDidChange]
        appearanceObservers = names.map { name in
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: .main) { [weak self] _ in
                self?.sync(kinds: Set(WidgetSyncKind.allCases), reason: .manual)
            }
        }
    }

    // MARK: - Sync entry
    // Per-kind reentrancy guard; cheap kinds (<3s) run in parallel, expensive ones get an explicit timeout
    // so background push handlers stay inside iOS's 25-30s budget. Completion fires exactly once.
    func sync(
        kinds: Set<WidgetSyncKind>,
        reason: SyncReason,
        completion: ((SyncResult) -> Void)? = nil
    ) {
        // Capture the session scope on the caller thread (currentUser is written on main,
        // so reading here is safe) before hopping off to file I/O.
        guard let scopeId = UserSessionManager.shared.currentUser?.userId else {
            completion?(.skipped(reason: "no auth session"))
            return
        }

        // Hop off the caller thread before any Keychain read or AppGroup file I/O.
        // Launch-time syncs (sceneDidBecomeActive runs on main) must not touch main.
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self else {
                completion?(.skipped(reason: "service released"))
                return
            }

            let context = self.currentContext(scopeId: scopeId, reason: reason)

            let registered = kinds.compactMap { kind -> (WidgetSyncKind, WidgetSyncHandler.Type)? in
                guard let handlerType = self.handlers[kind] else { return nil }
                return (kind, handlerType)
            }

            if registered.isEmpty {
                completion?(.skipped(reason: "no handlers registered for requested kinds"))
                return
            }

            let isBackground = reason == .silentPush || reason == .visiblePush
            let expensiveTimeout: TimeInterval = isBackground ? 15 : 25
            let cheapThreshold: TimeInterval = 3

            let (cheap, expensive) = registered.reduce(into: ([(WidgetSyncKind, WidgetSyncHandler.Type)](), [(WidgetSyncKind, WidgetSyncHandler.Type)]())) { acc, pair in
                if pair.1.estimatedDuration < cheapThreshold {
                    acc.0.append(pair)
                } else {
                    acc.1.append(pair)
                }
            }

            let group = DispatchGroup()
            let resultsLock = NSLock()
            var results: [WidgetSyncKind: SyncResult] = [:]

            // A turned-away caller waits for the run in flight and then the rerun, each up to an
            // expensive handler's timeout. A silent push keeps its own 25 s ceiling.
            let recordRerun: (WidgetSyncKind) -> (SyncResult) -> Void = { kind in
                var isRecorded = false
                let recordedLock = NSLock()
                let record: (SyncResult) -> Void = { result in
                    recordedLock.lock()
                    defer { recordedLock.unlock() }
                    guard !isRecorded else { return }
                    isRecorded = true
                    resultsLock.lock()
                    results[kind] = result
                    resultsLock.unlock()
                    group.leave()
                }
                DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 2 * expensiveTimeout) {
                    record(.skipped(reason: "rerun wait timeout (\(Int(2 * expensiveTimeout))s)"))
                }
                return record
            }

            // Cheap kinds — parallel, no timeout
            for (kind, handlerType) in cheap {
                group.enter()
                guard self.claimInFlight(kind, reason: context.reason, waiter: { recordRerun(kind) }) != nil else {
                    continue
                }
                handlerType.sync(context: context, timeout: nil) { [weak self] result in
                    self?.releaseInFlight(kind)
                    resultsLock.lock()
                    results[kind] = result
                    resultsLock.unlock()
                    group.leave()
                }
            }

            // Expensive kinds — parallel but with timeout guard
            for (kind, handlerType) in expensive {
                group.enter()
                guard let generation = self.claimInFlight(kind, reason: context.reason, waiter: { recordRerun(kind) }) else {
                    continue
                }
                var completed = false
                let completedLock = NSLock()

                let fireOnce: (SyncResult) -> Void = { [weak self] result in
                    completedLock.lock()
                    defer { completedLock.unlock() }
                    guard !completed else { return }
                    completed = true
                    self?.releaseInFlight(kind)
                    resultsLock.lock()
                    results[kind] = result
                    resultsLock.unlock()
                    group.leave()
                }

                DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + expensiveTimeout) {
                    fireOnce(.skipped(reason: "expensive handler timeout (\(Int(expensiveTimeout))s)"))
                }

                var handlerContext = context
                handlerContext.isSuperseded = { [weak self] in
                    self?.isSuperseded(kind, generation: generation) ?? true
                }
                handlerType.sync(context: handlerContext, timeout: expensiveTimeout) { result in
                    fireOnce(result)
                }
            }

            group.notify(queue: .global(qos: .userInitiated)) {
                // Aggregate: success wins, then failure, else skipped.
                let aggregated: SyncResult = {
                    if results.values.contains(where: { if case .success = $0 { return true } else { return false } }) {
                        return .success
                    }
                    if let failure = results.values.first(where: { if case .failure = $0 { return true } else { return false } }) {
                        return failure
                    }
                    return .skipped(reason: "no handler produced success")
                }()
                completion?(aggregated)
            }
        }
    }

    // MARK: - Reentrancy
    // The run's generation, or nil when the kind is in flight and the caller was turned away.
    // `waiter` is made only for a turned-away caller: making it starts that caller's wait.
    private func claimInFlight(_ kind: WidgetSyncKind, reason: SyncReason, waiter: () -> (SyncResult) -> Void) -> Int? {
        lock.lock()
        defer { lock.unlock() }
        if inFlight.contains(kind) {
            pendingResync[kind] = (reason, (pendingResync[kind]?.waiters ?? []) + [waiter()])
            return nil
        }
        inFlight.insert(kind)
        let generation = (generations[kind] ?? 0) + 1
        generations[kind] = generation
        return generation
    }

    private func isSuperseded(_ kind: WidgetSyncKind, generation: Int) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return generations[kind] != generation
    }

    private func releaseInFlight(_ kind: WidgetSyncKind) {
        lock.lock()
        let pending = pendingResync.removeValue(forKey: kind)
        inFlight.remove(kind)
        lock.unlock()
        if let pending {
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                self?.sync(kinds: [kind], reason: pending.reason) { result in
                    pending.waiters.forEach { $0(result) }
                }
            }
        }
    }

    // MARK: - Context helpers
    // Scope is captured by the caller (on main) and passed in; the Keychain nonce read runs here, off main.
    func currentContext(scopeId: String, reason: SyncReason) -> WidgetSyncContext {
        let nonce: String
        if let existing = KeychainHelper.shared.read(key: .widgetSessionNonce) {
            nonce = existing
        } else {
            let new = UUID().uuidString
            KeychainHelper.shared.save(key: .widgetSessionNonce, value: new)
            nonce = new
        }

        return WidgetSyncContext(
            scopeId: scopeId,
            sessionNonce: nonce,
            language: LanguageHelper.selectedLanguage,
            theme: UserDefaultsWrapper.selected_theme,
            isPro: false,
            reason: reason
        )
    }
}
