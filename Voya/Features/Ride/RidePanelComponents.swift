import SwiftUI

struct ArrivalTile: View {
    @ObservedObject var viewModel: RideViewModel
    let identifier: String
    let showsBorder: Bool

    init(viewModel: RideViewModel, identifier: String, showsBorder: Bool = true) {
        self.viewModel = viewModel
        self.identifier = identifier
        self.showsBorder = showsBorder
    }

    var body: some View {
        TimelineView(.periodic(from: .now, by: 15)) { context in
            StatTile(
                title: .rideArrivalTime,
                value: viewModel.estimatedArrival(from: context.date).map { Formatters.time($0) } ?? "--",
                identifier: identifier,
                showsBorder: showsBorder
            )
        }
    }
}
