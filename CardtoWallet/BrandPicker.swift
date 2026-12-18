//
//  BrandPicker.swift
//  CardtoWallet
//
//  Created by 이돈혁 on 12/18/26.
//

import SwiftUI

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
            }.padding(.horizontal, 26).padding(.bottom, 12)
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
            }.frame(minHeight: 65).contentShape(Rectangle())
        }.buttonStyle(.plain)
    }

    @ViewBuilder
    private func row(_ brand: Brand) -> some View {
        Button {
            choose(brand.name)
        } label: {
            HStack(spacing: 14) {
                BrandMark(name: brand.name, size: 40)
                Text(brand.name).font(.body.weight(.medium)).multilineTextAlignment(.leading)
                Spacer()
                if selected == brand.name {
                    Image(systemName: "checkmark").font(.headline).foregroundStyle(.tint)
                } else if scope != brand.group {
                    Text(brand.group.title).font(.footnote).foregroundStyle(.secondary)
                }
            }.frame(minHeight: 65).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected == brand.name ? .isSelected : [])
        Divider().padding(.leading, 54).opacity(0.62)
    }
}

struct BrandField: View {
    @Binding var query: String
    let focus: FocusState<Bool>.Binding
    var scope: Department?
    let submit: (String) -> Void
    var body: some View {
        HStack(spacing: 11) {
            Image(systemName: "magnifyingglass").font(.title3.weight(.medium)).accessibilityHidden(true)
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
        .frame(minHeight: 55).padding(.leading, 19).padding(.trailing, query.isEmpty ? 16 : 6)
        .contentShape(Capsule())
        .onTapGesture { focus.wrappedValue = true }
        .walletGlass()
    }
}

struct Departments: View {
    @Binding var path: [Department]
    let selected: String
    let choose: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @FocusState private var focus: Bool

    var body: some View {
        NavigationStack(path: $path) {
            VStack(spacing: 0) {
                BrandField(query: $query, focus: $focus, submit: choose)
                    .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 10)
                if !query.isEmpty || focus {
                    BrandResults(query: query, selected: selected, choose: choose)
                } else {
                    ScrollView {
                        VStack(spacing: 0) {
                            ForEach(Department.allCases) { group in
                                Button {
                                    path.append(group)
                                } label: {
                                    HStack(spacing: 14) {
                                        Text(group.title).font(.body.weight(.medium))
                                        Spacer()
                                        HStack(spacing: -7) {
                                            ForEach(Brand.index.matches("", scope: group).prefix(3)) { brand in
                                                BrandMark(name: brand.name, size: 31).clipShape(Circle())
                                                    .overlay(Circle().strokeBorder(.background, lineWidth: 1.2))
                                            }
                                        }
                                        Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                                            .foregroundStyle(.tertiary)
                                    }.frame(minHeight: 60).contentShape(Rectangle())
                                }.buttonStyle(.plain)
                                if group != Department.allCases.last { Divider().opacity(0.6) }
                            }
                        }.padding(.horizontal, 27)
                    }
                }
            }
            .navigationTitle("브랜드 선택").navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(focus || !query.isEmpty ? "검색 취소" : "닫기", systemImage: "xmark") {
                        if focus || !query.isEmpty {
                            query = ""
                            focus = false
                        } else {
                            dismiss()
                        }
                    }
                }
            }
            .navigationDestination(for: Department.self) { group in
                DepartmentBrands(scope: group, selected: selected, choose: choose)
            }
        }
        .presentationDragIndicator(.visible)
        .presentationDetents([.height(697), .large])
        .presentationContentInteraction(.scrolls)
    }
}

private struct DepartmentBrands: View {
    let scope: Department
    let selected: String
    let choose: (String) -> Void
    @State private var query = ""
    @FocusState private var focus: Bool

    var body: some View {
        VStack(spacing: 0) {
            BrandField(query: $query, focus: $focus, scope: scope, submit: choose)
                .padding(.horizontal, 20).padding(.top, 8).padding(.bottom, 10)
            BrandResults(query: query, scope: scope, selected: selected, choose: choose)
        }
        .navigationTitle(scope.title).navigationBarTitleDisplayMode(.inline)
    }
}
