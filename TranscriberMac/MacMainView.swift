import SwiftUI
import ThinkingOrbs
import UniformTypeIdentifiers

struct MacMainView: View {
    @State private var language = "auto"
    @State private var engine: EnginePreference = .auto
    @State private var modelProgress = 0.0
    @State private var transcriptionTask: Task<Void, Never>?
    private var effectiveEngineName: String {
        if engine == .voz && (language == "multilingual" || VozLanguagePolicy.base(language) == "eu") { return "WhisperKit" }
        return engine.rawValue
    }
    @State private var title = ""
    @State private var transcript = ""
    @State private var notes = ""
    @State private var isWorking = false
    @State private var showingAudioImporter = false
    @State private var showingTranscriptImporter = false
    @State private var errorMessage: String?

    private enum Replacement: Identifiable {
        case meeting(title: String, text: String)
        case generatedNotes(String)

        var id: String {
            switch self {
            case .meeting: "meeting"
            case .generatedNotes: "notes"
            }
        }
    }

    @State private var pendingReplacement: Replacement?

    var body: some View {
        NavigationSplitView {
            List {
                Section("Import") {
                    Button("Audio File", systemImage: "waveform") { showingAudioImporter = true }
                    Button("Transcript File", systemImage: "doc.text") { showingTranscriptImporter = true }
                }
                .disabled(isWorking)
                Section("Transcription") {
                    Picker("Language", selection: $language) {
                        Text("Auto-detect").tag("auto")
                        Text("Multilingual · WhisperKit").tag("multilingual")
                        Text("Euskara · WhisperKit").tag("eu-ES")
                        ForEach(VozLanguagePolicy.supported.sorted(), id: \.self) { code in
                            Text(Locale.current.localizedString(forLanguageCode: code) ?? code).tag(code)
                        }
                    }
                    Picker("Engine", selection: $engine) {
                        Text("Auto").tag(EnginePreference.auto)
                        Text("Apple").tag(EnginePreference.apple)
                        Text("WhisperKit").tag(EnginePreference.whisper)
                        if VozLanguagePolicy.supports(language) || engine == .voz {
                            Text(VozLanguagePolicy.supports(language) ? "Voz" : "Voz · unavailable").tag(EnginePreference.voz)
                        }
                    }
                    if engine == .voz { VozInformationView() }
                    if language == "multilingual" || VozLanguagePolicy.base(language) == "eu" {
                        Text("Euskara and multilingual audio use WhisperKit, including a previous Voz selection.").font(.caption)
                    }
                    if isWorking { ProgressView("Preparing / transcribing · \(effectiveEngineName)", value: modelProgress) }
                }
                .disabled(isWorking)
                if transcriptionTask != nil {
                    Button("Cancel transcription") { transcriptionTask?.cancel() }
                    Text("Cancellation may wait for the current SDK operation.").font(.caption)
                }
                Section("Privacy") {
                    Label("Stored on this Mac", systemImage: "lock.shield.fill")
                    Text("Transcription stays local. Enhanced notes can process transcript text with Apple's Private Cloud Compute.")
                        .font(.caption).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("TransLocalAI")
        } detail: {
            VStack(alignment: .leading) {
                TextField("Meeting title", text: $title)
                    .font(.title2.bold())
                HSplitView {
                    editor(title: "Transcript", text: $transcript)
                    editor(title: "Meeting Notes", text: $notes)
                }
                if let errorMessage { Text(errorMessage).foregroundStyle(.red).font(.caption) }
            }
            .disabled(isWorking)
            .padding()
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        Task { await generateNotes() }
                    } label: {
                        if isWorking { ThinkingOrb(.composing, size: .small).accessibilityLabel("Working…") } else { Label("Create Notes", systemImage: "sparkles") }
                    }
                    .disabled(isWorking || transcript.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                }
            }
        }
        .alert(item: $pendingReplacement) { replacement in
            let message: String
            switch replacement {
            case .meeting: message = String(localized: "The current title, transcript and notes will be lost.")
            case .generatedNotes: message = String(localized: "The current notes will be lost.")
            }
            return Alert(title: Text("Replace current work?"), message: Text(message),
                         primaryButton: .destructive(Text("Replace")) { apply(replacement) },
                         secondaryButton: .cancel())
        }
        .fileImporter(isPresented: $showingAudioImporter, allowedContentTypes: [.audio], allowsMultipleSelection: false, onCompletion: importAudio)
        .fileImporter(isPresented: $showingTranscriptImporter, allowedContentTypes: [.plainText, .text, .json, .sourceCode], allowsMultipleSelection: false, onCompletion: importTranscript)
    }

    private func editor(title: String, text: Binding<String>) -> some View {
        VStack(alignment: .leading) {
            Text(title).font(.headline)
            TextEditor(text: text).font(.body.monospaced()).padding(6)
        }
        .frame(minWidth: 280)
    }

    private func apply(_ replacement: Replacement) {
        switch replacement {
        case let .meeting(newTitle, text):
            title = newTitle
            transcript = text
            notes = ""
        case let .generatedNotes(text):
            notes = text
        }
        errorMessage = nil
    }

    private func offerMeeting(_ text: String, from url: URL) {
        let replacement = Replacement.meeting(title: url.deletingPathExtension().lastPathComponent, text: text)
        if title.isEmpty && transcript.isEmpty && notes.isEmpty {
            apply(replacement)
        } else {
            pendingReplacement = replacement
        }
    }

    private func importTranscript(_ result: Result<[URL], Error>) {
        guard !isWorking, case .success(let urls) = result, let url = urls.first else { return }
        isWorking = true
        Task {
            defer { isWorking = false }
            do {
                let text = try await Task.detached(priority: .userInitiated) {
                    let scoped = url.startAccessingSecurityScopedResource()
                    defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                    return try TranscriptFileParser.text(from: Data(contentsOf: url), extension: url.pathExtension)
                }.value
                offerMeeting(text, from: url)
            } catch { errorMessage = error.localizedDescription }
        }
    }

    private func importAudio(_ result: Result<[URL], Error>) {
        guard !isWorking, case .success(let urls) = result, let url = urls.first else { return }
        isWorking = true
        modelProgress = 0
        let requestLanguage = language
        let requestEngine = engine
        let scoped = url.startAccessingSecurityScopedResource()
        transcriptionTask = Task {
            defer { if scoped { url.stopAccessingSecurityScopedResource() }; isWorking = false; transcriptionTask = nil }
            do {
                let result = try await MacTranscriber.transcribe(audioURL: url, language: requestLanguage, engine: requestEngine) { value in
                    Task { @MainActor in modelProgress = value }
                }
                try Task.checkCancellation()
                offerMeeting(result, from: url)
            } catch is CancellationError {
                // Keep the previous transcript.
            } catch { errorMessage = error.localizedDescription }
        }
    }

    private func generateNotes() async {
        guard !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        do {
            let result = try await MeetingNotesService.generate(from: transcript, title: title)
            if notes.isEmpty {
                apply(.generatedNotes(result))
            } else {
                pendingReplacement = .generatedNotes(result)
            }
        } catch { errorMessage = error.localizedDescription }
    }
}
