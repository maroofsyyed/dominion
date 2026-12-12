import SwiftUI

/// The one onboarding layout (docs/DESIGN_DIRECTION.md, "Onboarding layout"): a thin lime progress bar
/// with Back, one title (two lines max), one supporting line, the content, then one primary capsule,
/// plus "Skip" only where the step is optional. Every step uses it, so siblings never differ.
struct OnboardingStep<Content: View>: View {
    /// 0...1 through onboarding.
    let progress: Double
    var onBack: (() -> Void)? = nil
    let title: String
    let subtitle: String?
    let primaryTitle: String
    let primaryID: String
    var primaryEnabled = true
    let primary: () -> Void
    var skipTitle: String? = nil
    var skipID: String? = nil
    var skip: (() -> Void)? = nil
    @ViewBuilder let content: () -> Content

    static var totalSteps: Double { 11 }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 12) {
                if let onBack {
                    Button(action: onBack) {
                        Image(systemName: "chevron.left").font(.body.weight(.semibold)).frame(width: 44, height: 44)
                    }
                    .accessibilityLabel("Back")
                    .accessibilityIdentifier("onboardingBack")
                }
                ProgressBar(value: progress)
            }
            .frame(height: 44)
            Text(title)
                .font(Theme.display(30))
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 24)
            if let subtitle {
                Text(subtitle)
                    .font(Theme.body)
                    .foregroundStyle(Theme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 8)
            }
            // Scrolls when it must (large text sizes), so every option stays reachable.
            ScrollView {
                content()
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .scrollBounceBehavior(.basedOnSize)
            .padding(.top, 24)
            .frame(maxHeight: .infinity, alignment: .top)
            Button(action: primary) {
                Text(primaryTitle)
                    .font(Theme.body.weight(.semibold))
                    .foregroundStyle(Theme.onAccent)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(Theme.accent.opacity(primaryEnabled ? 1 : 0.35), in: Capsule())
            }
            .disabled(!primaryEnabled)
            .accessibilityIdentifier(primaryID)
            if let skipTitle, let skipID, let skip {
                Button(skipTitle, action: skip)
                    .font(Theme.body.weight(.semibold))
                    .foregroundStyle(Theme.textSecondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
                    .padding(.top, 4)
                    .accessibilityIdentifier(skipID)
            }
        }
        .padding(.horizontal, Theme.padding + 8)
        .padding(.bottom, 16)
    }
}

/// Thin lime progress bar.
private struct ProgressBar: View {
    let value: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(Theme.surfaceRaised)
                Capsule().fill(Theme.accent).frame(width: geo.size.width * min(max(value, 0), 1))
            }
        }
        .frame(height: 4)
        // Decoration: the step's title says where you are; a 4 pt bar isn't something to touch.
        .accessibilityHidden(true)
    }
}

/// A 72 pt choice card: SF Symbol, title and one-line detail, lime border when selected.
struct ChoiceCard: View {
    let symbol: String
    let title: String
    let detail: String?
    let selected: Bool

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .foregroundStyle(.white)
                .frame(width: 28)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(Theme.body.weight(.semibold))
                if let detail { Text(detail).font(Theme.caption).foregroundStyle(Theme.textSecondary) }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Theme.padding)
        .frame(maxWidth: .infinity, minHeight: 72, alignment: .leading)
        .background(Theme.surface, in: RoundedRectangle(cornerRadius: Theme.corner))
        .overlay(RoundedRectangle(cornerRadius: Theme.corner).stroke(selected ? Theme.accent : .clear, lineWidth: 2))
        .contentShape(Rectangle())
    }
}
