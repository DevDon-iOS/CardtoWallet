//
//  Brand.swift
//  CardtoWallet
//
//  Created by 이돈혁 on 12/18/26.
//

import SwiftUI

struct BrandMark: View {
    let name: String
    let size: CGFloat
    private static let cache = NSCache<NSString, UIImage>()

    private var icon: UIImage? {
        guard let brand = Brand.byName[name] ?? Brand.index.named(name) else { return nil }
        let key = brand.id as NSString
        if let image = Self.cache.object(forKey: key) { return image }
        guard let url = Bundle.main.url(
            forResource: brand.id, withExtension: "png", subdirectory: "BrandLogos.bundle"
        ), let image = UIImage(contentsOfFile: url.path) else { return nil }
        Self.cache.setObject(image, forKey: key)
        return image
    }

    var body: some View {
        let border = RoundedRectangle(cornerRadius: size * 0.235, style: .continuous)
        Group {
            if let icon {
                Image(uiImage: icon).resizable().scaledToFit()
            } else {
                Text(String(name.prefix(1)).uppercased())
                    .font(.system(size: size * 0.48, weight: .semibold, design: .rounded))
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .foregroundStyle(Color(red: 0.19, green: 0.28, blue: 0.38))
                    .frame(width: size, height: size).background(Color(red: 0.88, green: 0.91, blue: 0.96))
            }
        }.frame(width: size, height: size)
            .clipShape(border)
            .overlay(border.strokeBorder(Color.black.opacity(0.06), lineWidth: 0.6))
            .shadow(color: .black.opacity(0.06), radius: size * 0.08, y: size * 0.035)
            .accessibilityHidden(true)
    }
}

struct Logos: View {
    var body: some View {
        HStack(spacing: -9) {
            ForEach(["스타벅스", "맥도날드", "파리바게뜨"], id: \.self) { brand in
                BrandMark(name: brand, size: 31).clipShape(Circle())
                    .overlay(Circle().stroke(.white.opacity(0.55), lineWidth: 1.2))
            }
        }
    }
}

struct CollectiveMark: View {
    var body: some View {
        HStack(spacing: -19) {
            mark("파리바게뜨", size: 71)
            mark("스타벅스", size: 93).zIndex(1)
            mark("맥도날드", size: 71)
        }.accessibilityHidden(true)
    }

    private func mark(_ name: String, size: CGFloat) -> some View {
        BrandMark(name: name, size: size).clipShape(Circle())
            .overlay(Circle().strokeBorder(.white.opacity(0.89), lineWidth: 2.0))
            .shadow(color: .black.opacity(0.12), radius: 9, y: 5)
    }
}
