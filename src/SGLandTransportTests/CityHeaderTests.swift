import Testing
import UIKit
@testable import SGLandTransport

@MainActor
struct CityHeaderTests {
    private let view = CityArtUIView()
    private let window: UIWindow

    init() throws {
        let scene = try #require(UIApplication.shared.connectedScenes.first as? UIWindowScene)
        window = UIWindow(windowScene: scene)
        window.addSubview(view)
        view.frame = CGRect(x: 0, y: 0, width: 400, height: 280)
        view.scale = 0.4
        window.isHidden = false
    }

    @Test(arguments: [(time: 12.0, isVisible: true), (time: 26.0, isVisible: false)])
    func helicopterFliesPast(time: TimeInterval, isVisible: Bool) {
        view.playback = .still(at: time)
        let redPixels = snapshot().filter { $0.red > 200 && $0.green < 100 && $0.blue < 100 }
        #expect(redPixels.isEmpty == !isVisible)
    }

    @Test(arguments: [(isDark: false, brightness: 200..<256), (isDark: true, brightness: 0..<60)])
    func skyFollowsTheColourScheme(isDark: Bool, brightness: Range<Int>) {
        view.isDark = isDark
        #expect(brightness.contains(Int(snapshot()[399].green)))
    }

    @Test func fillsAFrameThatIsWiderAndTallerThanTheArt() {
        view.scale = 0.2 // The art is 240 by 140 points, in the middle of the bottom edge.
        let pixels = snapshot()
        #expect(pixels.allSatisfy { $0.alpha == 255 })
        let groundLine = pixels[256 * 400..<257 * 400]
        #expect(groundLine.first == groundLine.last && groundLine.first != pixels.first)
    }

    @Test(arguments: [(playback: CityArtView.Playback.playing, moves: true), (playback: .paused, moves: false)])
    func onlyPlayingMoves(playback: CityArtView.Playback, moves: Bool) async throws {
        view.playback = .still(at: 12)
        view.playback = playback
        let before = snapshot()
        try await Task.sleep(for: .seconds(0.5))
        #expect((snapshot() != before) == moves)
    }

    private struct Pixel: Equatable {
        let red, green, blue, alpha: UInt8
    }

    /// What is on screen, one pixel per point, row by row.
    private func snapshot() -> [Pixel] {
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let image = UIGraphicsImageRenderer(size: view.bounds.size, format: format).image { _ in
            view.drawHierarchy(in: view.bounds, afterScreenUpdates: true)
        }
        let (width, height) = (Int(view.bounds.width), Int(view.bounds.height))
        var bytes = [UInt8](repeating: 0, count: width * height * 4)
        CGContext(
            data: &bytes, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
            space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )?.draw(image.cgImage!, in: CGRect(x: 0, y: 0, width: width, height: height))
        return stride(from: 0, to: bytes.count, by: 4).map {
            Pixel(red: bytes[$0], green: bytes[$0 + 1], blue: bytes[$0 + 2], alpha: bytes[$0 + 3])
        }
    }
}
