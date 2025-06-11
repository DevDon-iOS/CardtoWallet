//
//  ContentView.swift
//  CardtoWallet
//
//  Created by 이돈혁 on 2/16/25.
//

import SwiftUI

struct ContentView: View {
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 14) {
                    HStack {
                        Text("CardtoWallet")
                            .font(.title)
                            .bold()
                            .offset(x: 10, y: -38)
                            .padding(.bottom, -30)
                            .foregroundColor(Color.primary)
                        Spacer()
                    }

                    MembershipCardView(
                        name: "Custom",
                        color: Color(UIColor { traitCollection in
                            traitCollection.userInterfaceStyle == .dark ? .white : .black
                        }),
                        icon: "emart_logo"
                    )
                    MembershipCardView(name: "Starbucks", color: .init(red: 1/255, green: 113/255, blue: 67/255), icon: "starbucks_mainlogo")
                    MembershipCardView(name: "KT", color: .init(red: 33/255, green: 33/255, blue: 33/255), icon: "kt_mainlogo")
                    MembershipCardView(name: "L.Point", color: .init(red: 3/255, green: 154/255, blue: 255/255), icon: "l.point_mainlogo")
                    MembershipCardView(name: "CU", color: .init(red: 101/255, green: 45/255, blue: 141/255), icon: "cu_mainlogo")
                    MembershipCardView(name: "Emart", color: .init(red: 253/255, green: 180/255, blue: 23/255), icon: "emart_mainlogo")
                    
                }
                .padding()
                .background(Color(UIColor.systemBackground))
                .padding(.top, 0)
            }
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    NavigationLink(destination: SettingView()) {
                        Image(systemName: "gear")
                            .foregroundColor(Color.primary)
                            .offset(x: -10, y: 17)
                    }
                }
            }
        }
    }
}

struct MembershipCardView: View {
    let name: String
    let color: Color
    let icon: String

    var body: some View {
        NavigationLink(destination: RegisterView(brandName: name)) {
            RoundedRectangle(cornerRadius: 12)
                .fill(
                    LinearGradient(colors: [color.opacity(0.9), color],
                                   startPoint: .topLeading,
                                   endPoint: .bottomTrailing)
                )
                .frame(width: 340, height: 122)
                .overlay(
                    HStack(alignment: .center) {
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Image(icon)
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: 55, height: 55)
                                    .offset(x: -5, y: -4)
                                Spacer()
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            Text(name)
                                .font(.headline)
                                .bold()
                                .foregroundColor(
                                    name == "Custom"
                                        ? (Color(UIColor { $0.userInterfaceStyle == .dark ? .black : .white }))
                                        : (color == .white ? .black : .white)
                                )
                                .offset(x: 2) // Adjust this value to match the red guide alignment
                        }
                        Spacer()
                    }
                    .padding(.leading, 24) // adjust this value to tune the left alignment
                )
                .shadow(color: .black.opacity(0.1), radius: 10, x: 0, y: 4)
        }
    }
}
// MARK: - Canvas Preview
#Preview {
    ContentView()
}
