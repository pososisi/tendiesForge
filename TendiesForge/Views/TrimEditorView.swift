import SwiftUI
import AVKit

struct TrimEditorView: View {
    @State var project: WallpaperProject

    @State private var player: AVPlayer
    @State private var isExporting = false
    @State private var progress: TendiesExporter.Progress?
    @State private var exportedFileURL: URL?
    @State private var showShareSheet = false
    @State private var errorMessage: String?

    init(project: WallpaperProject) {
        _project = State(initialValue: project)
        _player = State(initialValue: AVPlayer(url: project.videoURL))
    }

    var body: some View {
        ZStack {
            Color.black.ignoresSafeArea()

            ScrollView {
                VStack(spacing: 24) {
                    VideoPlayer(player: player)
                        .frame(height: 320)
                        .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                        .padding(.horizontal)
                        .padding(.top, 12)

                    TextField("Название обоев", text: $project.name)
                        .textFieldStyle(.plain)
                        .padding(14)
                        .background(Color(white: 0.12), in: RoundedRectangle(cornerRadius: 14))
                        .foregroundStyle(.white)
                        .padding(.horizontal)

                    rangeCard(
                        title: "Основной луп",
                        subtitle: "Крутится бесконечно, пока телефон заблокирован",
                        color: .blue,
                        start: $project.loopStart,
                        end: $project.loopEnd
                    )

                    rangeCard(
                        title: "Момент анлока",
                        subtitle: "Проигрывается один раз сразу после разблокировки",
                        color: .orange,
                        start: $project.unlockStart,
                        end: $project.unlockEnd
                    )

                    exportSection
                }
                .padding(.bottom, 40)
            }
        }
        .navigationTitle("Редактор")
        .navigationBarTitleDisplayMode(.inline)
        .sheet(isPresented: $showShareSheet) {
            if let exportedFileURL {
                ShareSheet(items: [exportedFileURL])
            }
        }
        .alert("Не получилось", isPresented: .constant(errorMessage != nil), actions: {
            Button("Ок") { errorMessage = nil }
        }, message: {
            Text(errorMessage ?? "")
        })
    }

    @ViewBuilder
    private func rangeCard(
        title: String,
        subtitle: String,
        color: Color,
        start: Binding<Double>,
        end: Binding<Double>
    ) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Circle().fill(color).frame(width: 8, height: 8)
                Text(title).font(.headline).foregroundStyle(.white)
            }
            Text(subtitle)
                .font(.caption)
                .foregroundStyle(.white.opacity(0.55))

            DualRangeSlider(
                lowerValue: start,
                upperValue: end,
                bounds: 0...project.duration,
                trackColor: color
            )
            .frame(height: 36)

            HStack {
                Text(timeString(start.wrappedValue))
                Spacer()
                Text("длина \(String(format: "%.1f", end.wrappedValue - start.wrappedValue))с")
                Spacer()
                Text(timeString(end.wrappedValue))
            }
            .font(.caption2.monospacedDigit())
            .foregroundStyle(.white.opacity(0.5))
        }
        .padding(16)
        .background(Color(white: 0.08), in: RoundedRectangle(cornerRadius: 18, style: .continuous))
        .padding(.horizontal)
    }

    @ViewBuilder
    private var exportSection: some View {
        VStack(spacing: 12) {
            if let progress {
                VStack(spacing: 6) {
                    ProgressView(value: progress.fraction)
                        .tint(.white)
                    Text(progress.stage)
                        .font(.caption)
                        .foregroundStyle(.white.opacity(0.6))
                }
                .padding(.horizontal)
            }

            Button {
                export()
            } label: {
                HStack {
                    if isExporting {
                        ProgressView().tint(.black)
                    } else {
                        Image(systemName: "square.and.arrow.up")
                    }
                    Text(isExporting ? "Собираю .tendies…" : "Экспортировать .tendies")
                }
                .font(.headline)
                .foregroundStyle(.black)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 16)
                .background(Color.white, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            }
            .padding(.horizontal)
            .disabled(isExporting)
        }
    }

    private func export() {
        isExporting = true
        progress = nil
        Task {
            do {
                let url = try await TendiesExporter.export(project: project) { p in
                    Task { @MainActor in progress = p }
                }
                await MainActor.run {
                    exportedFileURL = url
                    isExporting = false
                    showShareSheet = true
                }
            } catch {
                await MainActor.run {
                    isExporting = false
                    errorMessage = "\(error)"
                }
            }
        }
    }

    private func timeString(_ seconds: Double) -> String {
        String(format: "%d:%02d", Int(seconds) / 60, Int(seconds) % 60)
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    let items: [Any]
    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: items, applicationActivities: nil)
    }
    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
