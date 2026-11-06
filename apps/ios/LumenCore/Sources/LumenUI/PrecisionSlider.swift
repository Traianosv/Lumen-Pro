// Reusable precision slider (PRD 7.1 "Precise input"; behaviour in
// PrecisionSliderModel). Typed value: tap the number. Fine drag: two fingers
// on iPad (10x), Option-drag on Mac. Keyboard: arrows, Shift for 10 steps.
// Double-tap resets. VoiceOver: adjustable element (PRD 5.6).
//
// onKeyPress(keys:phases:action:): https://developer.apple.com/documentation/swiftui/view/onkeypress(keys:phases:action:)
// accessibilityAdjustableAction: https://developer.apple.com/documentation/swiftui/view/accessibilityadjustableaction(_:)
// UIPanGestureRecognizer.minimumNumberOfTouches: https://developer.apple.com/documentation/uikit/uipangesturerecognizer/minimumnumberoftouches
import SwiftUI

#if os(macOS)
    import AppKit
#endif

public struct PrecisionSlider: View {
    let title: String
    let identifier: String
    @Binding var model: PrecisionSliderModel
    let palette: Palette

    @State private var editing = false
    @State private var draft = ""
    @State private var lastX: CGFloat?
    @FocusState private var fieldFocused: Bool
    @FocusState private var sliderFocused: Bool

    public init(title: String, identifier: String, model: Binding<PrecisionSliderModel>, palette: Palette) {
        self.title = title
        self.identifier = identifier
        _model = model
        self.palette = palette
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(title).foregroundStyle(palette.textColor)
                Spacer()
                valueField
            }
            .font(.callout)
            track
        }
        .padding(.vertical, 4)
        .focusable()
        .focused($sliderFocused)
        .onKeyPress(keys: [.leftArrow, .rightArrow, .upArrow, .downArrow]) { press in
            let up = press.key == .rightArrow || press.key == .upArrow
            model.nudge(up: up, large: press.modifiers.contains(.shift))
            return .handled
        }
    }

    @ViewBuilder private var valueField: some View {
        if editing {
            TextField(title, text: $draft)
                .textFieldStyle(.plain)
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .frame(width: 90)
                .focused($fieldFocused)
                .onSubmit(commit)
                .onChange(of: fieldFocused) { _, focused in if !focused { commit() } }
                .accessibilityIdentifier("slider.\(identifier).field")
        } else {
            Text(model.text())
                .monospacedDigit()
                .foregroundStyle(palette.secondaryTextColor)
                .onTapGesture {
                    draft = model.text().replacingOccurrences(of: model.spec.unit, with: "")
                    editing = true
                    fieldFocused = true
                }
                .accessibilityLabel(title + " " + L10n.string("slider.value", "value"))
                .accessibilityValue(model.text())
                .accessibilityHint(L10n.string("slider.typeHint", "Tap to type a value"))
                .accessibilityAddTraits(.isButton)
                .accessibilityIdentifier("slider.\(identifier).value")
        }
    }

    private func commit() {
        model.setTyped(draft)
        editing = false
    }

    private var track: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let zero = model.spec.range.contains(model.spec.defaultValue)
                ? (model.spec.defaultValue - model.spec.range.lowerBound) / (model.spec.range.upperBound - model.spec.range.lowerBound)
                : 0
            ZStack(alignment: .leading) {
                Capsule().fill(palette.controlColor).frame(height: 4)
                // Fill from the default (centre for ±sliders) to the value.
                Capsule().fill(palette.secondaryTextColor)
                    .frame(width: abs(model.fraction - zero) * width, height: 4)
                    .offset(x: min(model.fraction, zero) * width)
                Circle().fill(palette.textColor)
                    .frame(width: 16, height: 16)
                    .offset(x: model.fraction * width - 8)
            }
            .frame(maxHeight: .infinity)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { g in
                        let dx = g.location.x - (lastX ?? g.startLocation.x)
                        lastX = g.location.x
                        model.drag(by: dx, trackWidth: width, fine: Self.fineModifierHeld)
                    }
                    .onEnded { _ in lastX = nil })
            .onTapGesture(count: 2) { model.reset() }
            #if os(iOS)
                .overlay(TwoFingerPan { dx in model.drag(by: dx, trackWidth: width, fine: true) })
            #endif
        }
        .frame(height: 22)
        // VoiceOver: the track is one adjustable element (PRD 5.6); the value
        // above it stays a separate button for typed entry.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(model.text())
        .accessibilityHint(L10n.string("slider.hint", "Swipe up or down to adjust"))
        .accessibilityAdjustableAction { direction in
            switch direction {
            case .increment: model.nudge(up: true, large: false)
            case .decrement: model.nudge(up: false, large: false)
            @unknown default: break
            }
        }
        .accessibilityIdentifier("slider.\(identifier)")
    }

    static var fineModifierHeld: Bool {
        #if os(macOS)
            NSEvent.modifierFlags.contains(.option)
        #else
            false
        #endif
    }
}

#if os(iOS)
    import UIKit

    /// Two-finger horizontal pan for 10x fine adjustment (PRD 7.1). A one-finger
    /// drag falls through to the SwiftUI drag gesture.
    struct TwoFingerPan: UIViewRepresentable {
        let onDelta: (CGFloat) -> Void

        func makeCoordinator() -> Coordinator { Coordinator(onDelta: onDelta) }

        func makeUIView(context: Context) -> UIView {
            let view = UIView()
            view.backgroundColor = .clear
            let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pan(_:)))
            pan.minimumNumberOfTouches = 2
            pan.maximumNumberOfTouches = 2
            pan.cancelsTouchesInView = false
            view.addGestureRecognizer(pan)
            return view
        }

        func updateUIView(_ view: UIView, context: Context) { context.coordinator.onDelta = onDelta }

        @MainActor
        final class Coordinator: NSObject {
            var onDelta: (CGFloat) -> Void
            init(onDelta: @escaping (CGFloat) -> Void) { self.onDelta = onDelta }

            @objc func pan(_ g: UIPanGestureRecognizer) {
                let dx = g.translation(in: g.view).x
                g.setTranslation(.zero, in: g.view)
                onDelta(dx)
            }
        }
    }
#endif
