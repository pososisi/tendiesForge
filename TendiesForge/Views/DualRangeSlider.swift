import SwiftUI

/// A minimal two-handle range slider, styled like the native Photos
/// trim control: a track, a highlighted selected range, and two round
/// drag handles clamped so the lower handle can't pass the upper one.
struct DualRangeSlider: View {
    @Binding var lowerValue: Double
    @Binding var upperValue: Double
    let bounds: ClosedRange<Double>
    var trackColor: Color = .blue

    @State private var dragStartLower: Double?
    @State private var dragStartUpper: Double?

    private let handleSize: CGFloat = 26
    private let hitAreaSize: CGFloat = 44
    private let minGap: Double = 0.2

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width - handleSize
            let span = max(bounds.upperBound - bounds.lowerBound, 0.001)

            let lowerX = handleSize / 2 + width * CGFloat((lowerValue - bounds.lowerBound) / span)
            let upperX = handleSize / 2 + width * CGFloat((upperValue - bounds.lowerBound) / span)

            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.white.opacity(0.12))
                    .frame(height: 6)

                Capsule()
                    .fill(trackColor)
                    .frame(width: max(upperX - lowerX, 2), height: 6)
                    .offset(x: lowerX)

                handle(at: lowerX) { translation, isEnding in
                    if isEnding { dragStartLower = nil; return }
                    let start = dragStartLower ?? lowerValue
                    if dragStartLower == nil { dragStartLower = start }
                    let delta = Double(translation / width) * span
                    lowerValue = min(max(bounds.lowerBound, start + delta), upperValue - minGap)
                }

                handle(at: upperX) { translation, isEnding in
                    if isEnding { dragStartUpper = nil; return }
                    let start = dragStartUpper ?? upperValue
                    if dragStartUpper == nil { dragStartUpper = start }
                    let delta = Double(translation / width) * span
                    upperValue = max(min(bounds.upperBound, start + delta), lowerValue + minGap)
                }
            }
        }
    }

    @ViewBuilder
    private func handle(at x: CGFloat, onDrag: @escaping (CGFloat, Bool) -> Void) -> some View {
        Circle()
            .fill(Color.white)
            .frame(width: handleSize, height: handleSize)
            .shadow(radius: 2)
            .frame(width: hitAreaSize, height: hitAreaSize) // larger, centered hit area
            .contentShape(Rectangle())
            .offset(x: x - hitAreaSize / 2)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in onDrag(value.translation.width, false) }
                    .onEnded { value in onDrag(value.translation.width, true) }
            )
    }
}
