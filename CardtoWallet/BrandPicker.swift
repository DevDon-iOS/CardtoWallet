//
//  BrandPicker.swift
//  CardtoWallet
//
//  Created by 이돈혁 on 12/18/26.
//

import SwiftUI

private let pickerTile = Color(uiColor: .secondarySystemGroupedBackground).opacity(0.82)

struct BrandResults: View {
    let query: String
    var scope: Department?
    let selected: String
    let choose: (String) -> Void
    private var typed: String { query.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        let results = Brand.index.suggestions(typed, scope: scope)
        let canType = !typed.isEmpty && Brand.byName[typed] == nil
        ScrollView {
            LazyVStack(spacing: 0) {
                if results.isEmpty && !canType {
                    ContentUnavailableView.search(text: typed)
                }
                ForEach(results.prefix(4)) { brand in row(brand) }
                if canType { manual }
                ForEach(results.dropFirst(4)) { brand in row(brand) }
            }
            .padding(.horizontal, 18)
            .background(pickerTile, in: RoundedRectangle(cornerRadius: 22))
            .padding(.bottom, 12)
        }
        .scrollDismissesKeyboard(.interactively)
        .id((scope?.rawValue ?? "") + typed)
    }

    private var manual: some View {
        Button {
            choose(typed)
        } label: {
            HStack(spacing: 14) {
                Image(systemName: "pencil").font(.title3).frame(width: 40, height: 40)
                    .background(Color.primary.opacity(0.06), in: Circle())
                Text("‘\(typed)’ 직접 입력").multilineTextAlignment(.leading)
                Spacer()
            }.frame(minHeight: 55).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    @ViewBuilder
    private func row(_ brand: Brand) -> some View {
        Button {
            choose(brand.name)
        } label: {
            HStack(spacing: 14) {
                Text(brand.name).multilineTextAlignment(.leading)
                Spacer()
                if selected == brand.name {
                    Image(systemName: "checkmark").font(.headline).foregroundStyle(.tint)
                } else if scope != brand.group {
                    Text(brand.group.title).font(.footnote).foregroundStyle(.secondary)
                }
            }.frame(minHeight: 55).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected == brand.name ? .isSelected : [])
        Divider().opacity(0.5)
    }
}

struct BrandField: View {
    @Binding var query: String
    let focus: FocusState<Bool>.Binding
    var scope: Department?
    let submit: (String) -> Void
    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: "magnifyingglass").foregroundStyle(.secondary).accessibilityHidden(true)
            TextField(
                "브랜드 검색 또는 직접 입력", text: $query,
                prompt: Text("브랜드 검색 또는 직접 입력").foregroundColor(Color(uiColor: .secondaryLabel))
            )
            .focused(focus)
            .textInputAutocapitalization(.never).autocorrectionDisabled()
            .submitLabel(.search)
            .onSubmit {
                let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty else { return }
                let matches = Brand.index.suggestions(trimmed, scope: scope)
                if let first = matches.first, matches.count == 1 || Brand.index.named(trimmed)?.id == first.id {
                    submit(first.name)
                } else if matches.isEmpty {
                    submit(trimmed)
                }
            }
            if !query.isEmpty {
                Button {
                    query = ""
                    focus.wrappedValue = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .foregroundStyle(.secondary)
                .accessibilityLabel("지우기")
            }
        }
        .frame(minHeight: 52).padding(.leading, 17).padding(.trailing, query.isEmpty ? 16 : 6)
        .contentShape(Capsule())
        .onTapGesture { focus.wrappedValue = true }
        .walletGlass()
    }
}

struct Departments: View {
    let selected: String
    let choose: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var type
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceMotion) private var reduced
    @State private var query = ""
    @State private var scope: Department?
    @FocusState private var focus: Bool

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: 12), count: type.isAccessibilitySize ? 1 : 2)
    }

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Text(scope?.title ?? "브랜드 선택")
                    .font(.headline).multilineTextAlignment(.center)
                    .padding(.horizontal, 52).accessibilityAddTraits(.isHeader)
                HStack {
                    if scope != nil {
                        GlassCircle(icon: "chevron.left", label: "뒤로") { show(nil) }
                    }
                    Spacer()
                    GlassCircle(icon: "xmark", label: "닫기") { dismiss() }
                }
            }.padding(.top, 22)
            BrandField(query: $query, focus: $focus, scope: scope, submit: choose)
                .padding(.top, 18).padding(.bottom, 16)
            if scope == nil && query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                grid
            } else {
                BrandResults(query: query, scope: scope, selected: selected, choose: choose)
            }
        }
        .padding(.horizontal, 20)
        .presentationDetents(type.isAccessibilitySize ? [.large] : [.height(600), .large])
        .presentationDragIndicator(.visible)
        .presentationContentInteraction(.scrolls)
        .accessibilityAction(.escape) {
            if scope != nil { show(nil) } else { dismiss() }
        }
    }

    private func show(_ department: Department?) {
        focus = false
        withAnimation(reduced ? nil : .smooth(duration: 0.26)) {
            query = ""
            scope = department
        }
    }

    private var grid: some View {
        ScrollView {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(Department.allCases) { group in
                    Button {
                        show(group)
                    } label: {
                        VStack(spacing: 10) {
                            Image(systemName: group.symbol)
                                .font(.system(size: 23))
                                .foregroundStyle(scheme == .dark ? Color.cyan : Color(red: 0.10, green: 0.48, blue: 0.57))
                                .frame(height: 28).accessibilityHidden(true)
                            Text(group.title).font(.subheadline.weight(.medium))
                                .multilineTextAlignment(.center)
                        }
                        .padding(.vertical, 12)
                        .frame(maxWidth: .infinity, minHeight: 94)
                        .background(pickerTile, in: RoundedRectangle(cornerRadius: 22))
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }.padding(.bottom, 12)
        }.scrollDismissesKeyboard(.interactively)
    }
}

private extension Department {
    var symbol: String {
        switch self {
        case .cafe: "cup.and.saucer.fill"
        case .food: "fork.knife"
        case .market: "cart.fill"
        case .shopping: "bag.fill"
        case .points: "p.circle.fill"
        case .culture: "book.closed.fill"
        case .travel: "airplane"
        case .life: "figure.run"
        }
    }
}

#Preview {
    Departments(selected: "") { _ in }
}
