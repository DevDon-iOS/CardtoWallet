import SwiftUI
import PassKit

struct WalletAction: View {
    @Binding var card: MembershipForm
    @Binding var issuing: Bool
    @Environment(\.colorScheme) private var scheme
    @State private var failure: String?
    @State private var passSheet: PassPresentation?

    var body: some View {
        let request = card.request()
        let disabledOpacity = scheme == .dark ? 0.82 : 0.51
        AddPassToWalletButton { issuing = true }
            .addPassToWalletButtonStyle(scheme == .dark ? .blackOutline : .black)
            .frame(maxWidth: .infinity).frame(height: 55)
            .disabled(request == nil || issuing || passSheet != nil)
            .opacity(issuing ? 0 : request == nil ? disabledOpacity : 1)
            .overlay {
                if issuing {
                    ProgressView().accessibilityLabel("패스 발급 중")
                }
            }
            .accessibilityIdentifier("wallet.add")
            .sheet(item: $passSheet) { sheet in
                WalletSheet(controller: sheet.controller) { passSheet = nil }
                    .onDisappear {
                        if PKPassLibrary().containsPass(sheet.pass) { card = MembershipForm() }
                    }
            }
            .task(id: issuing) {
                guard issuing else { return }
                defer { issuing = false }
                guard let request else { return }
                do {
                    let pass = try await PassSigningService.issue(request)
                    try Task.checkCancellation()
                    guard pass.passTypeIdentifier == "pass.com.codling.cardtowallet",
                          PKAddPassesViewController.canAddPasses(),
                          let controller = PKAddPassesViewController(pass: pass) else {
                        failure = "이 기기에서 Apple 지갑에 패스를 추가할 수 없습니다."
                        return
                    }
                    passSheet = PassPresentation(pass: pass, controller: controller)
                } catch {
                    guard !Task.isCancelled else { return }
                    switch error {
                    case let problem as PassSigningService.Failure: failure = problem.errorDescription
                    case is URLError: failure = "네트워크 연결을 확인하고 다시 시도해 주세요."
                    default: failure = "패스를 확인할 수 없습니다. 다시 시도해 주세요."
                    }
                }
            }
            .alert("패스를 추가할 수 없습니다.", isPresented: Binding(
                get: { failure != nil }, set: { if !$0 { failure = nil } }
            )) {
                Button("확인", role: .cancel) {}
            } message: {
                Text(failure ?? "")
            }
    }
}

private struct PassPresentation: Identifiable {
    let id = UUID()
    let pass: PKPass
    let controller: PKAddPassesViewController
}

private struct WalletSheet: UIViewControllerRepresentable {
    let controller: PKAddPassesViewController
    let finish: () -> Void

    final class Coordinator: NSObject, PKAddPassesViewControllerDelegate {
        let finish: () -> Void

        init(finish: @escaping () -> Void) {
            self.finish = finish
        }

        func addPassesViewControllerDidFinish(_ controller: PKAddPassesViewController) {
            finish()
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(finish: finish) }

    func makeUIViewController(context: Context) -> PKAddPassesViewController {
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: PKAddPassesViewController, context: Context) {}
}

#Preview {
    WalletAction(card: .constant(MembershipForm()), issuing: .constant(false))
}
