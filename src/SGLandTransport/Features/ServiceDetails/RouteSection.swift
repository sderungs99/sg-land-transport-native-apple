import SwiftUI

/// The route as a line through its stops, grey up to the stop that the user came from.
struct RouteSection: View {
    let trip: Trip
    let open: (BusStop) -> Void
    @State private var showsPreviousStops = false

    var body: some View {
        Section {
            Group {
                if !trip.previousStops.isEmpty {
                    PreviousStopsButton(count: trip.previousStops.count, isExpanded: $showsPreviousStops)
                    if showsPreviousStops {
                        // A loop service can call at the same stop twice, so the position is the identity.
                        ForEach(trip.previousStops.enumerated(), id: \.offset) { index, stop in
                            RouteStopRow(stop: stop, place: .passed, above: index == 0 ? nil : .passed, below: .passed, open: open)
                        }
                    }
                }
                ForEach(trip.stops.enumerated(), id: \.offset) { index, stop in
                    let isHere = index == 0, isLast = index == trip.stops.count - 1
                    RouteStopRow(
                        stop: stop,
                        place: isHere ? .here : isLast ? .last : .ahead,
                        above: !isHere ? .ahead : trip.previousStops.isEmpty ? nil : .passed,
                        below: isLast ? nil : .ahead,
                        open: open
                    )
                }
            }
            // The rows touch, so that their pieces of the line join.
            .listRowInsets(.vertical, 0)
            .listRowSeparator(.hidden)
        } header: {
            Text("Route").foregroundStyle(.detail)
        }
    }
}

private struct PreviousStopsButton: View {
    let count: Int
    @Binding var isExpanded: Bool

    var body: some View {
        Button {
            withAnimation { isExpanded.toggle() }
        } label: {
            // The expanded line starts at the first stop.
            RouteRow(place: nil, above: isExpanded ? nil : .passed, below: isExpanded ? nil : .passed) {
                HStack {
                    Text("^[\(count) previous stop](inflect: true)").foregroundStyle(.detail)
                    Spacer()
                    Image(systemName: "chevron.right")
                        .font(.footnote.bold())
                        .foregroundStyle(.tint)
                        .rotationEffect(.degrees(isExpanded ? 90 : 0))
                        .accessibilityHidden(true)
                }
            }
        }
        .buttonStyle(.plain)
        .accessibilityValue(isExpanded ? "Expanded" : "Collapsed")
    }
}

private struct RouteStopRow: View {
    let stop: BusStop
    let place: RoutePlace
    let above: RouteLeg?
    let below: RouteLeg?
    let open: (BusStop) -> Void

    var body: some View {
        Button { open(stop) } label: {
            RouteRow(place: place, above: above, below: below) {
                HStack(alignment: .firstTextBaseline) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(stop.name).fontWeight(place == .here || place == .last ? .semibold : .regular)
                        Text("\(stop.code) | \(stop.road)").font(.subheadline).foregroundStyle(.detail)
                    }
                    Spacer(minLength: 0)
                    if stop.isAtTrainStation {
                        Image(systemName: "tram.fill").font(.footnote).foregroundStyle(.detail).accessibilityLabel("Train station")
                    }
                }
            }
        }
        .tint(.primary)
        .accessibilityValue(place == .here ? "Your stop" : place == .last ? "Last stop" : "")
    }
}

private enum RoutePlace { case passed, here, ahead, last }

private enum RouteLeg {
    case passed, ahead

    var color: Color {
        switch self {
        case .passed: Color(.systemGray3)
        case .ahead: .accentColor
        }
    }
}

/// A row with its piece of the line. Without a place, the line runs past.
private struct RouteRow<Content: View>: View {
    let place: RoutePlace?
    let above: RouteLeg?
    let below: RouteLeg?
    @ViewBuilder let content: Content

    private let padding: CGFloat = 10
    @ScaledMetric(relativeTo: .body) private var firstLineHeight: CGFloat = 22

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 0) {
                Rectangle().fill(above?.color ?? .clear).frame(height: padding + firstLineHeight / 2)
                Rectangle().fill(below?.color ?? .clear)
            }
            .frame(width: 5)
            .overlay(alignment: .top) {
                if let place { RouteMark(place: place).frame(height: 2 * padding + firstLineHeight) }
            }
            .frame(width: 20)
            .accessibilityHidden(true)
            content.padding(.vertical, padding)
        }
        .contentShape(.rect)
    }
}

private struct RouteMark: View {
    let place: RoutePlace
    private let background = Color(.secondarySystemGroupedBackground)

    var body: some View {
        switch place {
        case .passed: ring(RouteLeg.passed.color)
        case .ahead: ring(RouteLeg.ahead.color)
        case .here: Circle().fill(RouteLeg.ahead.color).strokeBorder(background, lineWidth: 3).frame(width: 20, height: 20)
        case .last: Circle().fill(RouteLeg.ahead.color).frame(width: 16, height: 16)
        }
    }

    private func ring(_ color: Color) -> some View {
        Circle().fill(background).strokeBorder(color, lineWidth: 2.5).frame(width: 11, height: 11)
    }
}
