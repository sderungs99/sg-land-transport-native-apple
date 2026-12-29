import SwiftUI

struct BusStopRow: View {
    let stop: BusStop
    var metres: Int?
    var highlight = ""

    var body: some View {
        LabeledContent {
            if let metres { Text(metres.asMetres).foregroundStyle(.detail) }
        } label: {
            Text(stop.name.highlighting(highlight))
            Text("\(stop.code) | \(stop.road)".highlighting(highlight)).foregroundStyle(.detail)
        }
    }
}

extension Int {
    var asMetres: String { "\(self) m" }
}

extension String {
    /// Marks the first match, ignoring case.
    func highlighting(_ text: String) -> AttributedString {
        var result = AttributedString(self)
        if !text.isEmpty, let range = result.range(of: text, options: .caseInsensitive) {
            result[range].inlinePresentationIntent = .stronglyEmphasized
            result[range].foregroundColor = .accentColor
        }
        return result
    }
}
