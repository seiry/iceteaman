import AppKit
import DoppioShared

final class ThresholdSliderView: NSView {
    private static let step = 5

    var onCommit: ((Int) -> Void)?

    private let label = NSTextField(labelWithString: "")
    private let slider = NSSlider(value: 0, minValue: 0, maxValue: 100, target: nil, action: nil)

    var threshold: Int {
        get { Int(slider.integerValue) }
        set {
            slider.integerValue = newValue
            updateLabel()
        }
    }

    var isEnabled: Bool {
        get { slider.isEnabled }
        set {
            slider.isEnabled = newValue
            label.textColor = newValue ? .labelColor : .disabledControlTextColor
        }
    }

    init() {
        super.init(frame: NSRect(x: 0, y: 0, width: 260, height: 54))
        label.font = .menuFont(ofSize: 0)
        slider.numberOfTickMarks = Settings.thresholdRange.upperBound / Self.step + 1
        slider.allowsTickMarkValuesOnly = true
        slider.isContinuous = true
        slider.target = self
        slider.action = #selector(sliderMoved)
        for view in [label, slider] {
            view.translatesAutoresizingMaskIntoConstraints = false
            addSubview(view)
        }
        NSLayoutConstraint.activate([
            label.topAnchor.constraint(equalTo: topAnchor, constant: 4),
            label.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 22),
            label.trailingAnchor.constraint(lessThanOrEqualTo: trailingAnchor, constant: -14),
            slider.topAnchor.constraint(equalTo: label.bottomAnchor, constant: 4),
            slider.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 20),
            slider.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -14),
        ])
        updateLabel()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    @objc private func sliderMoved() {
        updateLabel()
        if NSApp.currentEvent?.type == .leftMouseUp {
            onCommit?(threshold)
        }
    }

    private func updateLabel() {
        label.stringValue = threshold == 0
            ? "On battery: stay awake until empty"
            : "On battery: stay awake down to \(threshold)%"
    }
}
