import SwiftUI

struct FieldSuggestionsList: View {
    @ObservedObject var field: AutocompleteFieldViewModel
    let onPick: (PlaceSuggestion) -> Void

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                LazyVStack(spacing: 0) {
                    if let key = field.errorKey {
                        row(icon: "exclamationmark.triangle.fill", tint: Palette.coral.color) {
                            Text(key)
                        }
                        .accessibilityIdentifier(AccessibilityID.suggestionsError)
                    } else if field.isSearching && field.suggestions.isEmpty {
                        ProgressView()
                            .tint(Palette.accent.color)
                            .accessibilityHidden(true)
                            .frame(maxWidth: .infinity)
                            .padding(16)
                    } else if field.hasSearched && field.suggestions.isEmpty {
                        row(icon: "magnifyingglass", tint: Palette.textSecondary.color) {
                            Text(L10n.searchNoResults)
                        }
                    }
                    ForEach(Array(field.suggestions.prefix(6).enumerated()), id: \.element.id) { index, suggestion in
                        if index > 0 {
                            separator
                        }
                        Button {
                            onPick(suggestion)
                        } label: {
                            suggestionRow(suggestion)
                        }
                        .buttonStyle(.plain)
                        .accessibilityIdentifier(AccessibilityID.suggestion(index))
                    }
                }
            }
        .frame(maxHeight: min(320, proxy.size.height * 0.75))
        .fixedSize(horizontal: false, vertical: true)
        .flatCard(cornerRadius: Radius.card)
        }
    }

    private var separator: some View {
        Rectangle()
            .fill(Palette.divider.color)
            .frame(height: 1)
            .padding(.leading, 56)
    }

    private func suggestionRow(_ suggestion: PlaceSuggestion) -> some View {
        HStack(spacing: 14) {
            Image(systemName: "mappin.circle.fill")
                .foregroundStyle(Palette.accent.color)
                .frame(minWidth: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: suggestion.primaryText)
                    .font(Typography.headline)
                    .foregroundStyle(Palette.textPrimary.color)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                if !suggestion.secondaryText.isEmpty {
                    Text(verbatim: suggestion.secondaryText)
                        .font(Typography.caption)
                        .foregroundStyle(Palette.textSecondary.color)
                        .lineLimit(3)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }

    private func row<Content: View>(
        icon: String,
        tint: Color = Palette.accent.color,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(spacing: 14) {
            Image(systemName: icon)
                .foregroundStyle(tint)
                .frame(minWidth: 28)
                .accessibilityHidden(true)
            content()
                .font(Typography.headline)
                .foregroundStyle(Palette.textPrimary.color)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 14)
        .contentShape(Rectangle())
    }
}

struct RouteFieldsView: View {
    enum Field: Hashable {
        case origin
        case destination
    }

    @ObservedObject var viewModel: RideViewModel
    @ObservedObject var originField: AutocompleteFieldViewModel
    @ObservedObject var destinationField: AutocompleteFieldViewModel
    @FocusState private var focus: Field?

    init(viewModel: RideViewModel) {
        self.viewModel = viewModel
        _originField = ObservedObject(wrappedValue: viewModel.originField)
        _destinationField = ObservedObject(wrappedValue: viewModel.destinationField)
    }

    var body: some View {
        VStack(spacing: 10) {
            VStack(spacing: 0) {
                originRow
                if showsCurrentLocationRow {
                    currentLocationRow
                }
                Rectangle()
                    .fill(Palette.divider.color)
                    .frame(height: 1)
                    .padding(.leading, 52)
                destinationRow
            }
            .flatCard(cornerRadius: Radius.card)
            suggestions
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .onChange(of: focus) { oldValue, newValue in
            if oldValue == .origin, newValue != .origin {
                viewModel.originEditingEnded()
            }
            if oldValue == .destination, newValue != .destination {
                viewModel.destinationEditingEnded()
            }
        }
    }

    private var showsCurrentLocationRow: Bool {
        focus == .origin || !viewModel.followsUserLocation
    }

    private var currentLocationRow: some View {
        Button {
            focus = nil
            Task { await viewModel.useCurrentLocation() }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "location.fill")
                    .foregroundStyle(Palette.accent.color)
                    .accessibilityHidden(true)
                Text(L10n.rideUseCurrentLocation)
                    .font(Typography.caption)
                    .foregroundStyle(Palette.textPrimary.color)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .padding(.leading, 56)
            .padding(.trailing, 16)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier(AccessibilityID.useCurrentLocation)
    }

    private var originRow: some View {
        HStack(spacing: 12) {
            Image(systemName: viewModel.followsUserLocation ? "location.fill" : "mappin.circle.fill")
                .foregroundStyle(Palette.accent.color)
                .frame(minWidth: 28)
                .accessibilityHidden(true)
            TextField("", text: $originField.text, prompt: Text(L10n.rideOriginPlaceholder))
                .font(Typography.headline)
                .foregroundStyle(Palette.textPrimary.color)
                .focused($focus, equals: .origin)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .onSubmit { submit(originField) }
                .accessibilityLabel(Text(L10n.rideOriginPlaceholder))
                .accessibilityIdentifier(AccessibilityID.originField)
            if focus == .origin, !originField.text.isEmpty {
                clearButton { originField.setText("") }
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 56)
    }

    private var destinationRow: some View {
        HStack(spacing: 12) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(Palette.accent.color)
                .frame(minWidth: 28)
                .accessibilityHidden(true)
            TextField("", text: $destinationField.text, prompt: Text(L10n.rideSearchPlaceholder))
                .font(Typography.headline)
                .foregroundStyle(Palette.textPrimary.color)
                .focused($focus, equals: .destination)
                .submitLabel(.search)
                .autocorrectionDisabled()
                .onSubmit { submit(destinationField) }
                .accessibilityLabel(Text(L10n.rideSearchPlaceholder))
                .accessibilityIdentifier(AccessibilityID.destinationField)
            if viewModel.isLoading {
                ProgressView()
                    .tint(Palette.accent.color)
                    .accessibilityHidden(true)
            } else if focus == .destination, !destinationField.text.isEmpty {
                clearButton { destinationField.setText("") }
            }
        }
        .padding(.horizontal, 16)
        .frame(minHeight: 56)
    }

    @ViewBuilder
    private var suggestions: some View {
        if focus == .origin, originField.showsResults {
            FieldSuggestionsList(
                field: originField,
                onPick: { suggestion in
                    focus = nil
                    Task { await originField.select(suggestion) }
                }
            )
        } else if focus == .destination, destinationField.showsResults {
            FieldSuggestionsList(
                field: destinationField,
                onPick: { suggestion in
                    focus = nil
                    Task { await destinationField.select(suggestion) }
                }
            )
        }
    }

    private func submit(_ field: AutocompleteFieldViewModel) {
        Task {
            let selected = await field.submit()
            if selected {
                focus = nil
            }
        }
    }

    private func clearButton(action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "xmark.circle.fill")
                .foregroundStyle(Palette.textSecondary.color)
                .frame(width: 44, height: 44)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(Text(L10n.searchClear))
        .accessibilityIdentifier(AccessibilityID.clearField)
    }
}

struct RouteChangeView: View {
    @ObservedObject var viewModel: RideViewModel
    @ObservedObject var routeField: AutocompleteFieldViewModel
    @FocusState private var isFocused: Bool

    init(viewModel: RideViewModel) {
        self.viewModel = viewModel
        _routeField = ObservedObject(wrappedValue: viewModel.routeField)
    }

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 12) {
                Image(systemName: "arrow.triangle.turn.up.right.diamond")
                    .foregroundStyle(Palette.accent.color)
                    .frame(minWidth: 28)
                    .accessibilityHidden(true)
                TextField("", text: $routeField.text, prompt: Text(L10n.searchRouteTitle))
                    .font(Typography.headline)
                    .foregroundStyle(Palette.textPrimary.color)
                    .focused($isFocused)
                    .submitLabel(.search)
                    .autocorrectionDisabled()
                    .onSubmit {
                        Task { await routeField.submit() }
                    }
                    .accessibilityLabel(Text(L10n.searchRouteTitle))
                    .accessibilityIdentifier(AccessibilityID.routeField)
                if viewModel.isLoading {
                    ProgressView()
                        .tint(Palette.accent.color)
                }
                Button {
                    isFocused = false
                    viewModel.cancelRouteChange()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .foregroundStyle(Palette.textSecondary.color)
                        .frame(width: 44, height: 44)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(L10n.searchClose))
                .accessibilityIdentifier(AccessibilityID.routeClose)
            }
            .padding(.horizontal, 16)
            .frame(minHeight: 56)
            .flatCard(cornerRadius: Radius.card)
            if routeField.showsResults {
                FieldSuggestionsList(
                    field: routeField,
                    onPick: { suggestion in
                        isFocused = false
                        Task { await routeField.select(suggestion) }
                    }
                )
            }
        }
        .padding(.horizontal, 20)
        .padding(.top, 10)
        .padding(.bottom, 6)
        .onAppear { isFocused = true }
    }
}
