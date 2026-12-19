//
//  Brand.swift
//  CardtoWallet
//
//  Created by 이돈혁 on 12/18/26.
//

import SwiftUI

struct MembershipBarcode: View {
    @Environment(\.colorScheme) private var scheme

    // Alternating bars and gaps follow the app icon.
    private let widths: [CGFloat] = [94, 66, 37, 38, 90, 80, 54, 54, 140, 68, 30, 46, 47, 74, 106]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(widths.indices, id: \.self) { index in
                RoundedRectangle(cornerRadius: 2.4)
                    .frame(width: widths[index] * 0.118)
                    .opacity(index.isMultiple(of: 2) ? 1 : 0)
            }
        }
        .foregroundStyle(scheme == .dark ? Color(red: 0.81, green: 0.89, blue: 1) : Color(red: 0.12, green: 0.20, blue: 0.34))
        .frame(height: 62)
        .accessibilityHidden(true)
    }
}
