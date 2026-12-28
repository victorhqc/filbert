import Core
import SwiftUI

struct AllowanceDetailsButton: View {
    let details: AllowanceDetailsPresentation
    let usedColor: Color

    @State private var isPresented = false
    @State private var restoreKeyboardFocus = false
    @State private var restoreAccessibilityFocus = false
    @FocusState private var isButtonFocused: Bool
    @AccessibilityFocusState private var isButtonAccessibilityFocused: Bool

    var body: some View {
        let label = String(displayLocalized: "Show allowance details", bundle: .module)
        Button {
            if !isPresented {
                restoreKeyboardFocus = isButtonFocused
                restoreAccessibilityFocus = isButtonAccessibilityFocused
            }
            isPresented.toggle()
        } label: {
            Image(systemName: "info.circle")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.borderless)
        .focused($isButtonFocused)
        .accessibilityLabel(label)
        .accessibilityFocused($isButtonAccessibilityFocused)
        .help(label)
        .popover(isPresented: $isPresented, arrowEdge: .bottom) {
            AllowanceDetailsPopover(details: details, usedColor: usedColor)
                .onExitCommand { isPresented = false }
        }
        .onChange(of: isPresented) { _, presented in
            guard !presented else { return }
            if restoreKeyboardFocus {
                isButtonFocused = true
            }
            if restoreAccessibilityFocus {
                isButtonAccessibilityFocused = true
            }
        }
    }
}

private struct AllowanceDetailsPopover: View {
    let details: AllowanceDetailsPresentation
    let usedColor: Color

    @AccessibilityFocusState private var isHeaderFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            dayHeader

            VStack(alignment: .leading, spacing: 2) {
                Text(details.headline.title)
                    .font(details.headline.caption == nil ? .title2 : .largeTitle)
                    .fontWeight(.semibold)
                    .monospacedDigit()
                if let caption = details.headline.caption {
                    Text(caption).font(.callout)
                }
            }
            .accessibilityElement(children: .combine)

            VStack(spacing: 8) {
                ForEach(details.comparisons, id: \.kind) { comparison in
                    comparisonRow(comparison)
                }
            }

            Text(details.dayBoundary)
                .font(.caption)
                .foregroundStyle(.secondary)

            if let reset = details.resetSummary {
                Divider()
                VStack(alignment: .leading, spacing: 2) {
                    Text(reset.title)
                        .font(.callout.weight(.semibold))
                        .monospacedDigit()
                    if let explanation = reset.explanation {
                        Text(explanation)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .accessibilityLabel(reset.spokenExplanation ?? explanation)
                    }
                }
            }
        }
        .frame(width: 270, alignment: .leading)
        .fixedSize(horizontal: false, vertical: true)
        .padding(14)
        .accessibilityElement(children: .contain)
        .onAppear { isHeaderFocused = true }
    }

    private var dayHeader: some View {
        ViewThatFits(in: .horizontal) {
            HStack {
                Text(details.dayLabel)
                    .fixedSize()
                Spacer(minLength: 8)
                Text(details.dayEnd)
                    .fixedSize()
            }

            Text(details.dayHeader)
        }
        .font(.caption.monospacedDigit())
        .foregroundStyle(.secondary)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(AllowanceForecastPresentation.joinedSentences([details.dayLabel, details.spokenDayEnd]))
        .accessibilityFocused($isHeaderFocused)
    }

    private func comparisonRow(_ comparison: AllowanceDetailsPresentation.Comparison) -> some View {
        let color = comparison.kind == .used ? usedColor : Color.secondary
        return VStack(spacing: 3) {
            HStack(alignment: .firstTextBaseline) {
                Text(comparison.label)
                Spacer(minLength: 8)
                Text(comparison.value)
                    .monospacedDigit()
                    .fixedSize()
            }
            .font(.callout)

            GeometryReader { geometry in
                ZStack(alignment: .leading) {
                    Capsule().fill(.secondary.opacity(0.15))
                    if comparison.fillFraction > 0 {
                        Capsule().fill(color)
                            .frame(width: geometry.size.width * comparison.fillFraction)
                    }
                }
            }
            .frame(height: 5)
            .accessibilityHidden(true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(comparison.label)
        .accessibilityValue(comparison.value)
    }
}
