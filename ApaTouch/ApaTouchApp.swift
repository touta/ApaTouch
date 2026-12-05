import SwiftUI
import CoreNFC
import AVFoundation
import UniformTypeIdentifiers

@main
struct ApaTouchApp: App {
    @StateObject private var reader = TouchReader()
    var body: some Scene {
        WindowGroup { ContentView(reader: reader) }
    }
}

struct ContentView: View {
    @ObservedObject var reader: TouchReader
    @State private var importing = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        ScrollView {
            VStack(spacing: 24) {
                Text("APA TOUCH").font(.system(.caption, design: .monospaced).weight(.semibold))
                    .tracking(5).foregroundStyle(.secondary)
                Image(systemName: "wave.3.right.circle.fill")
                    .font(.system(size: 104, weight: .light))
                    .foregroundStyle(.orange)
                    .accessibilityHidden(true)
                Text("アパァ〜♪").font(.system(size: 44, weight: .heavy))
                Text(reader.status).font(.headline).multilineTextAlignment(.center)
                Text("\(reader.count) TOUCHES").font(.system(.title2, design: .monospaced).weight(.semibold))
                    .monospacedDigit()
                if let kind = reader.lastKind {
                    Text("最後の検知: \(kind)").font(.caption).foregroundStyle(.secondary)
                }
                Button {
                    if reader.running { reader.stop() } else { reader.start() }
                } label: {
                    Label(reader.running ? "読み取り終了" : "カード待ち受け開始", systemImage: "wave.3.right")
                        .font(.headline).frame(maxWidth: .infinity).padding(8)
                }.buttonStyle(.borderedProminent).tint(.orange)
                Text("iPhoneの上端にカードをかざしてください。\n音が鳴ったら離し、次のカードをかざせます。")
                    .font(.footnote).foregroundStyle(.secondary).multilineTextAlignment(.center)
                Divider()
                VStack(spacing: 12) {
                    Text(reader.customAudio ? "音源: 取り込んだファイル" : "音源: サウンドロゴ風の合成音声")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Button("音を試す", systemImage: "speaker.wave.2") { reader.preview() }
                        .buttonStyle(.bordered)
                    Button("音源をファイルから選択", systemImage: "folder") { importing = true }
                        .disabled(reader.running)
                    if reader.customAudio {
                        Button("合成音声に戻す", role: .destructive) { reader.resetAudio() }
                            .disabled(reader.running)
                    }
                    if let error = reader.audioError {
                        Text(error).font(.footnote).foregroundStyle(.red)
                    }
                }
                Divider()
                VStack(spacing: 10) {
                    Text("Inspired by APA MUSEUM")
                        .font(.subheadline.weight(.semibold))
                    Text("アパホテルの理念と、アパミュージアムの体験展示に感銘を受けて制作したファンメイドアプリです。")
                        .font(.footnote).multilineTextAlignment(.center)
                    Link(destination: URL(string: "https://www.apahotel.com/museum/makuhari/")!) {
                        Label("本物の体験はアパミュージアムへ", systemImage: "arrow.up.right.square")
                            .font(.subheadline.weight(.medium))
                    }
                    .tint(.orange)
                    Text("アパグループとは関係のない非公式アプリです。")
                        .font(.caption).foregroundStyle(.secondary)
                }
                .multilineTextAlignment(.center)
                Text("カードへの書き込み・カード情報の外部送信なし")
                    .font(.caption2).foregroundStyle(.secondary).multilineTextAlignment(.center)
            }.padding(28).frame(maxWidth: 480)
                .frame(maxWidth: .infinity)
        }
        .fileImporter(isPresented: $importing, allowedContentTypes: [.audio]) { result in
            switch result {
            case .success(let url): reader.importAudio(url)
            case .failure(let error): reader.audioError = error.localizedDescription
            }
        }
        .onChange(of: scenePhase) { phase in
            // NFCのシステムシート表示でinactiveになる可能性があるため、backgroundのみ終了。
            if phase == .background { reader.stop() }
        }
    }
}

// NFC delegate is delivered on the main queue; all state is confined to that queue.
final class TouchReader: NSObject, ObservableObject, NFCTagReaderSessionDelegate {
    @Published private(set) var status = "待ち受けを開始してください"
    @Published private(set) var running = false
    @Published private(set) var count = 0
    @Published private(set) var lastKind: String?
    @Published private(set) var customAudio = false
    @Published var audioError: String?

    private var session: NFCTagReaderSession?
    private var presenceWork: DispatchWorkItem?
    private var processing = false
    private var fallbackID: Data?
    private var fallbackTime: TimeInterval = 0
    private var player: AVAudioPlayer?
    private var syntheticPlayer: AVAudioPlayer?
    private let speech = AVSpeechSynthesizer()
    private let defaults = UserDefaults.standard
    private let fileKey = "customAudioFilename"

    private var directory: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
    }

    override init() {
        super.init()
        if let url = Bundle.main.url(forResource: "apa_synthetic", withExtension: "wav"),
           let audio = try? AVAudioPlayer(contentsOf: url) {
            syntheticPlayer = audio
            audio.prepareToPlay()
        }
        if let name = defaults.string(forKey: fileKey),
           let audio = try? AVAudioPlayer(contentsOf: directory.appendingPathComponent(name)) {
            player = audio
            audio.prepareToPlay()
            customAudio = true
        }
    }

    func start() {
        guard session == nil else { return }
        guard NFCTagReaderSession.readingAvailable else {
            status = "この端末ではNFCを利用できません"
            return
        }
        guard let newSession = NFCTagReaderSession(
            pollingOption: [.iso14443, .iso18092, .iso15693], delegate: self, queue: .main
        ) else {
            status = "NFCセッションを作成できませんでした"
            return
        }
        processing = false
        fallbackID = nil
        session = newSession
        running = true
        status = "読み取り開始中…"
        newSession.alertMessage = "カードをiPhoneの上端にかざしてください。"
        newSession.begin()
    }

    func stop() {
        guard let current = session else { return }
        clearSession()
        status = "読み取り終了 • もう一度開始できます"
        current.invalidate()
    }

    private func clearSession() {
        presenceWork?.cancel()
        presenceWork = nil
        processing = false
        fallbackID = nil
        session = nil
        running = false
    }

    func tagReaderSessionDidBecomeActive(_ session: NFCTagReaderSession) {
        guard self.session === session else { return }
        status = "カードをかざしてください"
    }

    func tagReaderSession(_ session: NFCTagReaderSession, didInvalidateWithError error: Error) {
        guard self.session === session else { return }
        clearSession()
        switch (error as? NFCReaderError)?.code {
        case .readerSessionInvalidationErrorSessionTimeout:
            status = "時間切れ • もう一度開始してください"
        case .readerSessionInvalidationErrorUserCanceled:
            status = "読み取り終了 • もう一度開始できます"
        default:
            status = "NFC終了: \(error.localizedDescription)"
        }
    }

    func tagReaderSession(_ session: NFCTagReaderSession, didDetect tags: [NFCTag]) {
        guard self.session === session, !processing else { return }
        guard let tag = tags.first else { return }
        processing = true
        if tags.count > 1 {
            session.alertMessage = "カードを1枚ずつかざしてください。"
            status = "複数カードを検知しました"
            schedule(after: 0.6, session: session) { [weak self, weak session] in
                guard let self, let session else { return }
                self.resumePolling(session)
            }
            return
        }

        let (kind, identifier) = describe(tag)
        let now = ProcessInfo.processInfo.systemUptime
        // 接続不能なタグは再ポーリングで拾う。近接し続けている同一タグの連打を抑制。
        let duplicate = identifier != nil && identifier == fallbackID && now - fallbackTime < 2.0
        fallbackID = identifier
        fallbackTime = now
        if !duplicate {
            count += 1
            lastKind = kind
            play()
        }
        status = "カードを検知 • 離してください"
        session.alertMessage = "アパァ〜♪  カードを離してください。"

        // 検知だけで再生する。connectはタグ離脱の監視のためで、データ読み出しはしない。
        session.connect(to: tag) { [weak self, weak session] error in
            DispatchQueue.main.async {
                guard let self, let session, self.session === session else { return }
                if error == nil {
                    self.waitForRemoval(tag, session: session)
                } else {
                    self.schedule(after: 0.7, session: session) { [weak self, weak session] in
                        guard let self, let session else { return }
                        self.resumePolling(session)
                    }
                }
            }
        }
    }

    private func describe(_ tag: NFCTag) -> (String, Data?) {
        switch tag {
        case .miFare(let t): return ("MIFARE / Type A", t.identifier)
        case .feliCa(let t):
            let code = t.currentSystemCode.map { String(format: "%02X", $0) }.joined()
            return ("FeliCa (\(code))", t.currentIDm)
        case .iso7816(let t): return ("ISO 7816", t.identifier)
        case .iso15693(let t): return ("ISO 15693", t.identifier)
        @unknown default: return ("NFC", nil)
        }
    }

    private func waitForRemoval(_ tag: NFCTag, session: NFCTagReaderSession) {
        schedule(after: 0.15, session: session) { [weak self, weak session] in
            guard let self, let session else { return }
            if tag.isAvailable {
                self.waitForRemoval(tag, session: session)
            } else {
                self.fallbackID = nil
                self.resumePolling(session)
            }
        }
    }

    private func schedule(after delay: TimeInterval, session: NFCTagReaderSession, action: @escaping () -> Void) {
        presenceWork?.cancel()
        let work = DispatchWorkItem { [weak self, weak session] in
            guard let self, let session, self.session === session else { return }
            self.presenceWork = nil
            action()
        }
        presenceWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    private func resumePolling(_ session: NFCTagReaderSession) {
        guard self.session === session else { return }
        processing = false
        status = "カードをかざしてください"
        session.alertMessage = "次のカードをかざしてください。"
        session.restartPolling()
    }

    func preview() { play() }

    private func play() {
        audioError = nil
        do {
            let audio = AVAudioSession.sharedInstance()
            try audio.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try audio.setActive(true)
        } catch { audioError = error.localizedDescription }
        speech.stopSpeaking(at: .immediate)
        syntheticPlayer?.stop()
        if let player {
            player.stop()
            player.currentTime = 0
            if player.play() { return }
            audioError = "音源を再生できないため合成音声を使用します。"
        }
        if let syntheticPlayer {
            syntheticPlayer.currentTime = 0
            if syntheticPlayer.play() { return }
        }
        let utterance = AVSpeechUtterance(string: "アパァー！")
        utterance.voice = AVSpeechSynthesisVoice(language: "ja-JP")
        utterance.rate = 0.38
        utterance.pitchMultiplier = 1.7
        speech.speak(utterance)
    }

    func importAudio(_ url: URL) {
        let accessed = url.startAccessingSecurityScopedResource()
        defer { if accessed { url.stopAccessingSecurityScopedResource() } }
        let oldName = defaults.string(forKey: fileKey)
        let suffix = url.pathExtension.isEmpty ? "audio" : url.pathExtension
        let name = UUID().uuidString + "." + suffix
        let destination = directory.appendingPathComponent(name)
        do {
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            try FileManager.default.copyItem(at: url, to: destination)
            let candidate = try AVAudioPlayer(contentsOf: destination)
            candidate.prepareToPlay()
            player?.stop()
            syntheticPlayer?.stop()
            speech.stopSpeaking(at: .immediate)
            player = candidate
            defaults.set(name, forKey: fileKey)
            customAudio = true
            audioError = nil
            if let oldName { try? FileManager.default.removeItem(at: directory.appendingPathComponent(oldName)) }
        } catch {
            try? FileManager.default.removeItem(at: destination)
            audioError = "音源を取り込めません: \(error.localizedDescription)"
        }
    }

    func resetAudio() {
        player?.stop()
        syntheticPlayer?.stop()
        player = nil
        if let name = defaults.string(forKey: fileKey) {
            try? FileManager.default.removeItem(at: directory.appendingPathComponent(name))
        }
        defaults.removeObject(forKey: fileKey)
        customAudio = false
        audioError = nil
    }
}
