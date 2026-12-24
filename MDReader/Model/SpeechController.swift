import AVFoundation
import NaturalLanguage
import Observation

/// Reads the document aloud one paragraph at a time and tells the preview
/// which paragraph and word are being spoken.
@MainActor
@Observable
final class SpeechController: NSObject, AVSpeechSynthesizerDelegate {
    enum State {
        case idle, speaking, paused
    }

    static let speeds: [Double] = [0.8, 1, 1.25, 1.5]

    private(set) var state: State = .idle

    /// Speed multiplier; changing it restarts the current paragraph.
    var speed: Double = 1 {
        didSet {
            guard speed != oldValue, state == .speaking else { return }
            speak(at: index)
        }
    }

    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()
    @ObservationIgnored private var blocks: [String] = []
    @ObservationIgnored private var index = 0
    @ObservationIgnored private var currentUtterance: ObjectIdentifier?
    @ObservationIgnored private var voice: AVSpeechSynthesisVoice?
    @ObservationIgnored private weak var preview: PreviewController?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    var isActive: Bool { state != .idle }

    /// Starts reading from the first paragraph visible in the preview.
    func start(in preview: PreviewController) async {
        guard let prepared = await preview.prepareSpeech() else { return }
        self.preview = preview
        preview.onContentReplaced = { [weak self] in self?.stop() }
        blocks = prepared.blocks
        voice = Self.bestVoice(for: prepared.blocks)
        speak(at: prepared.start)
    }

    func togglePause() {
        switch state {
        case .speaking:
            synthesizer.pauseSpeaking(at: .immediate)
            state = .paused
        case .paused:
            synthesizer.continueSpeaking()
            state = .speaking
        case .idle:
            break
        }
    }

    func next() {
        guard isActive else { return }
        speak(at: index + 1)
    }

    func previous() {
        guard isActive else { return }
        speak(at: max(0, index - 1))
    }

    func stop() {
        currentUtterance = nil
        synthesizer.stopSpeaking(at: .immediate)
        state = .idle
        preview?.clearSpeech()
    }

    private func speak(at newIndex: Int) {
        guard blocks.indices.contains(newIndex) else {
            stop()
            return
        }
        index = newIndex
        // Forget the old utterance first so its cancellation is ignored.
        currentUtterance = nil
        synthesizer.stopSpeaking(at: .immediate)

        let utterance = AVSpeechUtterance(string: blocks[newIndex])
        utterance.voice = voice
        utterance.rate = Self.rate(for: speed)
        utterance.postUtteranceDelay = 0.12
        currentUtterance = ObjectIdentifier(utterance)
        state = .speaking
        preview?.markSpeech(block: newIndex, word: nil, scroll: true)
        synthesizer.speak(utterance)
    }

    /// Maps a speed multiplier onto the synthesizer's 0...1 rate scale.
    private static func rate(for speed: Double) -> Float {
        let base = AVSpeechUtteranceDefaultSpeechRate
        let rate = base + Float(speed - 1) * 0.2
        return min(max(rate, AVSpeechUtteranceMinimumSpeechRate), AVSpeechUtteranceMaximumSpeechRate)
    }

    /// The best installed voice for the document's language.
    private static func bestVoice(for blocks: [String]) -> AVSpeechSynthesisVoice? {
        let sample = String(blocks.joined(separator: "\n").prefix(3000))
        let recognizer = NLLanguageRecognizer()
        recognizer.processString(sample)
        guard let language = recognizer.dominantLanguage?.rawValue else { return nil }

        let preferred = AVSpeechSynthesisVoice(language: language)
        let candidates = AVSpeechSynthesisVoice.speechVoices().filter {
            $0.language.hasPrefix(language) && !$0.voiceTraits.contains(.isNoveltyVoice)
        }
        let best = candidates.max { $0.quality.rawValue < $1.quality.rawValue }
        if let best, let preferred, best.quality.rawValue <= preferred.quality.rawValue {
            return preferred
        }
        return best ?? preferred
    }

    // MARK: AVSpeechSynthesizerDelegate

    nonisolated func speechSynthesizer(
        _ synthesizer: AVSpeechSynthesizer,
        willSpeakRangeOfSpeechString characterRange: NSRange,
        utterance: AVSpeechUtterance
    ) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in
            guard id == self.currentUtterance else { return }
            self.preview?.markSpeech(block: self.index, word: characterRange, scroll: false)
        }
    }

    nonisolated func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        let id = ObjectIdentifier(utterance)
        Task { @MainActor in
            guard id == self.currentUtterance else { return }
            self.speak(at: self.index + 1)
        }
    }
}
