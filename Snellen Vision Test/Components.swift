import SwiftUI

// MARK: - Back button

struct BackButton: View {
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Image(systemName: "chevron.left")
                    .font(.system(size: 14, weight: .semibold))
                Text("Back")
                    .font(.system(size: 15, weight: .semibold, design: .rounded))
            }
            .foregroundColor(.snAccent)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Color.snAccent.opacity(0.1))
            .clipShape(Capsule())
            .overlay(Capsule().strokeBorder(Color.snAccent.opacity(0.25), lineWidth: 1))
        }
    }
}

// MARK: - Card container

struct SnellenCard<Content: View>: View {
    var padding: CGFloat = 20
    @ViewBuilder let content: Content

    var body: some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .fill(Color.snBgCard)
                    .overlay(
                        RoundedRectangle(cornerRadius: 24, style: .continuous)
                            .strokeBorder(Color.snBorder, lineWidth: 1)
                    )
            )
    }
}

// MARK: - Section label (small caps)

struct SectionLabel: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.system(size: 10, weight: .semibold, design: .rounded))
            .foregroundColor(.snMuted)
            .kerning(1.8)
    }
}

// MARK: - Primary CTA button

struct PrimaryButton: View {
    let label: String
    var icon: String? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Text(label)
                    .font(.system(size: 18, weight: .bold, design: .rounded))
                if let icon {
                    Image(systemName: icon)
                        .font(.system(size: 16, weight: .bold))
                }
            }
            .foregroundColor(.black)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 18)
            .background(LinearGradient.accentGradient)
            .clipShape(Capsule())
            .shadow(color: Color.snAccent.opacity(0.45), radius: 20, x: 0, y: 8)
        }
    }
}

// MARK: - Ghost button

struct GhostButton: View {
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(label)
                .font(.system(size: 16, weight: .semibold, design: .rounded))
                .foregroundColor(.snMuted)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 14)
                .background(Color.snBgCard)
                .clipShape(Capsule())
                .overlay(Capsule().strokeBorder(Color.snBorder, lineWidth: 1))
        }
    }
}

// MARK: - Selection row (radio style)

struct SelectionRow: View {
    let label: String
    let icon: String
    let isSelected: Bool
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                Image(systemName: icon)
                    .font(.system(size: 16))
                    .foregroundColor(isSelected ? .snAccent : .snMuted)
                    .frame(width: 26)

                Text(label)
                    .font(.system(size: 15, design: .rounded))
                    .foregroundColor(isSelected ? .white : .snMuted)

                Spacer()

                if isSelected {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundColor(.snAccent)
                        .font(.system(size: 18))
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .fill(isSelected ? Color.snAccent.opacity(0.1) : Color.clear)
                    .overlay(
                        RoundedRectangle(cornerRadius: 14, style: .continuous)
                            .strokeBorder(
                                isSelected ? Color.snAccent.opacity(0.4) : Color.snBorder.opacity(0.4),
                                lineWidth: 1
                            )
                    )
            )
            .animation(.spring(response: 0.3), value: isSelected)
        }
    }
}

// MARK: - Instruction row

struct InstructionRow: View {
    let number: String
    let text: String

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Text(number)
                .font(.system(size: 11, weight: .black, design: .rounded))
                .foregroundColor(.black)
                .frame(width: 22, height: 22)
                .background(Color.snAccent)
                .clipShape(Circle())

            Text(text)
                .font(.system(size: 14, design: .rounded))
                .foregroundColor(.snSubtext)
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Feature chip (home screen)

struct FeatureChip: View {
    let icon: String
    let label: String

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 11))
                .foregroundColor(.snAccent)
            Text(label)
                .font(.system(size: 11, weight: .medium, design: .rounded))
                .foregroundColor(.snSubtext)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 7)
        .background(
            Capsule()
                .fill(Color.snBgCard)
                .overlay(Capsule().strokeBorder(Color.snBorder, lineWidth: 1))
        )
    }
}

// MARK: - Mode toggle pill (Typing / Voice)

struct ModeToggle: View {
    @Binding var selection: InputMode

    var body: some View {
        HStack(spacing: 0) {
            ModeTab(label: "Typing",  icon: "keyboard",  mode: .typing,  selection: $selection)
            ModeTab(label: "Voice",   icon: "mic.fill",  mode: .voice,   selection: $selection)
        }
        .background(Color.snBgCard)
        .clipShape(Capsule())
        .overlay(Capsule().strokeBorder(Color.snBorder, lineWidth: 1))
    }
}

private struct ModeTab: View {
    let label: String
    let icon: String
    let mode: InputMode
    @Binding var selection: InputMode

    var isOn: Bool { selection == mode }

    var body: some View {
        Button {
            withAnimation(.spring(response: 0.3)) { selection = mode }
        } label: {
            HStack(spacing: 6) {
                Image(systemName: icon).font(.system(size: 13))
                Text(label).font(.system(size: 14, weight: .semibold, design: .rounded))
            }
            .foregroundColor(isOn ? .black : .snMuted)
            .padding(.horizontal, 22)
            .padding(.vertical, 11)
            .background(isOn ? Color.snAccent : Color.clear)
            .clipShape(Capsule())
        }
    }
}

// MARK: - Shared enum (needed by multiple views)

enum InputMode { case typing, voice }
