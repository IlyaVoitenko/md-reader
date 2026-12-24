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

    /// Preference: keep the Mac and its display awake while reading aloud.
    static let keepAwakeKey = "keepAwakeWhileReading"

    private(set) var state: State = .idle {
        didSet { updateWakeLock() }
    }

    /// Speed multiplier; changing it restarts the current paragraph.
    var speed: Double = 1 {
        didSet {
            guard speed != oldValue, state == .speaking else { return }
            speak(at: index, from: wordLocation)
        }
    }

    @ObservationIgnored private let synthesizer = AVSpeechSynthesizer()
    @ObservationIgnored private var blocks: [String] = []
    @ObservationIgnored private var index = 0
    @ObservationIgnored private var currentUtterance: ObjectIdentifier?
    /// Where the current utterance starts within its block, in UTF-16 units.
    /// Not zero when reading picked up in the middle of a paragraph.
    @ObservationIgnored private var utteranceOffset = 0
    /// Start of the word being spoken, within its block.
    @ObservationIgnored private var wordLocation = 0
    /// Where reading was stopped, so the next start picks up from there.
    @ObservationIgnored private var resumePoint: (index: Int, text: String, location: Int)?
    @ObservationIgnored private var voice: AVSpeechSynthesisVoice?
    @ObservationIgnored private weak var preview: PreviewController?
    /// Held while speaking so the Mac does not fall asleep mid-book.
    @ObservationIgnored private var wakeLock: NSObjectProtocol?

    override init() {
        super.init()
        synthesizer.delegate = self
    }

    var isActive: Bool { state != .idle }

    /// Holds the Mac awake while speaking, if the preference allows it, and
    /// lets it sleep again when reading is paused or stopped. Call after
    /// the preference changes.
    func updateWakeLock() {
        let defaults = UserDefaults.standard
        let allowed = defaults.object(forKey: Self.keepAwakeKey) == nil || defaults.bool(forKey: Self.keepAwakeKey)
        let wanted = allowed && state == .speaking
        if wanted, wakeLock == nil {
            wakeLock = ProcessInfo.processInfo.beginActivity(
                options: [.idleSystemSleepDisabled, .idleDisplaySleepDisabled],
                reason: "Reading the document aloud"
            )
        } else if !wanted, let lock = wakeLock {
            ProcessInfo.processInfo.endActivity(lock)
            wakeLock = nil
        }
    }

    /// Starts reading. Picks up at the word reading was stopped on while
    /// that paragraph is still on screen and unchanged; otherwise starts
    /// from the first paragraph visible in the preview.
    func start(in preview: PreviewController) async {
        guard let prepared = await preview.prepareSpeech(resume: resumePoint?.index) else { return }
        self.preview = preview
        preview.onContentReplaced = { [weak self] in self?.stop() }
        blocks = prepared.blocks
        voice = Self.bestVoice(for: prepared.blocks)

        if let point = resumePoint, prepared.resumeVisible,
           blocks.indices.contains(point.index), blocks[point.index] == point.text {
            speak(at: point.index, from: point.location)
        } else {
            speak(at: prepared.start)
        }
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

    /// Skips to the next sentence, moving on to the next paragraph after
    /// the last one.
    func next() {
        guard isActive, blocks.indices.contains(index) else { return }
        if let start = Sentences.start(after: wordLocation, in: blocks[index]) {
            speak(at: index, from: start)
        } else {
            speak(at: index + 1)
        }
    }

    /// Goes back to the start of the sentence being read. Pressed again
    /// before a new word is spoken, goes back one more sentence, into the
    /// previous paragraph if need be.
    func previous() {
        guard isActive, blocks.indices.contains(index) else { return }
        let text = blocks[index]
        let current = Sentences.start(containing: wordLocation, in: text)
        if wordLocation > current {
            speak(at: index, from: current)
        } else if let start = Sentences.start(before: current, in: text) {
            speak(at: index, from: start)
        } else if index > 0 {
            speak(at: index - 1, from: Sentences.starts(in: blocks[index - 1]).last ?? 0)
        } else {
            speak(at: 0)
        }
    }

    func nextParagraph() {
        guard isActive else { return }
        speak(at: index + 1)
    }

    /// Goes back to the start of the paragraph being read. Pressed again
    /// before a new word is spoken, goes to the paragraph before it.
    func previousParagraph() {
        guard isActive else { return }
        speak(at: wordLocation > 0 ? index : max(0, index - 1))
    }

    func stop() {
        if isActive, blocks.indices.contains(index) {
            resumePoint = (index, blocks[index], wordLocation)
        }
        currentUtterance = nil
        synthesizer.stopSpeaking(at: .immediate)
        state = .idle
        preview?.clearSpeech()
    }

    /// Reads the block at `newIndex`, starting `location` UTF-16 units in.
    private func speak(at newIndex: Int, from location: Int = 0) {
        guard blocks.indices.contains(newIndex) else {
            // The document was read to the end: nothing to pick up later.
            stop()
            resumePoint = nil
            return
        }
        index = newIndex
        let text = blocks[newIndex] as NSString
        utteranceOffset = location < text.length ? max(0, location) : 0
        wordLocation = utteranceOffset
        // Forget the old utterance first so its cancellation is ignored.
        currentUtterance = nil
        synthesizer.stopSpeaking(at: .immediate)

        let utterance = AVSpeechUtterance(string: text.substring(from: utteranceOffset))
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
            let word = NSRange(location: characterRange.location + self.utteranceOffset, length: characterRange.length)
            self.wordLocation = word.location
            self.preview?.markSpeech(block: self.index, word: word, scroll: false)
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
