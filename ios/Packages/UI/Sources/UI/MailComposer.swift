import MessageUI
import SwiftUI

// MARK: - MailComposer

/// Apple's mail sheet, filled in with a report. iOS makes the listener confirm the send there.
struct MailComposer: UIViewControllerRepresentable {
    let report: StreamReport
    /// True if the email was sent or saved to send later.
    var onFinish: (Bool) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onFinish: onFinish) }

    func makeUIViewController(context: Context) -> MFMailComposeViewController {
        let controller = MFMailComposeViewController()
        controller.mailComposeDelegate = context.coordinator
        controller.setToRecipients([StreamReport.recipient])
        controller.setSubject(report.subject)
        controller.setMessageBody(report.body, isHTML: false)
        return controller
    }

    func updateUIViewController(_ controller: MFMailComposeViewController, context: Context) {}

    final class Coordinator: NSObject, @MainActor MFMailComposeViewControllerDelegate {
        private let onFinish: (Bool) -> Void

        init(onFinish: @escaping (Bool) -> Void) {
            self.onFinish = onFinish
        }

        func mailComposeController(_ controller: MFMailComposeViewController,
                                   didFinishWith result: MFMailComposeResult, error: Error?) {
            onFinish(result == .sent || result == .saved)
        }
    }
}
