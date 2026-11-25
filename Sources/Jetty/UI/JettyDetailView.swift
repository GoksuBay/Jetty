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

    var body: some View {
        let _ = model.gateTick
        let _ = model.modifierTick
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                summaryCard
                Text("ACTIONS")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.top, 10)
                NavigationLink(value: JettyModifierRoute(record: record, kind: .request)) {
                    actionLabel(
                        "Modify Request",
                        symbol: "square.and.pencil",
                        detail: model.requestOverrideEnabled(record.endpointKey) ? "On" : "Off"
                    )
                }
                .buttonStyle(.plain)
                NavigationLink(value: JettyModifierRoute(record: record, kind: .response)) {
                    actionLabel(
                        "Modify Response",
                        symbol: "arrow.down.doc",
                        detail: model.responseModifierDetail(record.endpointKey)
                    )
                }
                .buttonStyle(.plain)
                NavigationLink(value: JettyHistoryRoute(endpointKey: record.endpointKey, title: record.pathText)) {
                    actionLabel(
                        "Request history",
                        symbol: "clock.arrow.circlepath",
                        detail: "\(model.history(for: record.endpointKey).count)"
                    )
                }
                .buttonStyle(.plain)
                actionButton("Copy cURL", symbol: "terminal") {
                    JettyClipboard.copy(JettyCurl.command(for: record))
                    toast.show("cURL copied")
                }
                actionButton("Copy URL", symbol: "link") {
                    JettyClipboard.copy(record.url)
                    toast.show("URL copied")
                }
                NavigationLink(value: JettyPayloadRoute(record: record, kind: .request)) {
                    actionLabel("See Request", symbol: "arrow.up.document")
                }
                .buttonStyle(.plain)
                NavigationLink(value: JettyPayloadRoute(record: record, kind: .response)) {
                    actionLabel("See Response", symbol: "arrow.down.document")
                }
                .buttonStyle(.plain)
                actionButton("Copy Request", symbol: "doc.on.doc") {
                    JettyClipboard.copy(record.requestDocument)
                    toast.show("Request copied")
                }
                actionButton("Copy Response", symbol: "doc.on.doc.fill") {
                    JettyClipboard.copy(record.responseDocument)
                    toast.show("Response copied")
                }
                ShareLink(item: JettyCurl.command(for: record)) {
                    actionLabel("Share", symbol: "square.and.arrow.up")
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 28)
            .frame(maxWidth: 680)
            .frame(maxWidth: .infinity)
        }
        .background(Color(.systemGroupedBackground))
        .navigationTitle("Details")
        .navigationBarTitleDisplayMode(.inline)
        .navigationBarBackButtonHidden(true)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                Button {
                    path = NavigationPath()
                } label: {
                    Image(systemName: "chevron.backward")
                        .fontWeight(.semibold)
                }
                .accessibilityLabel("Back")
            }
        }
    }

    private var summaryCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 8) {
                capsule(record.method, color: JettyAppearance.methodColor(for: record.method))
                capsule(record.statusText, color: JettyAppearance.statusColor(for: record))
                capsule(record.formattedDuration, color: .secondary)
                if model.requestOverrideEnabled(record.endpointKey) {
                    capsule("Edited", color: .orange)
                }
                if model.responseOverrideEnabled(record.endpointKey) {
                    capsule("Mock", color: .purple)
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
                    Text("Allow request")
                    Text("Off skips the next call and fails it as a network error.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
                Spacer(minLength: 8)
                Toggle("Allow request", isOn: allowed)
                    .labelsHidden()
                    .tint(.green)
            }
        }
        .padding(16)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
    }

    private var allowed: Binding<Bool> {
        Binding(
            get: { model.isAllowed(record.endpointKey) },
            set: { model.setAllowed($0, endpoint: record.endpointKey) }
        )
    }

    private func capsule(_ text: String, color: Color) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(color)
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(color.opacity(0.16), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
    }

    private func actionButton(_ title: String, symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            actionLabel(title, symbol: symbol)
        }
        .buttonStyle(.plain)
    }

    private func actionLabel(_ title: String, symbol: String, detail: String? = nil) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol)
                .font(.body.weight(.semibold))
                .frame(width: 24)
            Text(title)
                .font(.body)
            Spacer(minLength: 0)
            if let detail {
                Text(detail)
                    .font(.body)
                    .foregroundStyle(.secondary)
            }
            Image(systemName: "chevron.right")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(.tertiary)
        }
        .padding(16)
        .foregroundStyle(.primary)
        .background(Color(.secondarySystemGroupedBackground), in: RoundedRectangle(cornerRadius: 14, style: .continuous))
    }
}
