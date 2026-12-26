import MessageUI
import SwiftUI
import UIKit

// MARK: - ReportView

/// The "Report a stream" modal (spec §4b). Send hands the report to the phone's mail app.
struct ReportView: View {
    let stream: StationStream
    let catalogVersion: Int?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL
    @State private var reason: ReportReason?
    @State private var comments = ""
    @State private var isComposingMail = false
    @State private var isMailUnavailable = false

    private var report: StreamReport? {
        reason.map { StreamReport(stream: stream, reason: $0, comments: comments, catalogVersion: catalogVersion) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ScreenHeader(title: "Report a stream")
                .padding(.top, 18)

            ScrollView {
                VStack(alignment: .leading, spacing: 20) {
                    streamName
                    reasonPicker
                    commentsField
                    buttons
                }
                .padding(.horizontal, 24)
                .padding(.vertical, 16)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(EchoTheme.faceplate.ignoresSafeArea())
        .tint(EchoTheme.backlight(for: stream.year))
        .environment(\.colorScheme, .dark)
        .presentationDetents([.medium, .large])
        .presentationBackground(EchoTheme.faceplate)
        .sheet(isPresented: $isComposingMail) {
            if let report {
                MailComposer(report: report) { sent in
                    isComposingMail = false
                    if sent { dismiss() }
                }
                .ignoresSafeArea()
            }
        }
        .alert("No email app is set up", isPresented: $isMailUnavailable) {
            Button("Copy report") {
                if let report { UIPasteboard.general.string = "\(report.subject)\n\n\(report.body)" }
            }
            Button("OK", role: .cancel) {}
        } message: {
            Text("Copy the report and send it to \(StreamReport.recipient).")
        }
    }

    // MARK: Fields

    private var streamName: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(verbatim: "\(stream.stationName) \(stream.year)")
                .font(.system(.title3, design: .monospaced, weight: .bold))
                .foregroundStyle(EchoTheme.textPrimary)
            Text([stream.location, stream.broadcast.airDateDisplay].compactMap { $0 }.joined(separator: " • "))
                .font(.system(.footnote, design: .monospaced))
                .foregroundStyle(EchoTheme.textSecondary)
        }
        .accessibilityElement(children: .combine)
    }

    private var reasonPicker: some View {
        HStack {
            fieldLabel("Reason")
            Spacer()
            Picker("Reason", selection: $reason) {
                if reason == nil {
                    Text("Choose a reason").tag(ReportReason?.none)
                }
                ForEach(ReportReason.allCases) { option in
                    Text(option.rawValue).tag(Optional(option))
                }
            }
            .pickerStyle(.menu)
            .labelsHidden()
        }
        .frame(minHeight: 44)
    }

    private var commentsField: some View {
        VStack(alignment: .leading, spacing: 8) {
            fieldLabel("Additional comments")
            TextField("Additional comments", text: $comments, prompt: Text("Optional"), axis: .vertical)
                .lineLimit(3...6)
                .accessibilityLabel("Additional comments")
                .font(.system(.subheadline, design: .monospaced))
                .foregroundStyle(EchoTheme.textPrimary)
                .padding(10)
                .background(
                    RoundedRectangle(cornerRadius: 4)
                        .fill(EchoTheme.badgeBg)
                        .strokeBorder(EchoTheme.divider, lineWidth: 1)
                )
        }
    }

    private func fieldLabel(_ title: String) -> some View {
        Text(title.uppercased())
            .font(EchoTheme.faceplateLabel(size: 11))
            .foregroundStyle(EchoTheme.textSecondary)
            .kerning(1.2)
            .accessibilityHidden(true)
    }

    // MARK: Buttons

    private var buttons: some View {
        HStack(spacing: 11) {
            Button { dismiss() } label: {
                keyLabel("Cancel", fill: EchoTheme.badgeBg, border: EchoTheme.divider)
            }
            Button(action: send) {
                keyLabel("Send", fill: EchoTheme.presetSavedBg, border: EchoTheme.textSecondary)
                    .opacity(reason == nil ? 0.4 : 1)
            }
            .disabled(reason == nil)
        }
        .buttonStyle(.plain)
    }

    private func keyLabel(_ title: String, fill: Color, border: Color) -> some View {
        Text(title.uppercased())
            .font(.system(.footnote, design: .monospaced, weight: .bold))
            .foregroundStyle(EchoTheme.textPrimary)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(
                RoundedRectangle(cornerRadius: 4)
                    .fill(fill)
                    .strokeBorder(border, lineWidth: 1)
            )
            .contentShape(Rectangle())
            .accessibilityLabel(title)
    }

    private func send() {
        guard let report else { return }
        if MFMailComposeViewController.canSendMail() {
            isComposingMail = true
        } else if let url = report.mailtoURL {
            // Apple Mail isn't set up, but another mail app may handle the link.
            openURL(url) { accepted in
                if accepted { dismiss() } else { isMailUnavailable = true }
            }
        }
    }
}
