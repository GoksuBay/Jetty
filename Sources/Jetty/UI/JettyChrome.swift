//
//  JettyChrome.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

// MARK: - Badges

struct JettyBadge: View {
    let title: String
    let color: Color

    var body: some View {
        Text(title)
            .font(.system(size: 12, weight: .bold, design: .rounded))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(color.opacity(0.14), in: Capsule())
    }
}

struct JettyEmptyState: View {
    let symbol: String
    let title: String

    var body: some View {
        VStack(spacing: 14) {
            Image(systemName: symbol)
                .font(.system(size: 26, weight: .semibold))
                .foregroundStyle(.secondary)
                .frame(width: 68, height: 68)
                .background(.ultraThinMaterial, in: Circle())
            Text(title)
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .padding(.horizontal, 32)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

struct JettySearchField<Accessory: View>: View {
    let prompt: String
    @Binding var text: String
    @ViewBuilder var accessory: () -> Accessory

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: JettyImages.Common.search)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.secondary)
            TextField(prompt, text: $text)
                .jettyTyping()
            accessory()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
        .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct JettyIconRow: View {
    let title: String
    let symbol: String
    var detail: String?
    var showsChevron = true

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(Color.accentColor)
                .frame(width: 32, height: 32)
                .background(Color.accentColor.opacity(0.12), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
            Text(title)
                .font(.body.weight(.medium))
            Spacer(minLength: 0)
            if let detail {
                Text(detail)
                    .font(.subheadline.weight(.medium))
                    .foregroundStyle(.secondary)
            }
            if showsChevron {
                Image(systemName: JettyImages.Common.chevronRight)
                    .font(.caption.weight(.bold))
                    .foregroundStyle(.quaternary)
            }
        }
        .padding(14)
        .foregroundStyle(.primary)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }
}

struct JettyChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 13, weight: .semibold, design: .rounded))
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .background(isSelected ? Color.accentColor : Color.secondary.opacity(0.12), in: Capsule())
                .foregroundStyle(isSelected ? Color.white : Color.primary)
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Records

struct JettyRecordTitle: View {
    let text: String
    var monospaced = false
    var lineLimit = 2

    var body: some View {
        Text(text)
            .font(monospaced ? .system(size: 13, design: .monospaced) : .subheadline)
            .foregroundStyle(.primary)
            .lineLimit(lineLimit)
            .multilineTextAlignment(.leading)
    }
}

struct JettyRecordMeta: View {
    let record: JettyRecord
    /// Leading separator included, for example "  ·  Mock".
    var mark = ""
    /// Set while the call has not finished. Replaces the status and hides the duration.
    var liveStatus: String? = nil

    var body: some View {
        let time = record.date.formatted(date: .omitted, time: .standard)
        let color: Color = liveStatus == nil ? JettyAppearance.statusColor(for: record) : .blue
        let showsDuration = liveStatus == nil && !record.blocked
        return HStack(spacing: 0) {
            Text(liveStatus ?? record.statusText)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(color)
            if showsDuration {
                Text(mark.isEmpty ? "  ·  " : mark + "  ·  ")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                durationBadge
            }
            Text("  ·  \(time)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .lineLimit(1)
    }

    private var durationBadge: some View {
        let color = JettyAppearance.durationColor(for: record.duration)
        return Text(record.formattedDuration)
            .font(.caption.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, 6)
            .padding(.vertical, 2)
            .background(color.opacity(0.16), in: Capsule())
    }
}

struct JettyNote: View {
    let text: String
    var color: Color = .secondary

    var body: some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(color)
    }
}

// MARK: - Controls

struct JettyCloseButton: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: JettyImages.Common.close)
        }
        .accessibilityLabel(JettyStrings.Common.close)
    }
}

struct JettyClearButton: View {
    let action: () -> Void
    var soft = false

    var body: some View {
        Button(action: action) {
            Image(systemName: JettyImages.Common.clearSearch)
                .foregroundStyle(soft ? AnyShapeStyle(.tertiary) : AnyShapeStyle(.secondary))
        }
        .buttonStyle(.plain)
        .accessibilityLabel(JettyStrings.Common.clearSearch)
    }
}

struct JettyMatchControls: View {
    let isActive: Bool
    let count: Int
    let label: String
    let step: (Int) -> Void
    let clear: () -> Void

    var body: some View {
        if isActive {
            HStack(spacing: 8) {
                Text(label)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(count == 0 ? Color.red : Color.secondary)
                Button(action: { step(-1) }) {
                    Image(systemName: JettyImages.Common.chevronUp)
                }
                .disabled(count == 0)
                .accessibilityLabel(JettyStrings.Common.previousMatch)
                Button(action: { step(1) }) {
                    Image(systemName: JettyImages.Common.chevronDown)
                }
                .disabled(count == 0)
                .accessibilityLabel(JettyStrings.Common.nextMatch)
                JettyClearButton(action: clear)
            }
        }
    }
}

struct JettyAllowToggle: View {
    @Binding var isOn: Bool

    var body: some View {
        Toggle(JettyStrings.Common.allowRequest, isOn: $isOn)
            .labelsHidden()
            .tint(.green)
    }
}

struct JettyChipRow: View {
    let titles: [String]
    let selected: String
    let action: (String) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 64), spacing: 8)], alignment: .leading, spacing: 8) {
            ForEach(titles, id: \.self) { title in
                JettyChip(title: title, isSelected: title == selected) {
                    action(title)
                }
            }
        }
        .padding(.vertical, 4)
    }
}

struct JettySectionLabel: View {
    let title: String

    var body: some View {
        Text(title)
            .font(.footnote)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .listRowInsets(EdgeInsets(top: 18, leading: 20, bottom: 4, trailing: 20))
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
    }
}

// MARK: - Actions

struct JettyActionLink<Destination: Hashable>: View {
    let destination: Destination
    let title: String
    let symbol: String
    var detail: String?

    var body: some View {
        NavigationLink(value: destination) {
            JettyIconRow(title: title, symbol: symbol, detail: detail)
        }
        .buttonStyle(.plain)
    }
}

struct JettyActionButton: View {
    let title: String
    let symbol: String
    var detail: String?
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            JettyIconRow(title: title, symbol: symbol, detail: detail)
        }
        .buttonStyle(.plain)
    }
}

struct JettyPlainButton<Label: View>: View {
    let action: () -> Void
    @ViewBuilder var label: () -> Label

    var body: some View {
        Button(action: action) {
            label()
                .contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
    }
}

struct JettyToastBanner: View {
    let message: String

    var body: some View {
        Label(message, systemImage: JettyImages.Common.saved)
            .font(.subheadline.weight(.medium))
            .foregroundStyle(.primary)
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(.regularMaterial, in: Capsule())
            .shadow(color: .black.opacity(0.12), radius: 16, y: 6)
    }
}

// MARK: - Screen

extension View {
    func jettyScreen() -> some View {
        scrollContentBackground(.hidden)
            .background(Color(.systemGroupedBackground).ignoresSafeArea())
    }

    func jettyCard() -> some View {
        padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                Color(.secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 18, style: .continuous)
            )
    }

    func jettyBar() -> some View {
        padding(.horizontal, 16)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity)
            .background(.bar)
    }

    func jettyNavigationTitle(_ title: String) -> some View {
        navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
    }

    func jettyTyping() -> some View {
        textInputAutocapitalization(.never)
            .autocorrectionDisabled()
    }

    func jettyDestructiveConfirm(
        _ title: String,
        message: String,
        confirm: String,
        isPresented: Binding<Bool>,
        action: @escaping () -> Void
    ) -> some View {
        alert(title, isPresented: isPresented) {
            Button(confirm, role: .destructive, action: action)
            Button(JettyStrings.Common.cancel, role: .cancel) {}
        } message: {
            Text(message)
        }
    }

    /// Inset card rows. The list itself stays plain so a section header can pin.
    func jettyCardRows() -> some View {
        listRowInsets(EdgeInsets(top: 10, leading: 32, bottom: 10, trailing: 32))
            .listRowBackground(
                Color(.secondarySystemGroupedBackground)
                    .padding(.horizontal, 16)
            )
    }
}
