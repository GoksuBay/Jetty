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

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                summaryCard
                Text(JettyStrings.Detail.actions)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 10)
                JettyActionLink(
                    destination: JettyModifierViewContracts.Route(record: record, kind: .request),
                    title: JettyStrings.Modifier.requestTitle,
                    symbol: JettyImages.Detail.modifyRequest,
                    detail: state.requestEnabled ? JettyStrings.Common.on : JettyStrings.Common.off
                )
                JettyActionLink(
                    destination: JettyModifierViewContracts.Route(record: record, kind: .response),
                    title: JettyStrings.Modifier.responseTitle,
                    symbol: JettyImages.Detail.modifyResponse,
                    detail: state.responseDetail
                )
                JettyActionLink(
                    destination: JettyHistoryViewContracts.Route(endpointKey: record.endpointKey, title: record.pathText),
                    title: JettyStrings.History.title,
                    symbol: JettyImages.Common.history,
                    detail: "\(model.history(for: record.endpointKey).count)"
                )
                JettyActionButton(title: JettyStrings.Common.copyCurl, symbol: JettyImages.Common.copyCurl) {
                    JettyClipboard.copy(JettyCurl.command(for: record))
                    toast.show(JettyStrings.Common.curlCopied)
                }
                JettyActionButton(title: JettyStrings.Common.copyURL, symbol: JettyImages.Common.copyURL) {
                    JettyClipboard.copy(record.url)
                    toast.show(JettyStrings.Common.urlCopied)
                }
                JettyActionLink(
                    destination: JettyPayloadViewContracts.Route(record: record, kind: .request),
                    title: JettyStrings.Common.seeRequest,
                    symbol: JettyImages.Common.seeRequest
                )
                JettyActionLink(
                    destination: JettyPayloadViewContracts.Route(record: record, kind: .response),
                    title: JettyStrings.Common.seeResponse,
                    symbol: JettyImages.Common.seeResponse
                )
                JettyActionButton(title: JettyStrings.Common.copyRequest, symbol: JettyImages.Common.copy) {
                    JettyClipboard.copy(record.requestDocument)
                    toast.show(JettyStrings.Common.requestCopied)
                }
                JettyActionButton(title: JettyStrings.Common.copyResponse, symbol: JettyImages.Common.copyFilled) {
                    JettyClipboard.copy(record.responseDocument)
                    toast.show(JettyStrings.Common.responseCopied)
                }
                ShareLink(item: JettyCurl.command(for: record)) {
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

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                JettyBadge(title: record.method, color: JettyAppearance.methodColor(for: record.method))
                JettyBadge(title: record.statusText, color: JettyAppearance.statusColor(for: record))
                JettyBadge(title: record.formattedDuration, color: .secondary)
                if state.requestEnabled {
                    JettyBadge(title: JettyStrings.Common.edited, color: .orange)
                }
                if state.responseDelivers {
                    JettyBadge(title: JettyStrings.Common.mock, color: .purple)
                }
                Spacer(minLength: 0)
            }
            Text(record.pathText)
                .font(.headline)
            Text(record.url)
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
                JettyAllowToggle(isOn: model.allowedBinding(for: record.endpointKey))
            }
        }
        .jettyCard()
    }
}
