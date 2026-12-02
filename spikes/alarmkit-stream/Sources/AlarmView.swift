import SwiftUI
import AlarmKit
import AppIntents
import AVFoundation

// AlarmKit requires a Metadata type even when you don't need custom fields.
struct RadioAlarmMetadata: AlarmMetadata {
    var stationName: String
}

// Called when the user taps "Stop" on the Live Activity alarm card.
// AppIntents run in the main app process on iOS 26 — a good place to stop audio.
struct StopRadioIntent: LiveActivityIntent {
    static let title: LocalizedStringResource = "Stop Radio"
    func perform() async throws -> some IntentResult { .result() }
}

// One of the spike-1 confirmed archive.org URLs (HTTP 206 / seekable).
private let testStreamURL = "https://archive.org/download/KYA_San_Francisco_09-22-67/KYA%20San%20Francisco%2009-22-67%20%281%29.mp3"

@MainActor
@Observable
final class AlarmModel {
    var statusMessage = "Idle"
    var authState: AlarmManager.AuthorizationState = .notDetermined
    var scheduledAlarmID: UUID?
    var alarmState: Alarm.State?
    var audioPlaying = false

    private var player: AVPlayer?
    private var watchTask: Task<Void, Never>?

    func requestPermission() async {
        do {
            authState = try await AlarmManager.shared.requestAuthorization()
            statusMessage = "Authorization: \(String(describing: authState))"
        } catch {
            statusMessage = "Auth error: \(error)"
        }
    }

    func scheduleAlarm(minutesFromNow: Int) async {
        let alarmID = UUID()
        let fireDate = Date.now.addingTimeInterval(TimeInterval(minutesFromNow * 60))

        // AlarmPresentation.Alert: use the iOS 26.1+ init if available,
        // otherwise fall back to the deprecated init that requires stopButton.
        let alert: AlarmPresentation.Alert
        if #available(iOS 26.1, *) {
            alert = AlarmPresentation.Alert(
                title: "EchoStation – KYA 1967",
                secondaryButton: AlarmButton(
                    text: "Snooze", textColor: .white, systemImageName: "clock.arrow.circlepath"
                )
            )
        } else {
            alert = AlarmPresentation.Alert(
                title: "EchoStation – KYA 1967",
                stopButton: AlarmButton(
                    text: "Stop", textColor: .white, systemImageName: "stop.fill"
                )
            )
        }

        let attributes = AlarmAttributes<RadioAlarmMetadata>(
            presentation: AlarmPresentation(alert: alert),
            metadata: RadioAlarmMetadata(stationName: "KYA"),
            tintColor: .orange
        )

        let config = AlarmManager.AlarmConfiguration<RadioAlarmMetadata>.alarm(
            schedule: .fixed(fireDate),
            attributes: attributes,
            stopIntent: StopRadioIntent()
        )

        do {
            let alarm = try await AlarmManager.shared.schedule(id: alarmID, configuration: config)
            scheduledAlarmID = alarm.id
            alarmState = alarm.state
            statusMessage = "Alarm set for \(minutesFromNow) min (state: \(alarm.state))"
            startWatchingAlarms()
        } catch let e as AlarmManager.AlarmError {
            switch e {
            case .maximumLimitReached:
                statusMessage = "Error: maximumLimitReached — try cancelling existing alarms or check entitlement"
            @unknown default:
                statusMessage = "AlarmError: \(e)"
            }
        } catch {
            let nsErr = error as NSError
            statusMessage = "Schedule error — domain:\(nsErr.domain) code:\(nsErr.code)\n\(nsErr.localizedDescription)"
        }
    }

    // Watch AlarmKit updates so we can auto-start audio when the alarm fires.
    // KEY QUESTION: will this fire when the app is backgrounded/killed?
    private func startWatchingAlarms() {
        watchTask?.cancel()
        watchTask = Task {
            for await alarms in AlarmManager.shared.alarmUpdates {
                guard let id = scheduledAlarmID,
                      let alarm = alarms.first(where: { $0.id == id }) else { continue }
                alarmState = alarm.state
                statusMessage = "Alarm state → \(alarm.state)"
                if alarm.state == .alerting && !audioPlaying {
                    // Spike observation point: does this line execute automatically
                    // when the device is locked / app is backgrounded?
                    startAudio()
                }
            }
        }
    }

    func startAudio() {
        guard let url = URL(string: testStreamURL) else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            statusMessage = "Audio session error: \(error)"
            return
        }
        player = AVPlayer(url: url)
        player?.play()
        audioPlaying = true
        statusMessage = "▶ Audio playing"
    }

    func stopAudio() {
        player?.pause()
        player = nil
        audioPlaying = false
        statusMessage = "■ Audio stopped"
    }

    func cancelAlarm() {
        guard let id = scheduledAlarmID else { return }
        do {
            try AlarmManager.shared.cancel(id: id)
            scheduledAlarmID = nil
            alarmState = nil
            statusMessage = "Alarm cancelled"
        } catch {
            statusMessage = "Cancel error: \(error)"
        }
        watchTask?.cancel()
        watchTask = nil
    }

    func cancelAllAlarms() {
        do {
            let alarms = try AlarmManager.shared.alarms
            for alarm in alarms {
                try? AlarmManager.shared.cancel(id: alarm.id)
            }
            scheduledAlarmID = nil
            alarmState = nil
            statusMessage = "Cancelled \(alarms.count) alarm(s)"
        } catch {
            statusMessage = "List error: \(error)"
        }
        watchTask?.cancel()
        watchTask = nil
    }
}

struct AlarmView: View {
    @State private var model = AlarmModel()

    var body: some View {
        NavigationStack {
            Form {
                Section("1. Authorization") {
                    HStack {
                        Text("State")
                        Spacer()
                        Text(String(describing: model.authState)).foregroundStyle(.secondary)
                    }
                    Button("Request permission") {
                        Task { await model.requestPermission() }
                    }
                }

                Section("2. Schedule alarm") {
                    Button("Set alarm in 1 minute") {
                        Task { await model.scheduleAlarm(minutesFromNow: 1) }
                    }
                    .disabled(model.authState != .authorized)

                    Button("Set alarm in 2 minutes") {
                        Task { await model.scheduleAlarm(minutesFromNow: 2) }
                    }
                    .disabled(model.authState != .authorized)

                    Button("Cancel all alarms", role: .destructive) {
                        model.cancelAllAlarms()
                    }
                }

                Section("3. Manual audio (baseline)") {
                    Button("▶ Start stream now") { model.startAudio() }
                    Button("■ Stop stream") { model.stopAudio() }.disabled(!model.audioPlaying)
                }

                Section("Status") {
                    if let state = model.alarmState {
                        HStack {
                            Text("Alarm state")
                            Spacer()
                            Text("\(state)").foregroundStyle(.secondary)
                        }
                    }
                    Text(model.statusMessage).foregroundStyle(.secondary)
                }

                Section("What to observe") {
                    Text("""
                    1. Grant permission.
                    2. Set a 1-min alarm.
                    3. Lock the phone.
                    4. Wait for the alarm to fire.
                    5. Record:
                       • Did the alarm card appear on the lock screen?
                       • Did audio start automatically WITHOUT tapping?
                       • Or did audio only start after opening the app?
                    This answers whether AlarmKit can wake EchoStation to stream audio hands-free.
                    """)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Spike 3: AlarmKit")
        }
    }
}
