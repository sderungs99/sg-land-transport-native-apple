import SwiftUI

struct BusStopRow: View {
    let stop: BusStop
    var metres: Int?
    var highlight = ""

    var body: some View {
        LabeledContent {
            if let metres { Text(metres.asMetres).foregroundStyle(.detail) }
        } label: {
            Text(stop.name.highlighting(highlight)).foregroundStyle(Color.primary)
            Text("\(stop.code) | \(stop.road)".highlighting(highlight)).foregroundStyle(.detail)
        }
    }
}

extension Int {
    var asMetres: String { "\(self) m" }
}

extension String {
    /// Marks every match, ignoring case.
    func highlighting(_ text: String) -> AttributedString {
        var result = AttributedString(self)
        var rest = result.startIndex
        while !text.isEmpty, let range = result[rest...].range(of: text, options: .caseInsensitive) {
            result[range].inlinePresentationIntent = .stronglyEmphasized
            result[range].foregroundColor = .blue
            rest = range.upperBound
        }
        return result
    }
}
