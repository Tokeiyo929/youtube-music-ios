import SwiftUI

@MainActor @Observable
final class UndoWindow<Snapshot> {
    @ObservationIgnored private var expiry: Task<Void, Never>?

    var snapshot: Snapshot? {
        didSet {
            expiry?.cancel()
            expiry = nil
            guard snapshot != nil else { return }
            expiry = Task { [weak self] in
                do {
                    try await Task.sleep(for: .seconds(5))
                    try Task.checkCancellation()
                } catch { return }
                self?.snapshot = nil
            }
        }
    }
}

struct UndoBanner: View {
    let message: String
    let undo: () -> Void

    var body: some View {
        HStack(spacing: 12) {
            Text(message)
                .font(.footnote.weight(.semibold))
                .lineLimit(2)
            Spacer(minLength: 8)
            Button(action: undo) {
                Text("撤销")
                    .font(.footnote.weight(.bold))
                    .frame(minWidth: 44, minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 18)
        .background(.black.opacity(0.8), in: RoundedRectangle(cornerRadius: 18))
        .padding(.horizontal, PlayerStyle.sidePadding)
        .padding(.bottom, 12)
    }
}
