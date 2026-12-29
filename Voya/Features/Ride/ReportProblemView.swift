import SwiftUI

struct ProblemIssueRow: View {
    let issue: ProblemIssue
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Text(issue.title)
                        .font(Typography.headline)
                        .foregroundStyle(Palette.textPrimary.color)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(issue.detail)
                        .font(Typography.caption)
                        .foregroundStyle(Palette.textSecondary.color)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 8)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(Palette.textSecondary.color)
                    .accessibilityHidden(true)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .flatCard(cornerRadius: Radius.tile)
        }
        .buttonStyle(PressFeedbackButtonStyle())
        .accessibilityIdentifier(AccessibilityID.problemIssue(issue))
    }
}

struct ReportProblemView: View {
    let onSelect: (ProblemIssue) -> Void
    let onClose: () -> Void

    var body: some View {
        FittedSheet {
            VStack(alignment: .leading, spacing: 22) {
                HStack(alignment: .top) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(L10n.problemSheetTitle)
                            .font(Typography.largeTitle)
                            .foregroundStyle(Palette.textPrimary.color)
                            .fixedSize(horizontal: false, vertical: true)
                        Text(L10n.problemSheetSubtitle)
                            .font(Typography.body)
                            .foregroundStyle(Palette.textSecondary.color)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    Spacer(minLength: 12)
                    CircleCloseButton(identifier: AccessibilityID.problemClose, action: onClose)
                }
                ForEach(ProblemCategory.allCases) { category in
                    VStack(alignment: .leading, spacing: 10) {
                        Text(category.title)
                            .font(Typography.caption)
                            .foregroundStyle(Palette.textSecondary.color)
                            .fixedSize(horizontal: false, vertical: true)
                        VStack(spacing: 8) {
                            ForEach(category.issues) { issue in
                                ProblemIssueRow(issue: issue) {
                                    onSelect(issue)
                                }
                            }
                        }
                    }
                }
            }
            .padding(20)
        }
        .screenEntrance()
    }
}
