import SwiftUI

extension ShapeStyle where Self == Color {
    /// For smaller text that people need to read. The system's secondary grey is below the 4.5:1 contrast that Apple's audit asks for.
    static var detail: Color { .primary.opacity(0.7) }
}
