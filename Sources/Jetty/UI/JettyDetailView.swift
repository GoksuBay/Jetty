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
    @Binding var path: NavigationPath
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
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                summaryCard
                Text(JettyStrings.Detail.actions)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 10)
                JettyActionLink(
                    destination: JettyModifierViewContracts.Route(record: current, kind: .request),
                    title: JettyStrings.Modifier.requestTitle,
                    symbol: JettyImages.Detail.modifyRequest,
                    detail: state.requestEnabled ? JettyStrings.Common.on : JettyStrings.Common.off
                )
                JettyActionLink(
                    destination: JettyModifierViewContracts.Route(record: current, kind: .response),
                    title: JettyStrings.Modifier.responseTitle,
                    symbol: JettyImages.Detail.modifyResponse,
                    detail: state.responseDetail
                )
                JettyActionLink(
                    destination: JettyDelayViewContracts.Route(record: current),
                    title: JettyStrings.Delay.title,
                    symbol: JettyImages.Detail.delay,
                    detail: model.delay(for: current.endpointKey).summary
                )
                JettyActionLink(
                    destination: JettyHistoryViewContracts.Route(endpointKey: current.endpointKey, title: current.pathText),
                    title: JettyStrings.History.title,
                    symbol: JettyImages.Common.history,
                    detail: "\(model.history(for: current.endpointKey).count)"
                )
                JettyActionButton(title: JettyStrings.Common.copyCurl, symbol: JettyImages.Common.copyCurl) {
                    JettyClipboard.copy(JettyCurl.command(for: current))
                    toast.show(JettyStrings.Common.curlCopied)
                }
                JettyActionButton(title: JettyStrings.Common.copyURL, symbol: JettyImages.Common.copyURL) {
                    JettyClipboard.copy(current.url)
                    toast.show(JettyStrings.Common.urlCopied)
                }
                JettyActionLink(
                    destination: JettyPayloadViewContracts.Route(record: current, kind: .request),
                    title: JettyStrings.Common.seeRequest,
                    symbol: JettyImages.Common.seeRequest
                )
                JettyActionLink(
                    destination: JettyPayloadViewContracts.Route(record: current, kind: .response),
                    title: JettyStrings.Common.seeResponse,
                    symbol: JettyImages.Common.seeResponse
                )
                JettyActionButton(title: JettyStrings.Common.copyRequest, symbol: JettyImages.Common.copy) {
                    JettyClipboard.copy(current.requestDocument)
                    toast.show(JettyStrings.Common.requestCopied)
                }
                JettyActionButton(title: JettyStrings.Common.copyResponse, symbol: JettyImages.Common.copyFilled) {
                    JettyClipboard.copy(current.responseDocument)
                    toast.show(JettyStrings.Common.responseCopied)
                }
                ShareLink(item: JettyCurl.command(for: current)) {
                    JettyIconRow(title: JettyStrings.Common.share, symbol: JettyImages.Common.share)
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 28)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .jettyScreen()
        .jettyNavigationTitle(JettyStrings.Detail.title)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    path = NavigationPath()
                } label: {
                    Image(systemName: JettyImages.Common.back)
                        .fontWeight(.semibold)
                }
                .accessibilityLabel(JettyStrings.Common.back)
            }
        }
    }

    // MARK: - Subviews

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                JettyBadge(title: current.method, color: JettyAppearance.methodColor(for: current.method))
                JettyBadge(
                    title: liveCall?.statusText ?? current.statusText,
                    color: liveCall == nil ? JettyAppearance.statusColor(for: current) : .blue
                )
                if liveCall == nil {
                    JettyBadge(
                        title: current.formattedDuration,
                        color: JettyAppearance.durationColor(for: current.duration)
                    )
                }
                if state.requestEnabled {
                    JettyBadge(title: JettyStrings.Common.edited, color: .orange)
                }
                if state.responseDelivers {
                    JettyBadge(title: JettyStrings.Common.mock, color: .purple)
                }
                Spacer(minLength: 0)
            }
            Text(current.pathText)
                .font(.headline)
            Text(current.url)
                .font(.system(size: 12, design: .monospaced))
                .foregroundStyle(.secondary)
                .textSelection(.enabled)
            Divider()
                .padding(.top, 4)
            HStack(alignment: .center, spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(JettyStrings.Common.allowRequest)
                    Text(JettyStrings.Detail.allowFootnote)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                JettyAllowToggle(isOn: model.allowedBinding(for: current.endpointKey))
            }
        }
        .jettyCard()
    }
}
