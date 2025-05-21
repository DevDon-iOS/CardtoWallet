//
//  SettingView.swift
//  CardtoWallet
//
//  Created by 이돈혁 on 5/21/25.
//



import SwiftUI

struct SettingView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var userName: String = ""
    @State private var autoApplyUserName: Bool = true
    @State private var autoDarkMode: Bool = true

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("사용자 정보")) {
                    TextField("사용자명", text: $userName)
                    Toggle("사용자명 자동 적용", isOn: $autoApplyUserName)
                }

                Section(header: Text("화면 설정")) {
                    Toggle("다크모드 자동 적용", isOn: $autoDarkMode)
                }
            }
            .navigationBarTitle("설정", displayMode: .inline)
            .toolbar {
                ToolbarItem(placement: .navigationBarLeading) {
                    Button(action: {
                        dismiss()
                    }) {
                        Image(systemName: "chevron.left")
                    }
                }
            }
        }
    }
}

struct SettingView_Previews: PreviewProvider {
    static var previews: some View {
        SettingView()
    }
}
