import CoreGraphics
import Foundation

/// The skyline and its motion. CityArt.json was converted once from the Flutter app's Flare file, with the exporter in commit 7aaf1e8.
/// Its sky, water, ground line and glow were then extended past `size`, for screens that show more, and the helicopter fades in and out.
nonisolated struct CityArt: Decodable {
    let size: CGSize
    let duration: TimeInterval
    let layers: [Layer]

    static func bundled() throws -> CityArt {
        guard let url = Bundle.main.url(forResource: "CityArt", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try JSONDecoder().decode(CityArt.self, from: Data(contentsOf: url))
    }

    /// Art that moves as one piece, in the coordinates of its parent layer.
    struct Layer: Decodable {
        let shapes: [Shape]
        let layers: [Layer]
        let position: CGPoint
        let rotation: CGFloat
        /// The key times of every track, as fractions of the art's duration.
        let times: [Double]
        /// Values at `times`, by `CALayer` key path. Empty when the layer stands still.
        let tracks: [String: [Double]]
    }

    struct Shape: Decodable {
        enum Paint {
            case fill(Color)
            case stroke(Color, width: CGFloat)
            case gradient(RadialGradient)
        }

        let path: CGPath
        let paint: Paint

        private enum CodingKeys: CodingKey {
            case rect, path, fill, stroke, width, gradient
        }

        init(from decoder: Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            if let rect = try container.decodeIfPresent(CGRect.self, forKey: .rect) {
                path = CGPath(rect: rect, transform: nil)
            } else {
                path = Self.path(from: try container.decode([CGFloat].self, forKey: .path))
            }
            if let color = try container.decodeIfPresent(Color.self, forKey: .fill) {
                paint = .fill(color)
            } else if let color = try container.decodeIfPresent(Color.self, forKey: .stroke) {
                paint = .stroke(color, width: try container.decode(CGFloat.self, forKey: .width))
            } else {
                paint = .gradient(try container.decode(RadialGradient.self, forKey: .gradient))
            }
        }

        /// Reads 0 as move, 1 as line, 2 as curve and 3 as close, each followed by its points.
        private static func path(from numbers: [CGFloat]) -> CGPath {
            let path = CGMutablePath()
            var numbers = numbers.makeIterator()
            func point() -> CGPoint {
                CGPoint(x: numbers.next() ?? 0, y: numbers.next() ?? 0)
            }
            while let command = numbers.next() {
                switch command {
                case 0:
                    path.move(to: point())
                case 1:
                    path.addLine(to: point())
                case 2:
                    let (control1, control2) = (point(), point())
                    path.addCurve(to: point(), control1: control1, control2: control2)
                default:
                    path.closeSubpath()
                }
            }
            return path
        }
    }

    struct RadialGradient: Decodable {
        let center: CGPoint
        let radius: CGFloat
        let colors: [Color]
        let locations: [CGFloat]
    }

    struct Color: Decodable {
        private let red, green, blue, alpha: CGFloat

        init(from decoder: Decoder) throws {
            let container = try decoder.singleValueContainer()
            guard let rgba = UInt32(try container.decode(String.self), radix: 16) else {
                throw DecodingError.dataCorruptedError(in: container, debugDescription: "Not an RRGGBBAA colour")
            }
            func channel(_ shift: UInt32) -> CGFloat { CGFloat(rgba >> shift & 0xff) / 255 }
            (red, green, blue, alpha) = (channel(24), channel(16), channel(8), channel(0))
        }

        /// In dark mode the lightness flips and the hue stays, so white towers on a pale sky turn dark on a night sky.
        func cgColor(isDark: Bool) -> CGColor {
            let shift = isDark ? 1 - max(red, green, blue) - min(red, green, blue) : 0
            return CGColor(srgbRed: red + shift, green: green + shift, blue: blue + shift, alpha: alpha)
        }
    }
}
