import AVFoundation
import Foundation
import Observation
import Speech

/// Czech dictation for the assistant input (SFSpeechRecognizer cs-CZ + AVAudioEngine).
@Observable
final class AssistantSpeech {
    enum Status: Equatable { case idle, recording }

    private(set) var status: Status = .idle
    /// Live transcript while recording.
    private(set) var transcript = ""
    /// User-facing problem (permission denied, recognizer unavailable).
    var problem: String?

    @ObservationIgnored private let recognizer = SFSpeechRecognizer(locale: Locale(identifier: "cs-CZ"))
    @ObservationIgnored private let engine = AVAudioEngine()
    @ObservationIgnored private var request: SFSpeechAudioBufferRecognitionRequest?
    @ObservationIgnored private var task: SFSpeechRecognitionTask?

    var isRecording: Bool { status == .recording }

    /// iOS terminates the app when it asks for microphone or speech access without the Info.plist usage texts.
    /// The UI hides the microphone button until both keys are in the target settings.
    static var isSupported: Bool {
        let info = Bundle.main.infoDictionary ?? [:]
        return info["NSMicrophoneUsageDescription"] != nil && info["NSSpeechRecognitionUsageDescription"] != nil
    }

    @MainActor
    func toggle() async {
        if isRecording { stop() } else { await start() }
    }

    @MainActor
    func start() async {
        problem = nil
        guard Self.isSupported else {
            problem = "Diktování není v této verzi aplikace povolené."
            return
        }
        guard await Self.requestSpeechPermission() else {
            problem = "Povolte rozpoznávání řeči v Nastavení, abyste mohli diktovat."
            return
        }
        guard await AVAudioApplication.requestRecordPermission() else {
            problem = "Povolte přístup k mikrofonu v Nastavení."
            return
        }
        guard let recognizer, recognizer.isAvailable else {
            problem = "Rozpoznávání češtiny teď není dostupné."
            return
        }
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.record, mode: .measurement, options: .duckOthers)
            try session.setActive(true, options: .notifyOthersOnDeactivation)

            let request = SFSpeechAudioBufferRecognitionRequest()
            request.shouldReportPartialResults = true
            request.addsPunctuation = true
            self.request = request

            let input = engine.inputNode
            let format = input.outputFormat(forBus: 0)
            guard format.sampleRate > 0 else {
                problem = "Mikrofon není dostupný."
                cleanUp()
                return
            }
            Self.installTap(on: input, format: format, request: request)
            engine.prepare()
            try engine.start()

            transcript = ""
            status = .recording
            task = Self.recognize(with: recognizer, request: request) { [weak self] text, finished in
                Task { @MainActor in
                    guard let self else { return }
                    if let text { self.transcript = text }
                    if finished { self.stop() }
                }
            }
        } catch {
            problem = "Nahrávání se nepodařilo spustit."
            cleanUp()
        }
    }

    @MainActor
    func stop() {
        guard isRecording || request != nil else { return }
        request?.endAudio()
        cleanUp()
    }

    @MainActor
    private func cleanUp() {
        if engine.isRunning { engine.stop() }
        engine.inputNode.removeTap(onBus: 0)
        task?.finish()
        task = nil
        request = nil
        status = .idle
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    // Audio and recognition callbacks arrive on background threads, so they are built outside any actor.

    private nonisolated static func installTap(on input: AVAudioInputNode, format: AVAudioFormat,
                                               request: SFSpeechAudioBufferRecognitionRequest) {
        input.removeTap(onBus: 0)
        input.installTap(onBus: 0, bufferSize: 1024, format: format) { buffer, _ in
            request.append(buffer)
        }
    }

    private nonisolated static func recognize(with recognizer: SFSpeechRecognizer,
                                              request: SFSpeechAudioBufferRecognitionRequest,
                                              update: @escaping @Sendable (String?, Bool) -> Void) -> SFSpeechRecognitionTask {
        recognizer.recognitionTask(with: request) { result, error in
            update(result?.bestTranscription.formattedString, error != nil || (result?.isFinal ?? false))
        }
    }

    private nonisolated static func requestSpeechPermission() async -> Bool {
        await withCheckedContinuation { continuation in
            SFSpeechRecognizer.requestAuthorization { continuation.resume(returning: $0 == .authorized) }
        }
    }
}
