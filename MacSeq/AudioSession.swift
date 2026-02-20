import AVFoundation
import SwiftModCore
import SwiftModEngine
import SwiftModFormats

/// Owns the audio engine, source node, and renderer for one playback session.
///
/// Deliberately NOT @MainActor. The AVAudioSourceNode render block is defined
/// in this class's init, so it inherits no actor isolation — CoreAudio can
/// call it freely from the audio IO thread.
nonisolated final class AudioSession: @unchecked Sendable {

    private let renderer: ModuleRenderer
    private let engine: AVAudioEngine

    // Forwarded from the renderer. Int reads are word-sized and atomic on
    // ARM64, so the main thread can read these while the audio thread writes.
    var orderIndex: Int  { renderer.orderIndex }
    var rowIndex: Int    { renderer.rowIndex }
    var tempo: Int       { renderer.tempo }
    var speed: Int       { renderer.speed }
    var isFinished: Bool { renderer.isFinished }

    init(module: Module) throws {
        let r = ModuleRenderer(module: module)

        let format = AVAudioFormat(
            commonFormat: .pcmFormatFloat32,
            sampleRate: 44100,
            channels: 2,
            interleaved: false
        )!

        let sourceNode = AVAudioSourceNode(format: format) { _, _, frameCount, audioBufferList in
            let abl = UnsafeMutableAudioBufferListPointer(audioBufferList)
            let left = UnsafeMutableBufferPointer(
                start: abl[0].mData!.assumingMemoryBound(to: Float.self),
                count: Int(frameCount)
            )
            let right = UnsafeMutableBufferPointer(
                start: abl[1].mData!.assumingMemoryBound(to: Float.self),
                count: Int(frameCount)
            )
            r.render(left: left, right: right, frameCount: Int(frameCount))
            return noErr
        }

        let e = AVAudioEngine()
        e.attach(sourceNode)
        e.connect(sourceNode, to: e.mainMixerNode, format: format)
        try e.start()

        self.renderer = r
        self.engine = e
    }

    func pause() {
        engine.pause()
    }

    func resume() throws {
        try engine.start()
    }

    deinit {
        engine.stop()
    }
}
