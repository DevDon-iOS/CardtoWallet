import SwiftUI
import PassKit

struct RegisterView: View {
    let brandName: String
    @Environment(\.dismiss) private var dismiss
    @State private var name: String = ""
    @State private var membershipNumber: String = ""
    @State private var expirationDate: Date = Date()
    @State private var noExpiration: Bool = false
    @State private var issuing = false
    @State private var failed = false
    @State private var passSheet: PassPresentation?

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Member Information")) {
                    TextField("사용자명", text: $name)
                    TextField("멤버십 번호", text: $membershipNumber)
                    Toggle("만료일 없음", isOn: $noExpiration)
                    if !noExpiration {
                        DatePicker("만료일", selection: $expirationDate, displayedComponents: [.date])
                    }
                }
                Button(action: {
                    issuing = true
                }) {
                    Text("Add to Apple Wallet")
                        .opacity(issuing ? 0 : 1)
                        .overlay { if issuing { ProgressView().tint(.white) } }
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.black)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                }
                .disabled(issuing || name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                          membershipNumber.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty || brandName.isEmpty)
            }
            .navigationBarTitle(brandName, displayMode: .inline)
            .sheet(item: $passSheet) { sheet in
                WalletSheet(controller: sheet.controller) {
                    passSheet = nil
                    if PKPassLibrary().containsPass(sheet.pass) { dismiss() }
                }
            }
            .task(id: issuing) {
                guard issuing else { return }
                defer { issuing = false }
                do {
                    let expiration = Calendar.current.dateInterval(of: .day, for: expirationDate)?.end
                    let data = try await PassSigningService.issue(.init(
                        brand: brandName, name: name, membershipNumber: membershipNumber,
                        expirationDate: noExpiration ? nil : expiration
                    ))
                    try Task.checkCancellation()
                    let pass = try PKPass(data: data)
                    guard pass.passTypeIdentifier == "pass.com.codling.cardtowallet",
                          PKAddPassesViewController.canAddPasses(),
                          let controller = PKAddPassesViewController(pass: pass) else {
                        failed = true
                        return
                    }
                    passSheet = PassPresentation(pass: pass, controller: controller)
                } catch {
                    if !Task.isCancelled { failed = true }
                }
            }
            .alert("패스를 추가할 수 없습니다.", isPresented: $failed) {
                Button("확인", role: .cancel) {}
            }
            .toolbar {
                ToolbarItem(placement: .principal) {
                    Text(brandName)
                        .font(.headline)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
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

// MARK: - Canvas Preview
#Preview {
    RegisterView(brandName: "Starbucks")
}
