import Foundation

/// Generates minimal-but-valid CAML (CoreAnimation markup) for the two
/// layer types PosterBoard wallpapers use here:
///
/// - "loop" layer: a CAKeyframeAnimation over the frame sequence with
///   calculationMode="discrete" and repeatCount="inf" — this is the
///   wallpaper you see sitting on the lock screen.
/// - "once" layer: the same idea but repeatCount="1" and removedOnCompletion
///   left at its default, so it plays exactly once (on unlock) and then
///   gets out of the way, revealing the loop layer underneath again.
///
/// NOTE: the exact tag set PosterBoard accepts has drifted across iOS
/// 17–27 betas in the community repos we looked at. Treat this file as
/// the known-good starting point (same shape as mp4To.Tendies /
/// Tendies Studio output) — if a specific iOS build rejects it, the
/// fix is almost always a missing/renamed attribute here, not a
/// structural rewrite.
enum CAMLBuilder {

    static func writeLoopLayer(to url: URL, frameCount: Int, fps: Int, width: Int, height: Int) throws {
        let xml = layerXML(frameCount: frameCount, fps: fps, width: width, height: height, repeatCount: "inf", layerID: "bg")
        try xml.write(to: url, atomically: true, encoding: .utf8)
    }

    static func writeOnceLayer(to url: URL, frameCount: Int, fps: Int, width: Int, height: Int) throws {
        let xml = layerXML(frameCount: frameCount, fps: fps, width: width, height: height, repeatCount: "1", layerID: "fg")
        try xml.write(to: url, atomically: true, encoding: .utf8)
    }

    private static func layerXML(frameCount: Int, fps: Int, width: Int, height: Int, repeatCount: String, layerID: String) -> String {
        let keyTimes = (0..<frameCount).map { String(Double($0) / Double(max(frameCount - 1, 1))) }
        let values = (1...frameCount).map { String(format: "assets/%04d.jpg", $0) }
        let duration = Double(frameCount) / Double(fps)

        func join(_ items: [String]) -> String {
            items.map { "<string>\($0)</string>" }.joined(separator: "\n            ")
        }

        return """
        <?xml version="1.0" encoding="UTF-8"?>
        <caml xmlns="http://www.apple.com/CoreAnimation/1.0">
          <CALayer id="\(layerID)" geometryFlipped="0" bounds="0 0 \(width) \(height)" position="\(width / 2) \(height / 2)">
            <animations>
              <CAKeyframeAnimation keyPath="contents" duration="\(duration)" repeatCount="\(repeatCount)"
                                    calculationMode="discrete" removedOnCompletion="0" fillMode="forwards">
                <keyTimes>
                  \(join(keyTimes))
                </keyTimes>
                <values>
                  \(join(values))
                </values>
              </CAKeyframeAnimation>
            </animations>
          </CALayer>
        </caml>
        """
    }
}
