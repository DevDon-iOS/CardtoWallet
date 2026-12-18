//
//  WalletGlass.swift
//  CardtoWallet
//
//  Created by 이돈혁 on 12/18/26.
//

import SwiftUI

extension View {
    func walletGlass() -> some View {
        walletGlass(in: Capsule())
    }

    @ViewBuilder
    func walletGlass<S: Shape>(in shape: S) -> some View {
        if #available(iOS 26, *) {
            glassEffect(.regular.interactive(), in: shape)
        } else {
            background(.regularMaterial, in: shape)
                .overlay(shape.stroke(.secondary.opacity(0.22), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.07), radius: 6, y: 3)
        }
    }
}

struct GlassCircle: View {
    let icon: String
    let label: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .medium))
                .frame(width: 46, height: 46)
                .contentShape(Circle())
        }
        .accessibilityLabel(label)
        .buttonStyle(.plain)
        .walletGlass(in: Circle())
    }
}
