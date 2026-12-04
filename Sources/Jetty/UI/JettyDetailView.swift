//
//  JettyDetailView.swift
//  Jetty
//
//  Created by Goksu Bayram on 21.10.2026.
//

import SwiftUI

struct JettyDetailView: View {
    let record: JettyRecord
    @ObservedObject var model: JettyInspectorModel
    @EnvironmentObject private var toast: JettyToastCenter

    private var state: JettyModifierState {
        model.modifierState(for: record.endpointKey)
    }

    /// The stored call once it finishes. Until then, the row that opened this screen.
    private var current: JettyRecord {
        model.calls.first { $0.id == record.id } ?? record
    }

    private var liveCall: JettyLiveCall? {
        model.live.first { $0.id == record.id }
    }

    // MARK: - Body

    var body: some View {
        List {
            Section {
                summary
                allowRow
            } footer: {
                Text(JettyStrings.Detail.allowFootnote)
            }

            Section(JettyStrings.Detail.inspect) {
                ForEach(JettyExchange.allCases, id: \.self) { exchange in
                    JettyActionLink(
                        destination: JettyPayloadViewContracts.Route(record: current, kind: exchange),
                        title: exchange.payloadTitle,
                        symbol: exchange.seeSymbol,
                        tint: exchange == .request ? .blue : .teal
                    )
                }
                JettyActionLink(
                    destination: JettyHistoryViewContracts.Route(endpointKey: current.endpointKey, title: current.pathText),
                    title: JettyStrings.History.title,
                    symbol: JettyImages.Common.history,
                    tint: .gray,
                    detail: "\(model.history(for: current.endpointKey).count)"
                )
            }

            Section(JettyStrings.Detail.change) {
                JettyActionLink(
                    destination: JettyModifierViewContracts.Route(record: current, kind: .request),
                    title: JettyStrings.Modifier.requestTitle,
                    symbol: JettyImages.Detail.modifyRequest,
                    tint: .orange,
                    detail: state.requestEnabled ? JettyStrings.Common.on : JettyStrings.Common.off,
                    isActive: state.requestEnabled
                )
                JettyActionLink(
                    destination: JettyModifierViewContracts.Route(record: current, kind: .response),
                    title: JettyStrings.Modifier.responseTitle,
                    symbol: JettyImages.Detail.modifyResponse,
                    tint: .purple,
                    detail: state.responseDetail,
                    isActive: state.responseDelivers
                )
                JettyActionLink(
                    destination: JettyDelayViewContracts.Route(record: current),
                    title: JettyStrings.Delay.title,
                    symbol: JettyImages.Detail.delay,
                    tint: .indigo,
                    detail: delay.summary,
                    isActive: delay.isActive
                )
            }

            Section(JettyStrings.Detail.copyAndShare) {
                copyButton(.curl)
                copyButton(.url)
                ForEach(JettyExchange.allCases, id: \.self) { exchange in
                    copyButton(.document(exchange))
                }
                ShareLink(item: JettyCurl.command(for: current)) {
                    JettyIconRow(title: JettyStrings.Detail.shareCurl, symbol: JettyImages.Common.share, tint: .green)
                }
            }
        }
        .listStyle(.insetGrouped)
        .jettyScreen()
        .jettyNavigationTitle(JettyStrings.Detail.title)
    }

    // MARK: - Subviews

    private var delay: JettyDelay {
        model.delay(for: current.endpointKey)
    }

    private func copyButton(_ action: JettyCopyAction) -> some View {
        JettyActionButton(title: action.title, symbol: action.symbol, tint: .gray) {
            action.perform(on: current, toast: toast)
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 6) {
                JettyBadge(title: current.method, color: JettyAppearance.methodColor(for: current.method))
                JettyBadge(
                    title: liveCall?.statusText ?? current.statusText,
                    color: liveCall == nil ? JettyAppearance.statusColor(for: current) : JettyAppearance.liveColor
                )
                if liveCall == nil {
                    JettyBadge(
                        title: current.formattedDuration,
                        color: JettyAppearance.durationColor(for: current.duration)
                    )
                }
                if state.requestEnabled {
                    JettyBadge(title: JettyStrings.Common.edited, color: JettyAppearance.markColor(for: .edited))
                }
                if state.responseDelivers {
                    JettyBadge(title: JettyStrings.Common.mock, color: JettyAppearance.markColor(for: .mock))
                }
                Spacer(minLength: 0)
            }
            Text(current.pathText)
                .font(.headline)
            Text(current.url)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            Text(current.date.formatted(date: .abbreviated, time: .standard))
                .font(.caption)
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 6)
    }

    private var allowRow: some View {
        Toggle(isOn: model.allowedBinding(for: current.endpointKey)) {
            Text(JettyStrings.Common.allowRequest)
        }
        .tint(.green)
    }
}
