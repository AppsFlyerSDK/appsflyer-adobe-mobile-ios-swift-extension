//
//  ViewController.swift
//  Adobe AEP Sample
//

import AEPCore
import AEPEdge
import AEPEdgeConsent
import AppsFlyerLib
import UIKit

private let testStateEvent = "testTrackState"
private let testActionEvent = "testTrackAction"

// Launch keys that the test panel can override with launch arguments, for example -inAppEventSetting none.
// true and false become Booleans. Use the "string:" prefix to send a string, for example string:true.
private let overridableConfigKeys = ["appsFlyerTrackAttrData", "inAppEventSetting", "experienceCloud.org"]
private let burstArgument = "burst"
private let burstSize = 101

/// The sample screen and the extension test panel. Each button sends an Adobe event or changes the SDK state.
/// The extension reports Adobe events to AppsFlyer when the Launch setting for in-app events allows it.
class ViewController: UIViewController {
    private let evtMap = ["currency": "ILS", "revenue": "200", "freehand": "param"]

    private let experienceEvent = ExperienceEvent(
        xdm: ["eventName": "Appsflyer Edge Event", "eventType": "SampleXDMEvent", "eventKey1": "eventVal1",
              "currency": "ILS", "revenue": "200"],
        data: ["customKey1": "customVal1", "customKey2": "customVal2"])

    private let configStatus = UILabel()
    private let customName = ViewController.textField(text: "custom_event", placeholder: "Event name")
    private let customRevenue = ViewController.textField(text: "9.99", placeholder: "Revenue (empty: none)")
    private let customCurrency = ViewController.textField(text: "USD", placeholder: "Currency (empty: none)")
    private let revenueAsNumber = UISwitch()

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .systemBackground
        layOut()
        applyLaunchArguments()
    }

    // MARK: - Layout

    private func layOut() {
        let title = UILabel()
        title.text = "Extension test panel"
        title.font = .preferredFont(forTextStyle: .headline)

        configStatus.text = "Launch configuration: no override in this launch"
        configStatus.font = .preferredFont(forTextStyle: .footnote)
        configStatus.numberOfLines = 0

        let switchLabel = UILabel()
        switchLabel.text = "Edge: send revenue as a number"
        let switchRow = UIStackView(arrangedSubviews: [switchLabel, revenueAsNumber])
        switchRow.spacing = 8

        let content = UIStackView(arrangedSubviews: [
            button("Track Action") { MobileCore.track(action: testActionEvent, data: self.evtMap) },
            button("Track State") { MobileCore.track(state: testStateEvent, data: self.evtMap) },
            button("Send Edge Event") { Edge.sendEvent(experienceEvent: self.experienceEvent) },
            title,
            configStatus,
            button("Reset configuration override") {
                MobileCore.clearUpdatedConfiguration()
                self.showConfigStatus("override cleared")
            },
            customName,
            customRevenue,
            customCurrency,
            switchRow,
            button("Track custom action") { MobileCore.track(action: self.text(self.customName), data: self.customContextData()) },
            button("Track custom state") { MobileCore.track(state: self.text(self.customName), data: self.customContextData()) },
            button("Send custom Edge event") { self.sendCustomEdgeEvent() },
            button("Track \(burstSize) actions") { self.trackBurst() },
            // The empty configuration update tells the extension about the stop and the start.
            // See "Known limitations" in the README.
            button("Stop AppsFlyer SDK") {
                AppsFlyerLib.shared().isStopped = true
                MobileCore.updateConfigurationWith(configDict: [:])
            },
            button("Start AppsFlyer SDK") {
                AppsFlyerLib.shared().isStopped = false
                MobileCore.updateConfigurationWith(configDict: [:])
                AppsFlyerLib.shared().start()
            },
            button("Edge consent: collect = yes") { self.updateCollectConsent("y") },
            button("Edge consent: collect = no") { self.updateCollectConsent("n") },
        ])
        content.axis = .vertical
        content.spacing = 10
        content.setCustomSpacing(24, after: content.arrangedSubviews[2])

        let scrollView = UIScrollView()
        scrollView.keyboardDismissMode = .onDrag
        scrollView.translatesAutoresizingMaskIntoConstraints = false
        content.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(scrollView)
        scrollView.addSubview(content)
        NSLayoutConstraint.activate([
            scrollView.topAnchor.constraint(equalTo: view.safeAreaLayoutGuide.topAnchor),
            scrollView.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            scrollView.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            scrollView.trailingAnchor.constraint(equalTo: view.trailingAnchor),
            content.topAnchor.constraint(equalTo: scrollView.contentLayoutGuide.topAnchor, constant: 16),
            content.bottomAnchor.constraint(equalTo: scrollView.contentLayoutGuide.bottomAnchor, constant: -16),
            content.leadingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.leadingAnchor, constant: 16),
            content.trailingAnchor.constraint(equalTo: scrollView.frameLayoutGuide.trailingAnchor, constant: -16),
        ])
    }

    private func button(_ title: String, _ action: @escaping () -> Void) -> UIButton {
        let button = ActionButton(type: .system)
        button.setTitle(title, for: .normal)
        button.setTitleColor(.white, for: .normal)
        button.backgroundColor = .systemBlue
        button.layer.cornerRadius = 8
        button.heightAnchor.constraint(greaterThanOrEqualToConstant: 40).isActive = true
        button.action = {
            sampleLog("Test panel: \(title)")
            action()
        }
        return button
    }

    private static func textField(text: String, placeholder: String) -> UITextField {
        let field = UITextField()
        field.text = text
        field.placeholder = placeholder
        field.borderStyle = .roundedRect
        field.autocorrectionType = .no
        field.autocapitalizationType = .none
        return field
    }

    // MARK: - Test panel

    // Runs before the Launch configuration arrives from the network, so the override applies to the first configuration.
    // Adobe keeps the override across launches until "Reset configuration override" clears it.
    private func applyLaunchArguments() {
        #if DEBUG
        let arguments = launchArguments()
        var override: [String: Any] = [:]
        for key in overridableConfigKeys {
            if let value = arguments[key] { override[key] = Self.configValue(value) }
        }
        if !override.isEmpty {
            MobileCore.updateConfigurationWith(configDict: override)
            showConfigStatus("override \(override)")
        }
        if arguments[burstArgument] == "true" { trackBurst() }
        #endif
    }

    /// Reads "-key value" pairs from the launch arguments.
    private func launchArguments() -> [String: String] {
        let arguments = Array(ProcessInfo.processInfo.arguments.dropFirst())
        var result: [String: String] = [:]
        var index = 0
        while index < arguments.count - 1 {
            let argument = arguments[index]
            if argument.hasPrefix("-") {
                result[String(argument.dropFirst())] = arguments[index + 1]
                index += 2
            } else {
                index += 1
            }
        }
        return result
    }

    private static func configValue(_ value: String) -> Any {
        switch value {
        case "true": return true
        case "false": return false
        default: return value.hasPrefix("string:") ? String(value.dropFirst("string:".count)) : value
        }
    }

    private func trackBurst() {
        (1...burstSize).forEach { MobileCore.track(action: "burst_\($0)", data: [:]) }
    }

    private func customContextData() -> [String: String] {
        var data: [String: String] = [:]
        if !text(customRevenue).isEmpty { data["revenue"] = text(customRevenue) }
        if !text(customCurrency).isEmpty { data["currency"] = text(customCurrency) }
        return data
    }

    private func sendCustomEdgeEvent() {
        // A whole number becomes an Int. Other numbers become a Double.
        var xdm: [String: Any] = customContextData()
        if revenueAsNumber.isOn, let revenue = xdm["revenue"] as? String {
            xdm["revenue"] = Int(revenue) ?? Double(revenue) ?? revenue
        }
        xdm["eventName"] = text(customName)
        Edge.sendEvent(experienceEvent: ExperienceEvent(xdm: xdm))
    }

    private func updateCollectConsent(_ value: String) {
        Consent.update(with: ["consents": ["collect": ["val": value]]])
    }

    private func showConfigStatus(_ status: String) {
        configStatus.text = "Launch configuration: \(status)"
        sampleLog("Test panel: Launch configuration \(status)")
    }

    private func text(_ field: UITextField) -> String {
        (field.text ?? "").trimmingCharacters(in: .whitespaces)
    }
}

/// A button that runs a closure on tap. The sample supports iOS 13, which has no UIAction for buttons.
private final class ActionButton: UIButton {
    var action: (() -> Void)?

    override init(frame: CGRect) {
        super.init(frame: frame)
        addTarget(self, action: #selector(tapped), for: .touchUpInside)
    }

    required init?(coder: NSCoder) {
        super.init(coder: coder)
        addTarget(self, action: #selector(tapped), for: .touchUpInside)
    }

    @objc private func tapped() {
        action?()
    }
}
