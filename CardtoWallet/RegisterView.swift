import SwiftUI
import PassKit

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
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: {
                        dismiss()
                    }) {
                        Image(systemName: "chevron.left")
                    }
                }
                ToolbarItem(placement: .principal) {
                    Text(brandName)
                        .font(.headline)
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
    }
    func generatePass() {
        print("[DEBUG] generatePass() called")
        guard let url = URL(string: "https://cardtowallet-server.onrender.com/generate-pass") else { return }
        print("[DEBUG] URL 생성 성공: \(url)")

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")

        let dateFormatter = ISO8601DateFormatter()
        let expirationDateStr = noExpiration ? nil : dateFormatter.string(from: expirationDate)

        let body: [String: Any?] = [
            "name": name,
            "membership_number": membershipNumber,
            "brand_name": brandName,
            "expiration_date": expirationDateStr
        ]

        request.httpBody = try? JSONSerialization.data(withJSONObject: body)
        print("[DEBUG] Request Body: \(body)")

        URLSession.shared.dataTask(with: request) { data, response, error in
            if let error = error {
                print("[ERROR] URLSession error: \(error.localizedDescription)")
            }
            if let httpResponse = response as? HTTPURLResponse {
                print("[DEBUG] HTTP Status: \(httpResponse.statusCode)")
            }
            guard let data = data else { return }

            DispatchQueue.main.async {
                print("[DEBUG] Received data size: \(data.count) bytes")
                if !data.isEmpty {
                    print("[DEBUG] Pass data received, presenting wallet UI")
                    let fileURL = FileManager.default.temporaryDirectory.appendingPathComponent("membership.pkpass")
                    do {
                        try data.write(to: fileURL)
                        self.pkpassURL = fileURL

                        let passData = try Data(contentsOf: fileURL)
                        let pass = try PKPass(data: passData)
                        if let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
                           let rootVC = scene.windows.first?.rootViewController {
                            let vc = PKAddPassesViewController(pass: pass)
                            rootVC.present(vc!, animated: true)
                        }
                    } catch {
                        print("[ERROR] Failed to write or present .pkpass: \(error)")
                    }
                } else {
                    print("[DEBUG] Received empty data, not showing sheet")
                }
            }
        }.resume()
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
