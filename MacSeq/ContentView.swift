import SwiftUI
import UniformTypeIdentifiers
import SwiftModCore

struct ContentView: View {
    @State private var player = PlayerModel()
    @State private var showFileImporter = false
    @State private var showPlaylistImporter = false
    @State private var selectedPlaylistIndex: Int? = nil

    var body: some View {
        VStack(spacing: 0) {
            moduleHeader
                .frame(maxWidth: .infinity, alignment: .leading)
                .dropDestination(for: URL.self) { urls, _ in
                    guard let url = urls.first else { return false }
                    player.load(url: url)
                    return true
                }
            Divider()
            transportBar
            Divider()
            positionBar
            if !player.playlist.isEmpty {
                Divider()
                playlistView
            }
        }
        .frame(minWidth: 480, minHeight: 160)
        .fileImporter(
            isPresented: $showFileImporter,
            allowedContentTypes: [.data],
            allowsMultipleSelection: false
        ) { result in
            if case .success(let urls) = result, let url = urls.first {
                player.load(url: url)
            }
        }
        .fileImporter(
            isPresented: $showPlaylistImporter,
            allowedContentTypes: [.data],
            allowsMultipleSelection: true
        ) { result in
            if case .success(let urls) = result {
                player.addToPlaylist(urls: urls)
            }
        }
        .alert("Error", isPresented: .constant(player.errorMessage != nil)) {
            Button("OK") { player.errorMessage = nil }
        } message: {
            Text(player.errorMessage ?? "")
        }
    }

    // MARK: - Subviews

    @ViewBuilder
    var moduleHeader: some View {
        if let module = player.module {
            VStack(alignment: .leading, spacing: 4) {
                Text(module.title.isEmpty ? "(untitled)" : module.title)
                    .font(.title3.monospaced())
                    .lineLimit(1)
                HStack(spacing: 8) {
                    Text(module.formatDescription)
                    dot
                    Text("\(module.channelCount) ch")
                    dot
                    Text("\(module.patternOrder.count) orders")
                    dot
                    Text("\(module.patterns.count) patterns")
                    dot
                    Text("\(module.instruments.count) instruments")
                    if let name = player.filename {
                        dot
                        Text(name)
                    }
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
            .padding(.horizontal)
            .padding(.vertical, 10)
        } else {
            Text("Drop a .MOD file here, or click Open")
                .foregroundStyle(.tertiary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()
        }
    }

    var transportBar: some View {
        HStack(spacing: 12) {
            Button("Open…") { showFileImporter = true }
                .keyboardShortcut("o")

            Button("Add…") { showPlaylistImporter = true }
                .keyboardShortcut("o", modifiers: [.shift, .command])

            Spacer()

            Button(action: handlePlayPause) {
                Label(
                    player.isPlaying ? "Pause" : "Play",
                    systemImage: player.isPlaying ? "pause.fill" : "play.fill"
                )
            }
            .keyboardShortcut(.space, modifiers: [])
            .disabled(player.module == nil)

            Button(action: player.stop) {
                Label("Stop", systemImage: "stop.fill")
            }
            .disabled(!player.hasSession)
        }
        .padding()
    }

    var positionBar: some View {
        HStack(spacing: 32) {
            PositionField(label: "Order") {
                let total = player.module?.patternOrder.count ?? 0
                return "\(player.currentOrder) / \(total)"
            }
            PositionField(label: "Row") {
                String(format: "%02d", player.currentRow)
            }
            PositionField(label: "Tempo") { "\(player.tempo)" }
            PositionField(label: "Speed") { "\(player.speed)" }
        }
        .padding()
    }

    var playlistView: some View {
        List(player.playlist.indices, id: \.self, selection: $selectedPlaylistIndex) { i in
            Text(player.playlist[i].lastPathComponent)
                .font(.system(.body, design: .monospaced))
                .listRowBackground(
                    player.playlistCurrentIndex == i
                        ? Color.accentColor.opacity(0.15)
                        : nil
                )
                .onTapGesture(count: 2) {
                    player.playPlaylistItem(at: i)
                }
        }
        .frame(minHeight: 100, maxHeight: 300)
        .dropDestination(for: URL.self) { urls, _ in
            player.addToPlaylist(urls: urls)
            return true
        }
    }

    // MARK: - Helpers

    private var dot: some View {
        Text("·").foregroundStyle(.quaternary)
    }

    private func handlePlayPause() {
        if player.hasSession {
            player.pause()
        } else {
            player.play()
        }
    }
}

struct PositionField: View {
    let label: String
    let value: () -> String

    var body: some View {
        VStack(spacing: 2) {
            Text(label)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value())
                .font(.system(.body, design: .monospaced))
                .monospacedDigit()
        }
    }
}
