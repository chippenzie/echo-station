import AVFoundation

// MARK: - StaticNoisePlayer

/// Generates white noise via AVAudioEngine.
/// Used for the between-station static during dial transitions.
public final class StaticNoisePlayer: @unchecked Sendable {

    private let engine = AVAudioEngine()

    public init() {
        let mixer = engine.mainMixerNode
        let sampleRate = mixer.outputFormat(forBus: 0).sampleRate
        let format = AVAudioFormat(commonFormat: .pcmFormatFloat32,
                                   sampleRate: sampleRate > 0 ? sampleRate : 44100,
                                   channels: 1,
                                   interleaved: false)!

        let noiseNode = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList in
            let buffers = UnsafeMutableAudioBufferListPointer(audioBufferList)
            for buf in buffers {
                guard let frames = buf.mData?.assumingMemoryBound(to: Float.self) else { continue }
                for i in 0..<Int(frameCount) {
                    // Low-amplitude white noise — sounds like FM static
                    frames[i] = Float.random(in: -0.12...0.12)
                }
            }
            return noErr
        }

        engine.attach(noiseNode)
        engine.connect(noiseNode, to: mixer, format: format)
        mixer.outputVolume = 0
        try? engine.start()
    }

    /// Output volume in 0–1. Set to 0 when idle.
    public var volume: Float {
        get { engine.mainMixerNode.outputVolume }
        set { engine.mainMixerNode.outputVolume = max(0, min(1, newValue)) }
    }

    deinit {
        engine.stop()
    }
}
