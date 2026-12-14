import AppKit
import IceTeaManShared

final class SettingsWindowController: NSWindowController {
    private static let contentWidth: CGFloat = 440
    private static let thresholdStep = 5

    private let model: AppModel

    private let appIcon = NSImageView(image: NSApp.applicationIconImage)
    private let statusDot = NSImageView()
    private let headline = NSTextField(labelWithString: "")
    private let keepAwakeCheckbox = NSButton(checkboxWithTitle: localized("menu.keepAwake"), target: nil, action: nil)
    private let floorSlider = NSSlider(value: Double(Settings.defaultThreshold), minValue: 0, maxValue: 100, target: nil, action: nil)
    private let floorValue = NSTextField(labelWithString: "")
    private let launchAtLoginCheckbox = NSButton(checkboxWithTitle: localized("menu.launchAtLogin"), target: nil, action: nil)
    private let helperStatus = NSTextField(labelWithString: "")
    private let helperPrimaryButton = NSButton(title: "", target: nil, action: nil)
    private let helperUninstallButton = NSButton(title: localized("menu.uninstallHelper"), target: nil, action: nil)
    private let openLogButton = NSButton(title: localized("settings.openLog"), target: nil, action: nil)
    private let powerValue = NSTextField(labelWithString: "")
    private let batteryValue = NSTextField(labelWithString: "")
    private let lidValue = NSTextField(labelWithString: "")
    private let sleepValue = NSTextField(labelWithString: "")

    init(model: AppModel) {
        self.model = model
        let window = NSWindow(contentRect: .zero, styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = localized("settings.title")
        window.isReleasedWhenClosed = false
        super.init(window: window)
        configureControls()
        let content = buildContent()
        window.contentView = content
        window.setContentSize(content.fittingSize)
        window.center()
        model.observe { [weak self] _ in self?.render() }
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    func show() {
        model.refresh()
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
        window?.makeFirstResponder(nil)
    }

    private func configureControls() {
        keepAwakeCheckbox.target = self
        keepAwakeCheckbox.action = #selector(keepAwakeChanged)
        floorSlider.numberOfTickMarks = Settings.thresholdRange.upperBound / Self.thresholdStep + 1
        floorSlider.allowsTickMarkValuesOnly = true
        floorSlider.isContinuous = true
        floorSlider.target = self
        floorSlider.action = #selector(floorChanged)
        floorValue.font = .monospacedDigitSystemFont(ofSize: NSFont.systemFontSize, weight: .semibold)
        floorValue.alignment = .right
        floorValue.widthAnchor.constraint(equalToConstant: 48).isActive = true
        launchAtLoginCheckbox.target = self
        launchAtLoginCheckbox.action = #selector(launchAtLoginChanged)
        for (button, action) in [(helperPrimaryButton, #selector(helperPrimaryAction)),
                                 (helperUninstallButton, #selector(uninstallHelper)),
                                 (openLogButton, #selector(openLog))] {
            button.bezelStyle = .rounded
            button.target = self
            button.action = action
        }
        statusDot.image = NSImage(systemSymbolName: "circle.fill", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 9, weight: .regular))
        headline.lineBreakMode = .byTruncatingTail
    }

    private func buildContent() -> NSView {
        let general = card(localized("settings.general"), [
            keepAwakeCheckbox,
            detail(localized("settings.keepAwake.detail")),
            spacer(4),
            row([label(localized("settings.floor")), floorSlider, floorValue]),
            detail(localized("settings.floor.detail")),
            spacer(4),
            launchAtLoginCheckbox,
        ])
        let helper = card(localized("settings.helper"), [
            helperStatus,
            detail(localized("settings.helper.detail")),
            row([helperPrimaryButton, helperUninstallButton, NSView(), openLogButton]),
        ])
        let grid = NSGridView(views: [
            [label(localized("settings.now.power")), powerValue],
            [label(localized("settings.now.battery")), batteryValue],
            [label(localized("settings.now.lid")), lidValue],
            [label(localized("settings.now.sleep")), sleepValue],
        ])
        grid.column(at: 0).xPlacement = .leading
        grid.column(at: 0).width = 96
        grid.setContentHuggingPriority(.required, for: .horizontal)
        grid.rowSpacing = 6
        grid.columnSpacing = 12
        for index in 0..<grid.numberOfRows {
            (grid.cell(atColumnIndex: 0, rowIndex: index).contentView as? NSTextField)?.textColor = .secondaryLabelColor
        }
        let now = card(localized("settings.now"), [grid])

        let stack = NSStackView(views: [header(), general, helper, now])
        stack.orientation = .vertical
        stack.alignment = .leading
        stack.spacing = 14
        stack.translatesAutoresizingMaskIntoConstraints = false
        for view in [general, helper, now] {
            view.widthAnchor.constraint(equalToConstant: Self.contentWidth).isActive = true
        }
        let container = NSView()
        container.addSubview(stack)
        let margin: CGFloat = 20
        NSLayoutConstraint.activate([
            stack.topAnchor.constraint(equalTo: container.topAnchor, constant: margin),
            stack.bottomAnchor.constraint(equalTo: container.bottomAnchor, constant: -margin),
            stack.leadingAnchor.constraint(equalTo: container.leadingAnchor, constant: margin),
            stack.trailingAnchor.constraint(equalTo: container.trailingAnchor, constant: -margin),
        ])
        return container
    }

    private func header() -> NSView {
        appIcon.widthAnchor.constraint(equalToConstant: 56).isActive = true
        appIcon.heightAnchor.constraint(equalToConstant: 56).isActive = true
        let name = NSTextField(labelWithString: AppIdentity.displayName)
        name.font = .systemFont(ofSize: 20, weight: .bold)
        let version = NSTextField(labelWithString: AppIdentity.version)
        version.textColor = .tertiaryLabelColor
        let titleRow = row([name, version])
        titleRow.alignment = .firstBaseline
        let statusRow = row([statusDot, headline])
        statusRow.spacing = 6
        let text = NSStackView(views: [titleRow, statusRow])
        text.orientation = .vertical
        text.alignment = .leading
        text.spacing = 4
        let header = row([appIcon, text])
        header.spacing = 14
        return header
    }

    private func card(_ title: String, _ views: [NSView]) -> NSView {
        let heading = NSTextField(labelWithString: title)
        heading.font = .systemFont(ofSize: NSFont.systemFontSize, weight: .semibold)
        let content = NSStackView(views: views)
        content.orientation = .vertical
        content.alignment = .leading
        content.spacing = 6
        content.translatesAutoresizingMaskIntoConstraints = false

        let surface = Self.surface(around: content)
        for view in views where view is NSStackView || view.isKind(of: NSTextField.self) {
            view.widthAnchor.constraint(lessThanOrEqualTo: content.widthAnchor).isActive = true
        }
        let section = NSStackView(views: [heading, surface])
        section.orientation = .vertical
        section.alignment = .leading
        section.spacing = 6
        surface.widthAnchor.constraint(equalTo: section.widthAnchor).isActive = true
        return section
    }

    /// Liquid Glass on macOS 26 and later; a rounded card everywhere else.
    private static func surface(around content: NSView) -> NSView {
        let holder = NSView()
        holder.addSubview(content)
        NSLayoutConstraint.activate([
            content.topAnchor.constraint(equalTo: holder.topAnchor, constant: 12),
            content.bottomAnchor.constraint(equalTo: holder.bottomAnchor, constant: -12),
            content.leadingAnchor.constraint(equalTo: holder.leadingAnchor, constant: 14),
            content.trailingAnchor.constraint(equalTo: holder.trailingAnchor, constant: -14),
        ])
        if #available(macOS 26, *) {
            let glass = NSGlassEffectView()
            glass.style = .regular
            glass.cornerRadius = 14
            glass.contentView = holder
            return glass
        }
        let box = NSBox()
        box.boxType = .custom
        box.cornerRadius = 10
        box.borderColor = .separatorColor
        box.fillColor = .controlBackgroundColor
        box.contentViewMargins = .zero
        box.contentView = holder
        return box
    }

    private func row(_ views: [NSView]) -> NSStackView {
        let row = NSStackView(views: views)
        row.orientation = .horizontal
        row.alignment = .centerY
        row.spacing = 8
        return row
    }

    private func label(_ text: String) -> NSTextField {
        NSTextField(labelWithString: text)
    }

    private func detail(_ text: String) -> NSTextField {
        let field = NSTextField(wrappingLabelWithString: text)
        field.font = .systemFont(ofSize: NSFont.smallSystemFontSize)
        field.textColor = .secondaryLabelColor
        field.preferredMaxLayoutWidth = Self.contentWidth - 28
        return field
    }

    private func spacer(_ height: CGFloat) -> NSView {
        let view = NSView()
        view.heightAnchor.constraint(equalToConstant: height).isActive = true
        return view
    }

    private func render() {
        let state = model.state
        let status = model.status
        headline.stringValue = StatusText.headline(for: state)
        statusDot.contentTintColor = StatusText.color(for: state)
        appIcon.image = status?.sleepDisabled == true ? NSApp.applicationIconImage : NSImage(named: "AppIconEmpty")

        keepAwakeCheckbox.isEnabled = status != nil
        keepAwakeCheckbox.state = status?.settings.enabled == true ? .on : .off
        floorSlider.isEnabled = status?.settings.enabled == true
        if let status, !isDraggingSlider {
            floorSlider.integerValue = status.settings.batteryThreshold
        }
        updateFloorLabel()
        launchAtLoginCheckbox.state = model.launchesAtLogin ? .on : .off

        switch state {
        case .notInstalled:
            helperStatus.stringValue = localized("status.notInstalled")
            helperPrimaryButton.title = localized("menu.installHelper")
        case .needsApproval:
            helperStatus.stringValue = localized("status.needsApproval")
            helperPrimaryButton.title = localized("settings.helper.approve")
        case .unreachable:
            helperStatus.stringValue = StatusText.headline(for: state)
            helperPrimaryButton.title = localized("menu.reinstallHelper")
        case let .running(running):
            helperStatus.stringValue = localized("settings.helper.running", running.helperVersion)
        }
        helperPrimaryButton.isHidden = status != nil
        helperUninstallButton.isHidden = !model.isHelperRegistered

        let unknown = "–"
        powerValue.stringValue = status.map { localized($0.power.source == .ac ? "value.adapter" : "value.battery") } ?? unknown
        batteryValue.stringValue = status.map(StatusText.percent) ?? unknown
        lidValue.stringValue = status.map { localized($0.power.lidClosed ? "value.lidClosed" : "value.lidOpen") } ?? unknown
        sleepValue.stringValue = status.map { localized($0.sleepDisabled ? "value.sleepBlocked" : "value.sleepAllowed") } ?? unknown
    }

    private var isDraggingSlider: Bool {
        NSApp.currentEvent?.type == .leftMouseDragged && window?.firstResponder === floorSlider
    }

    private func updateFloorLabel() {
        floorValue.stringValue = "\(floorSlider.integerValue)%"
    }

    @objc private func keepAwakeChanged() {
        let enabled = keepAwakeCheckbox.state == .on
        model.update { $0.enabled = enabled }
    }

    @objc private func floorChanged() {
        updateFloorLabel()
        guard NSApp.currentEvent?.type == .leftMouseUp else { return }
        let threshold = floorSlider.integerValue
        model.update { $0.batteryThreshold = threshold }
    }

    @objc private func launchAtLoginChanged() {
        do {
            try model.setLaunchesAtLogin(launchAtLoginCheckbox.state == .on)
        } catch {
            Alerts.present(localized("error.launchAtLogin"), error)
        }
    }

    @objc private func helperPrimaryAction() {
        if case .needsApproval = model.state {
            model.openApprovalSettings()
            return
        }
        do {
            try model.installHelper()
        } catch {
            Alerts.present(localized("error.install"), error)
        }
    }

    @objc private func uninstallHelper() {
        do {
            try model.uninstallHelper()
        } catch {
            Alerts.present(localized("error.uninstall"), error)
        }
    }

    @objc private func openLog() {
        model.openLog()
    }
}
