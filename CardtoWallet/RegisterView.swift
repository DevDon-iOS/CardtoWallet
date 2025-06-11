import SwiftUI
import PassKit
import CryptoKit
import ZIPFoundation

struct RegisterView: View {
    let brandName: String
    @Environment(\.dismiss) private var dismiss
    @State private var name: String = ""
    @State private var membershipNumber: String = ""
    @State private var expirationDate: Date = Date()
    @State private var noExpiration: Bool = false
    @State private var showingShareSheet = false
    @State private var pkpassURL: URL?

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
                    generatePass()
                }) {
                    Text("Add to Apple Wallet")
                        .frame(maxWidth: .infinity)
                        .padding()
                        .background(Color.black)
                        .foregroundColor(.white)
                        .cornerRadius(8)
                }
                .disabled(name.isEmpty || membershipNumber.isEmpty || brandName.isEmpty)
            }
            .navigationBarTitle(brandName, displayMode: .inline)
            .sheet(isPresented: $showingShareSheet) {
                if let url = pkpassURL {
                    ShareSheet(activityItems: [url])
                }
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
    func generatePass() {
        print("🟢 [iOS] generatePass() 시작")
        let builder = PKPassZipBuilder()
        let data = PKPassZipBuilder.PKPassData(
            serialNumber: UUID().uuidString,
            name: name,
            balance: membershipNumber,
            organizationName: brandName,
            backgroundColor: "rgb(0, 0, 0)",
            logoText: brandName,
            brandKey: brandName.lowercased()
        )
        print("🟢 [iOS] 데이터 준비 완료: \(data)")

        builder.buildPass(with: data) { result in
            print("🟢 [iOS] builder.buildPass 시작")
            switch result {
            case .success(let pkpassURL):
                print("🟢 [iOS] buildPass 성공. 파일 경로: \(pkpassURL)")
                DispatchQueue.main.async {
                    self.pkpassURL = pkpassURL
                    do {
                        let pass = try PKPass(data: Data(contentsOf: pkpassURL))
                        if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                           let rootVC = scene.windows.first?.rootViewController,
                           let vc = PKAddPassesViewController(pass: pass) {
                            rootVC.present(vc, animated: true)
                        }
                    } catch {
                        print("[ERROR] PKPass 로드 실패: \(error)")
                    }
                }
            case .failure(let error):
                print("🔴 [iOS] buildPass 실패: \(error)")
            }
        }
    }
}

struct ShareSheet: UIViewControllerRepresentable {
    var activityItems: [Any]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}
// MARK: - Canvas Preview
#Preview {
    RegisterView(brandName: "Starbucks")
}
