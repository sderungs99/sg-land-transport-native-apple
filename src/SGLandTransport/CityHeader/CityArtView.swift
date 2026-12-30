import SwiftUI

/// Plays `CityArt` with Core Animation. Each layer is drawn once and the system's render server moves it,
/// so the app does no work per frame.
struct CityArtView: UIViewRepresentable {
    enum Playback: Equatable {
        case playing
        case paused
        case still(at: TimeInterval)
    }

    let playback: Playback
    /// Points per unit of the art. It stands centred on the bottom edge, and its sky, ground line and water fill the rest of the frame.
    let scale: CGFloat

    func makeUIView(context: Context) -> CityArtUIView {
        CityArtUIView()
    }

    func updateUIView(_ view: CityArtUIView, context: Context) {
        view.isDark = context.environment.colorScheme == .dark
        view.playback = playback
        view.scale = scale
    }
}

final class CityArtUIView: UIView {
    private let art: CityArt
    private let root = CALayer()
    private var drawnScale: CGFloat = 0

    var isDark = false {
        didSet {
            if isDark != oldValue {
                redraw()
            }
        }
    }

    var scale: CGFloat = 0 {
        didSet {
            if scale != oldValue {
                setNeedsLayout()
            }
        }
    }

    var playback = CityArtView.Playback.paused {
        didSet {
            guard playback != oldValue else { return }
            let now = CACurrentMediaTime()
            root.timeOffset = root.convertTime(now, from: nil)
            root.beginTime = 0
            root.speed = 0
            switch playback {
            case .playing:
                root.beginTime = layer.convertTime(now, from: nil)
                root.speed = 1
            case .paused:
                break
            case .still(let time):
                root.timeOffset = time
            }
        }
    }

    init() {
        art = try! CityArt.bundled() // A build without its own resource cannot ship. CityHeaderTests covers it.
        super.init(frame: .zero)
        clipsToBounds = true
        root.speed = 0
        root.anchorPoint = .zero
        root.bounds.size = art.size
        for layer in art.layers {
            root.addSublayer(CityLayer(layer, duration: art.duration))
        }
        layer.addSublayer(root)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard scale > 0 else { return }
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let displayScale = traitCollection.displayScale
        root.position = CGPoint(
            x: ((bounds.width - art.size.width * scale) / 2 * displayScale).rounded() / displayScale,
            y: ((bounds.height - art.size.height * scale) * displayScale).rounded() / displayScale)
        root.setAffineTransform(CGAffineTransform(scaleX: scale, y: scale))
        CATransaction.commit()

        // Bitmaps scale down well and up a little, so the art is not drawn for every frame of a window that changes size.
        let pixels = scale * displayScale
        if pixels > drawnScale * 1.25 || pixels < drawnScale / 2 {
            drawnScale = pixels
            redraw()
        }
    }

    private func redraw() {
        guard drawnScale > 0 else { return }
        for case let layer as CityLayer in root.sublayers ?? [] {
            layer.redraw(scale: drawnScale, isDark: isDark)
        }
    }
}

/// One `CityArt.Layer`.
nonisolated final class CityLayer: CALayer {
    private let shapes: [CityArt.Shape]
    private var isDark = false

    init(_ art: CityArt.Layer, duration: TimeInterval) {
        shapes = art.shapes
        super.init()
        position = art.position
        setAffineTransform(CGAffineTransform(rotationAngle: art.rotation))
        for child in art.layers {
            addSublayer(CityLayer(child, duration: duration))
        }
        for (keyPath, values) in art.tracks {
            let animation = CAKeyframeAnimation(keyPath: keyPath)
            animation.keyTimes = art.times as [NSNumber]
            animation.values = values
            animation.duration = duration
            animation.repeatCount = .infinity
            // The fastest part moves less than a point per frame at 30 Hz.
            animation.preferredFrameRateRange = CAFrameRateRange(minimum: 15, maximum: 30, preferred: 30)
            animation.beginTime = .leastNonzeroMagnitude // Zero would mean the moment of the first commit.
            animation.isRemovedOnCompletion = false // Otherwise the system drops it in the background.
            add(animation, forKey: keyPath)
        }
    }

    override init(layer: Any) {
        shapes = (layer as? CityLayer)?.shapes ?? []
        super.init(layer: layer)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError()
    }

    /// Only the tracks animate. A redraw must not cross-fade.
    override class func defaultAction(forKey event: String) -> (any CAAction)? {
        NSNull()
    }

    func redraw(scale: CGFloat, isDark: Bool) {
        self.isDark = isDark
        for case let child as CityLayer in sublayers ?? [] {
            child.redraw(scale: scale, isDark: isDark)
        }
        guard !shapes.isEmpty else { return }
        var rect = CGRect.null
        if shapes.count == 1, case .fill(let color) = shapes[0].paint, shapes[0].path.isRect(&rect) {
            // A plain rectangle needs no bitmap.
            backgroundColor = color.cgColor(isDark: isDark)
            allowsEdgeAntialiasing = true
        } else {
            // A glow has no edges to keep sharp, so a small bitmap does.
            contentsScale = if case .gradient = shapes[0].paint { scale / 4 } else { scale }
            rect = shapes.reduce(.null) { $0.union($1.bounds) }
            // Whole pixels keep the still layers sharp.
            let toPixels = CGAffineTransform(scaleX: contentsScale, y: contentsScale)
            rect = rect.applying(toPixels).integral.applying(toPixels.inverted())
            setNeedsDisplay()
        }
        bounds = rect
        // Puts the layer's own origin, not its centre, at `position`.
        anchorPoint = CGPoint(x: -rect.minX / rect.width, y: -rect.minY / rect.height)
    }

    override func draw(in context: CGContext) {
        context.setMiterLimit(4) // Flutter's default
        for shape in shapes {
            context.addPath(shape.path)
            switch shape.paint {
            case .fill(let color):
                context.setFillColor(color.cgColor(isDark: isDark))
                context.fillPath()
            case .stroke(let color, let width):
                context.setStrokeColor(color.cgColor(isDark: isDark))
                context.setLineWidth(width)
                context.strokePath()
            case .gradient(let gradient):
                let colors = gradient.colors.map { $0.cgColor(isDark: isDark) } as CFArray
                guard let ramp = CGGradient(colorsSpace: nil, colors: colors, locations: gradient.locations) else { continue }
                context.saveGState()
                context.clip()
                context.drawRadialGradient(
                    ramp, startCenter: gradient.center, startRadius: 0, endCenter: gradient.center,
                    endRadius: gradient.radius, options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
                context.restoreGState()
            }
        }
    }
}

private extension CityArt.Shape {
    nonisolated var bounds: CGRect {
        let box = path.boundingBoxOfPath
        return switch paint {
        case .stroke(_, let width): box.insetBy(dx: -width * 2, dy: -width * 2) // Miter limit 4, half each side
        case .fill, .gradient: box
        }
    }
}
