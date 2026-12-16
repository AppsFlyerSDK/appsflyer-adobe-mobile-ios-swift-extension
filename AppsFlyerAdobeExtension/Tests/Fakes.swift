//
//  Fakes.swift
//  AppsFlyerAdobeExtensionTests
//

import AEPCore
import AppsFlyerLib
import Foundation
@testable import AppsFlyerAdobeAEPExtension

final class FakeAdapterReporter: NSObject, AdapterReporter {
    struct PluginInfo {
        let plugin: Plugin
        let version: String
        let additionalParams: [String: String]?
    }

    private let lock = NSLock()
    private var _events: [(name: String, values: [String: Any]?)] = []
    private var _pluginInfos: [PluginInfo] = []

    var events: [(name: String, values: [String: Any]?)] { lock.lock(); defer { lock.unlock() }; return _events }
    var eventNames: [String] { events.map(\.name) }
    var pluginInfos: [PluginInfo] { lock.lock(); defer { lock.unlock() }; return _pluginInfos }

    /// Runs inside `reportEvent`, so a test can call back into the bridge from there.
    var onReport: (() -> Void)?

    func reportEvent(name: String, values: [String: Any]?) {
        lock.lock()
        _events.append((name, values))
        lock.unlock()
        onReport?()
    }

    func reportPluginInfo(plugin: Plugin, version: String, additionalParams: [String: String]?) {
        lock.lock(); defer { lock.unlock() }
        _pluginInfos.append(PluginInfo(plugin: plugin, version: version, additionalParams: additionalParams))
    }
}

/// Records every SDK call. Tests read `calls` to prove that the bridge calls nothing else.
final class FakeAppsFlyerGateway: AppsFlyerGateway {
    enum Call: Equatable {
        case isStopped, appsFlyerUID, sdkVersion, register, unregister
    }

    private let lock = NSLock()
    private var _calls: [Call] = []
    private var _stopped = false
    private var _nextReporters: [AdapterReporter?] = []

    /// The reporter that registration returns when no queued result is left.
    var reporter: FakeAdapterReporter? = FakeAdapterReporter()
    /// Runs inside `registerAdapterListener`, before it returns.
    var onRegister: (() -> Void)?

    var calls: [Call] { lock.lock(); defer { lock.unlock() }; return _calls }
    var registerCount: Int { calls.filter { $0 == .register }.count }
    var unregisterCount: Int { calls.filter { $0 == .unregister }.count }

    var stopped: Bool {
        get { lock.lock(); defer { lock.unlock() }; return _stopped }
        set { lock.lock(); _stopped = newValue; lock.unlock() }
    }

    /// Results for the next registrations, in order. Then `reporter` is used.
    func queueRegistrationResults(_ results: AdapterReporter?...) {
        lock.lock(); defer { lock.unlock() }
        _nextReporters.append(contentsOf: results)
    }

    private func record(_ call: Call) {
        lock.lock(); defer { lock.unlock() }
        _calls.append(call)
    }

    var isStopped: Bool {
        record(.isStopped)
        return stopped
    }

    var appsFlyerUID: String {
        record(.appsFlyerUID)
        return "test-af-uid"
    }

    var sdkVersion: String {
        record(.sdkVersion)
        return "7.1.0-test"
    }

    func registerAdapterListener(_ listener: AdapterListener) -> AdapterReporter? {
        record(.register)
        onRegister?()
        if stopped { return nil }
        lock.lock(); defer { lock.unlock() }
        if !_nextReporters.isEmpty { return _nextReporters.removeFirst() }
        return reporter
    }

    func unregisterAdapterListener(_ listener: AdapterListener) {
        record(.unregister)
    }
}

final class FakeAdobeGateway: AdobeGateway {
    struct EdgeEvent {
        let action: String
        let xdm: [String: Any]
    }

    private let lock = NSLock()
    private var _actions: [(action: String, contextData: [String: String])] = []
    private var _edgeEvents: [EdgeEvent] = []
    private var _scheduled: [(delay: TimeInterval, task: () -> Void)] = []

    /// Runs inside every output call, so a test can call back into the bridge from there.
    var onOutput: (() -> Void)?

    var actions: [(action: String, contextData: [String: String])] { lock.lock(); defer { lock.unlock() }; return _actions }
    var edgeEvents: [EdgeEvent] { lock.lock(); defer { lock.unlock() }; return _edgeEvents }
    var scheduledDelays: [TimeInterval] { lock.lock(); defer { lock.unlock() }; return _scheduled.map(\.delay) }

    func trackAction(_ action: String, contextData: [String: String]) {
        lock.lock()
        _actions.append((action, contextData))
        lock.unlock()
        onOutput?()
    }

    func sendEdgeEvent(_ action: String, xdm: [String: Any]) {
        lock.lock()
        _edgeEvents.append(EdgeEvent(action: action, xdm: xdm))
        lock.unlock()
        onOutput?()
    }

    func schedule(after seconds: TimeInterval, _ task: @escaping () -> Void) {
        lock.lock(); defer { lock.unlock() }
        _scheduled.append((seconds, task))
    }

    /// Runs only the oldest scheduled task, as if only its time came.
    func runOldestScheduledTask() {
        lock.lock()
        let task = _scheduled.isEmpty ? nil : _scheduled.removeFirst().task
        lock.unlock()
        task?()
    }

    /// Runs the scheduled tasks in order, as if their time came.
    func runScheduledTasks() {
        lock.lock()
        let tasks = _scheduled
        _scheduled.removeAll()
        lock.unlock()
        tasks.forEach { $0.task() }
    }
}
