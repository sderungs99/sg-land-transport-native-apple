import SwiftUI

/// A list with the stop or bus that was opened from it next to it. At compact width, a stop covers the list and a bus is a sheet.
struct DetailSplitView<Sidebar: View, Placeholder: View>: View {
    @Binding var opened: OpenedDetail
    /// Opened when there is room next to the list and nothing is open.
    var suggestion: BusStop?
    @ViewBuilder let sidebar: Sidebar
    @ViewBuilder let placeholder: Placeholder

    @Environment(\.horizontalSizeClass) private var width

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(.all), preferredCompactColumn: $opened.compactColumn) {
            sidebar
                .toolbar(removing: .sidebarToggle)
                .navigationSplitViewColumnWidth(min: 320, ideal: 330)
                .background { TabBarInsetUpdate() }
        } detail: {
            NavigationStack(path: $opened.path) {
                Group {
                    switch opened.root {
                    case .stop(let stop): ArrivalsScreen(stop: stop) { opened.path.append($0) }
                    case .bus(let bus): ServiceDetailsScreen(selection: bus) { opened.root = .stop($0) }
                    case nil: placeholder
                    }
                }
                .navigationDestination(for: BusStop.self) { stop in
                    ArrivalsScreen(stop: stop) { opened.path.append($0) }
                }
            }
            // On the stack, not on its content: at compact width, SwiftUI cancels the tasks of new content in an old stack.
            .id(opened.root)
            // Without this, the list slides over the detail on the inner display of iPhone Duo in portrait.
            .navigationSplitViewColumnWidth(min: 320, ideal: 320)
        }
        .navigationSplitViewStyle(.balanced)
        .serviceDetails($opened.sheet) { opened.root = .stop($0) }
        .onChange(of: width, initial: true) { opened.isCompact = width == .compact }
        .onChange(of: opened.isCompact || opened.root != nil ? nil : suggestion, initial: true) { _, suggestion in
            if let suggestion { opened.root = .stop(suggestion) }
        }
    }
}

/// Lets the split view around it reach up behind the tab bar of iPad the first time its tab is shown.
///
/// UIKit keeps the content of a tab below the tab bar, unless that content is a split view or navigation controller. It looks when the tab
/// appears, but SwiftUI adds the split view just after that. UIKit looks again when the additional insets change. Seen on iOS 27.3.
/// This is a view and not a controller, because a second controller in the tab also keeps the content below the tab bar.
private struct TabBarInsetUpdate: UIViewRepresentable {
    func makeUIView(context: Context) -> UIView { InsetUpdatingView() }
    func updateUIView(_ view: UIView, context: Context) {}

    private final class InsetUpdatingView: UIView {
        override func didMoveToWindow() {
            super.didMoveToWindow()
            guard window != nil, let tab = splitViewController?.parent else { return }
            let insets = tab.additionalSafeAreaInsets
            tab.additionalSafeAreaInsets.top += 1
            tab.additionalSafeAreaInsets = insets
        }

        private var splitViewController: UISplitViewController? {
            sequence(first: self as UIResponder, next: \.next).lazy.compactMap { $0 as? UISplitViewController }.first
        }
    }
}

/// The list of a `DetailSplitView`. iPad fills the selected row with the tint color and makes its text white.
/// Hearts and found letters cannot be seen on blue, so the fill is gray, and the rows set the colors of their text.
struct SelectionList<Selection: Hashable, Content: View>: View {
    @Binding var selection: Selection?
    @ViewBuilder let content: Content

    var body: some View {
        List(selection: $selection) {
            content.tint(.blue)
        }
        .listStyle(.insetGrouped)
        .tint(Color(.systemGray4))
    }
}

/// What was opened from a list, and where it is at this width.
struct OpenedDetail {
    enum Root: Hashable {
        case stop(BusStop)
        case bus(ServiceSelection)
    }

    var root: Root? {
        didSet {
            path = []
            compactColumn = stop == nil ? .sidebar : .detail
        }
    }
    /// Stops opened from a route, on top of the root.
    var path: [BusStop] = []
    var isCompact = true {
        didSet { keepStopInFront() }
    }
    /// The system also sets this: to the list when the user goes back to it, but also when the user goes back from a stop of a route.
    var compactColumn = NavigationSplitViewColumn.sidebar {
        didSet { keepStopInFront() }
    }

    /// An open stop next to the list has to cover the list when the width becomes compact.
    private mutating func keepStopInFront() {
        if !isCompact, stop != nil, compactColumn != .detail { compactColumn = .detail }
    }

    var stop: BusStop? {
        get { if case .stop(let stop) = root { stop } else { nil } }
        set { root = newValue.map(Root.stop) }
    }

    private var bus: ServiceSelection? {
        if case .bus(let bus) = root { bus } else { nil }
    }

    /// The bus whose details are next to the list.
    var column: ServiceSelection? {
        get { isCompact ? nil : bus }
        set { if let newValue { root = .bus(newValue) } }
    }

    /// The bus whose details cover the list.
    var sheet: ServiceSelection? {
        get { isCompact ? bus : nil }
        // The sheet also reports that it is gone after the details have moved to their column.
        set { if sheet != nil { root = newValue.map(Root.bus) } }
    }
}
