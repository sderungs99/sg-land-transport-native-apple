import SwiftUI

/// The minutes between buses for each part of the day.
struct FrequencySection: View {
    let frequency: BusService.Frequency
    let now: () -> Date
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize > .large
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 12))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 6))
        Section {
            TimelineView(.everyMinute) { _ in
                let current = BusService.Period(at: now())
                layout {
                    ForEach(BusService.Period.allCases, id: \.self) { period in
                        if period != .morningPeak { Divider() }
                        PeriodFrequency(period: period, minutes: frequency.minutes(in: period), isCurrent: period == current)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7) // For the hours on narrow iPhones and next to the favorites.
                            .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
            }
        } header: {
            Text("Minutes Between Buses").foregroundStyle(.detail)
        }
    }
}

private struct PeriodFrequency: View {
    let period: BusService.Period
    let minutes: ClosedRange<Int>?
    let isCurrent: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            written.monospacedDigit().fontWeight(isCurrent ? .bold : .regular)
            VStack(alignment: .leading, spacing: 1) {
                Text(isCurrent ? "Now" : period.name)
                    .font(.caption.weight(isCurrent ? .bold : .regular))
                    .foregroundStyle(isCurrent ? Color.primary : .detail)
                Text(period.hours).font(.caption).foregroundStyle(.detail)
            }
        }
        .accessibilityElement(children: .combine)
    }

    private var written: Text {
        guard let minutes else { return Text("n/a").accessibilityLabel("No service") }
        return minutes.count == 1 ? Text("\(minutes.lowerBound)") : Text("\(minutes.lowerBound)–\(minutes.upperBound)")
    }
}

private extension BusService.Period {
    var name: LocalizedStringKey {
        switch self {
        case .morningPeak: "Morning"
        case .daytime: "Daytime"
        case .eveningPeak: "Evening"
        case .night: "Night"
        }
    }

    var hours: LocalizedStringKey {
        switch self {
        case .morningPeak: "06:30–08:30"
        case .daytime: "08:31–16:59"
        case .eveningPeak: "17:00–19:00"
        case .night: "After 19:00"
        }
    }
}
