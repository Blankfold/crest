import SwiftUI

/// The one prominent action on a screen: an accent fill with a label in `onAccent`
/// (D-41: the accent is a fill, its label is never orange). White on either orange fails
/// contrast, so the label colour comes from the palette.
struct PrimaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(SteadyFont.body.weight(.medium))
            .foregroundStyle(SteadyColor.onAccent)
            .padding(.horizontal, Spacing.m)
            .padding(.vertical, Spacing.xs + Spacing.xxs)
            .background(SteadyColor.accent, in: RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
            // A plain opacity change, no animation (Reduce Motion needs nothing special).
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
            .contentShape(RoundedRectangle(cornerRadius: Radius.control, style: .continuous))
    }
}

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var steadyPrimary: PrimaryButtonStyle { PrimaryButtonStyle() }
}

/// The action next to a primary one (Cancel, Delete): the same size, on a quiet fill.
struct SecondaryButtonStyle: ButtonStyle {
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
        configuration.label
            .font(SteadyFont.body.weight(.medium))
            .foregroundStyle(SteadyColor.textPrimary)
            .padding(.horizontal, Spacing.m)
            .padding(.vertical, Spacing.xs + Spacing.xxs)
            .background(SteadyColor.raised, in: shape)
            .overlay(shape.strokeBorder(SteadyColor.separator))
            .opacity(isEnabled ? (configuration.isPressed ? 0.8 : 1) : 0.4)
            .contentShape(shape)
    }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    static var steadySecondary: SecondaryButtonStyle { SecondaryButtonStyle() }
}

/// A small on/off chip: accent fill with an `onAccent` label when on (D-41). A disabled chip
/// is dimmed by the button itself.
struct ChipToggleStyle: ToggleStyle {
    func makeBody(configuration: Configuration) -> some View {
        let shape = RoundedRectangle(cornerRadius: Radius.control, style: .continuous)
        Button {
            configuration.isOn.toggle()
        } label: {
            configuration.label
                .font(SteadyFont.label)
                .foregroundStyle(configuration.isOn
                    ? AnyShapeStyle(SteadyColor.onAccent) : AnyShapeStyle(SteadyColor.textSecondary))
                .frame(minWidth: 28, minHeight: 22)
                .background(configuration.isOn
                    ? AnyShapeStyle(SteadyColor.accent) : AnyShapeStyle(SteadyColor.raised), in: shape)
                .overlay(shape.strokeBorder(SteadyColor.separator))
                .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(configuration.isOn ? .isSelected : [])
    }
}

/// A calm placeholder for a page with nothing in it yet (D-42: marked, never nagging), with an
/// optional button under the text. It fills the page itself: don't wrap it in `fixedSize`, which
/// makes the split view taller than the window and pushes the sidebar out of sight.
struct EmptyStateView<Actions: View>: View {
    let title: LocalizedStringKey
    let message: LocalizedStringKey
    let systemImage: String
    @ViewBuilder let actions: () -> Actions

    init(
        title: LocalizedStringKey, message: LocalizedStringKey, systemImage: String,
        @ViewBuilder actions: @escaping () -> Actions
    ) {
        self.title = title
        self.message = message
        self.systemImage = systemImage
        self.actions = actions
    }

    var body: some View {
        VStack(spacing: Spacing.l) {
            VStack(spacing: Spacing.m) {
                Image(systemName: systemImage)
                    .font(.system(size: 28, weight: .light))
                    .foregroundStyle(SteadyColor.textTertiary)
                    .accessibilityHidden(true)
                Text(title)
                    .font(SteadyFont.sectionTitle)
                    .foregroundStyle(SteadyColor.textPrimary)
                Text(message)
                    .font(SteadyFont.label)
                    .foregroundStyle(SteadyColor.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 340)
            }
            .accessibilityElement(children: .combine)
            actions()
        }
        .padding(Spacing.xxl)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

extension EmptyStateView where Actions == EmptyView {
    init(title: LocalizedStringKey, message: LocalizedStringKey, systemImage: String) {
        self.init(title: title, message: message, systemImage: systemImage) { EmptyView() }
    }
}

/// A quiet one-line notice at the top of a page (a data problem, a save problem).
struct NoticeBar: View {
    let message: LocalizedStringKey
    var systemImage = "exclamationmark.triangle"

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Spacing.s) {
            Image(systemName: systemImage)
                .foregroundStyle(SteadyColor.textSecondary)
                .accessibilityHidden(true)
            Text(message)
                .font(SteadyFont.label)
                .foregroundStyle(SteadyColor.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Spacing.l)
        .padding(.vertical, Spacing.s)
        .background(SteadyColor.surface)
        .overlay(alignment: .bottom) { Hairline() }
        .accessibilityElement(children: .combine)
    }
}

#Preview("Primary button") {
    VStack(spacing: Spacing.m) {
        Button {} label: { Text(verbatim: "Start") }.buttonStyle(.steadyPrimary)
        Button {} label: { Text(verbatim: "Start") }.buttonStyle(.steadyPrimary).disabled(true)
    }
    .padding(Spacing.xl)
    .background(SteadyColor.canvas)
}

/// Content that expands, opened by its text as well as its triangle (PLAN §7.4, R-UI-2):
/// macOS by itself only reacts to the small triangle. Use this instead of a bare
/// `DisclosureGroup`. The triangle stays the control for the keyboard and VoiceOver.
struct DisclosureRow<Label: View, Content: View>: View {
    @Binding var isExpanded: Bool
    @ViewBuilder let content: () -> Content
    @ViewBuilder let label: () -> Label

    var body: some View {
        DisclosureGroup(isExpanded: $isExpanded, content: content) {
            label()
                .contentShape(Rectangle())
                .onTapGesture { isExpanded.toggle() }
        }
    }
}
