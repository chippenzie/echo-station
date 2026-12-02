import SwiftUI
import AlarmKit
import AVFoundation

private let testStreamURL = "https://archive.org/download/KYA_San_Francisco_06-05-70/KYA_San_Francisco_06-05-70.mp3"

@MainActor
@Observable
final class AlarmModel {
    var statusMessage = "Idle"
    var alarmScheduled = false
    private var player: AVPlayer?

    func requestPermission() async {
        do {
            try await AlarmManager.shared.requestAuthorization()
            statusMessage = "Permission granted"
        } catch {
            statusMessage = "Permission error: \(error)"
        }
    }

    func scheduleAlarm(minutesFromNow: Int) {
        let fireDate = Date.now.addingTimeInterval(TimeInterval(minutesFromNow * 60))

        // AlarmKit alarm attributes are defined per-app. This spike uses the simplest
        // possible alarm — no custom UI, just a standard system alert.
        // The key question is what happens to audio after the alert fires.
        let alarm = Alarm(
            id: "spike-alarm",
            schedule: .oneTime(date: fireDate),
            attributes: AlarmAttributes(
                title: "EchoStation Spike",
                body: "Alarm fired — did audio start automatically?"
            )
        )
        do {
            try AlarmManager.shared.set(alarm)
            alarmScheduled = true
            statusMessage = "Alarm set for \(minutesFromNow) min from now"
        } catch {
            statusMessage = "Schedule error: \(error)"
        }
    }

    func startAudio() {
        guard let url = URL(string: testStreamURL) else { return }
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            statusMessage = "Audio session error: \(error)"
            return
        }
        player = AVPlayer(url: url)
        player?.play()
        statusMessage = "Audio playing"
    }

    func stopAudio() {
        player?.pause()
        player = nil
        statusMessage = "Audio stopped"
    }
}

struct AlarmView: View {
    @State private var model = AlarmModel()

    var body: some View {
        NavigationStack {
            Form {
                Section("Setup") {
                    Button("Request AlarmKit permission") {
                        Task { await model.requestPermission() }
                    }
                }

                Section("Schedule alarm") {
                    Button("Set alarm in 2 minutes") { model.scheduleAlarm(minutesFromNow: 2) }
                    Button("Set alarm in 5 minutes") { model.scheduleAlarm(minutesFromNow: 5) }
                }

                Section("Manual audio control") {
                    Button("▶ Start stream") { model.startAudio() }
                    Button("■ Stop stream") { model.stopAudio() }
                }

                Section("Status") {
                    Text(model.statusMessage)
                        .foregroundStyle(.secondary)
                }

                Section("Instructions") {
                    Text("1. Grant permission\n2. Set an alarm\n3. Lock the device\n4. Observe: does audio start without a tap?")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("AlarmKit Spike")
        }
    }
}
