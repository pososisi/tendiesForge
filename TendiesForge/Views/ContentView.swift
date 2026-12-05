import SwiftUI
import PhotosUI
import AVFoundation

struct ContentView: View {
    @State private var pickerItem: PhotosPickerItem?
    @State private var project: WallpaperProject?
    @State private var isLoadingVideo = false

    var body: some View {
        NavigationStack {
            ZStack {
                Color.black.ignoresSafeArea()

                VStack(spacing: 28) {
                    Spacer()

                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 56))
                        .foregroundStyle(.white.opacity(0.9))

                    Text("Tendies Forge")
                        .font(.system(size: 34, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Text("Выбери видео — отдельно зацикли спокойный момент,\nотдельно задай кадр, который проиграется при разблокировке.")
                        .multilineTextAlignment(.center)
                        .font(.subheadline)
                        .foregroundStyle(.white.opacity(0.6))
                        .padding(.horizontal, 32)

                    Spacer()

                    PhotosPicker(selection: $pickerItem, matching: .videos) {
                        HStack {
                            Image(systemName: "video.badge.plus")
                            Text(isLoadingVideo ? "Загружаю…" : "Выбрать видео")
                        }
                        .font(.headline)
                        .foregroundStyle(.black)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 16)
                        .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .padding(.horizontal, 24)
                    .padding(.bottom, 40)
                    .disabled(isLoadingVideo)
                }
            }
            .navigationDestination(item: $project) { project in
                TrimEditorView(project: project)
            }
            .onChange(of: pickerItem) { _, newItem in
                guard let newItem else { return }
                Task { await loadVideo(from: newItem) }
            }
        }
        .preferredColorScheme(.dark)
    }

    private func loadVideo(from item: PhotosPickerItem) async {
        isLoadingVideo = true
        defer { isLoadingVideo = false }

        guard let data = try? await item.loadTransferable(type: Data.self) else { return }
        let localURL = FileManager.default.temporaryDirectory
            .appendingPathComponent(UUID().uuidString)
            .appendingPathExtension("mov")
        do {
            try data.write(to: localURL)
            let asset = AVURLAsset(url: localURL)
            let duration = try await asset.load(.duration).seconds

            await MainActor.run {
                project = WallpaperProject(
                    videoURL: localURL,
                    duration: duration,
                    loopStart: 0,
                    loopEnd: min(duration, 4),
                    unlockStart: 0,
                    unlockEnd: min(duration, 1.2)
                )
            }
        } catch {
            // Keep it simple here: a production build should surface this
            // as an alert instead of silently dropping the import.
        }
    }
}
