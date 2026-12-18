//
//  ContentView.swift
//  CardtoWallet
//
//  Created by 이돈혁 on 2/16/25.
//

import SwiftUI

struct ContentView: View {
    @Environment(\.colorScheme) private var scheme
    @State private var issuing = false
    @State private var expirySelection = Date()
    private var searchVisible: Bool { editing || brandedFocus }
    @State private var card = MembershipForm()
    @State private var editing = false
    @State private var date = false
    @State private var scan = false
    @State private var scanBrands = false
    @State private var query = ""
    @State private var browse = false
    @State private var route: [Department] = []
    @FocusState private var brandedFocus: Bool
    @FocusState private var focus: Entry?
    @Environment(\.accessibilityReduceMotion) private var reduced
    @Environment(\.dynamicTypeSize) private var type
    private enum Entry { case number, name }
    private var movement: Animation? { reduced ? nil : .smooth(duration: 0.36) }

    private var contentTransition: AnyTransition {
        if reduced { return .identity }
        return .asymmetric(
            insertion: .opacity.combined(with: .scale(scale: 0.986, anchor: .top))
                .animation(.easeOut(duration: 0.20).delay(0.13)),
            removal: .opacity.animation(.easeOut(duration: 0.13)))
    }

    private var color: Color {
        switch card.company {
        case "스타벅스": Color(red: 0.36, green: 0.86, blue: 0.70)
        case "파리바게뜨", "이케아": Color(red: 0.38, green: 0.62, blue: 1)
        case "맥도날드", "메가MGC커피": Color(red: 1, green: 0.75, blue: 0.25)
        case "CGV", "유니클로": Color(red: 1, green: 0.47, blue: 0.4)
        case "":
            Color(red: 0.44, green: 0.68, blue: 1)
        default: Color(red: 0.58, green: 0.55, blue: 0.94)
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("멤버십 추가").font(.largeTitle.bold()).tracking(-1.3)
                Spacer()
                if !searchVisible {
                    Button {
                        focus = nil
                        scan = true
                    } label: {
                        Image(systemName: "barcode.viewfinder").font(.system(size: 23, weight: .medium))
                            .frame(width: 48, height: 48)
                    }.buttonStyle(.plain).accessibilityLabel("바코드 스캔")
                        .walletGlass(in: Circle())
                }
            }.frame(minHeight: 48).padding(.horizontal, 24).padding(.top, 15)
            if searchVisible {
                VStack(spacing: 0) {
                    searchBox.padding(.top, 22).padding(.bottom, 12)
                    BrandResults(query: query, selected: card.company, choose: choose)
                }.transition(contentTransition)
            } else {
                VStack(spacing: 0) {
                    ScrollView {
                        VStack(spacing: 0) {
                            brandHeader
                            memberFields.padding(.top, 43)
                            if let message = card.validationMessage {
                                Text(message).font(.footnote).foregroundStyle(.red)
                                    .frame(maxWidth: .infinity, alignment: .leading)
                                    .padding(.horizontal, 32).padding(.top, 10)
                            }
                            if let policy = URL(string: "https://github.com/DevDon-iOS/CardtoWallet/blob/main/PRIVACY.md") {
                                Link("개인정보 처리방침", destination: policy)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                    .frame(minHeight: 44)
                                    .accessibilityIdentifier("privacy.policy")
                            }
                        }.padding(.bottom, 16)
                    }.scrollDismissesKeyboard(.interactively).scrollIndicators(.hidden)
                    if focus == nil {
                        WalletAction(card: $card, issuing: $issuing)
                            .frame(maxWidth: 510).padding(.horizontal, 24)
                            .padding(.bottom, 20).padding(.top, 12)
                            .transition(reduced ? .identity : .opacity)
                    }
                }.transition(contentTransition)
            }
        }
        .frame(maxWidth: 580).frame(maxWidth: .infinity)
        .disabled(issuing)
        .animation(reduced ? nil : .easeOut(duration: 0.18), value: focus == nil)
        .animation(movement, value: searchVisible)
        .animation(movement, value: card.company)
        .background {
            ZStack {
                Color(uiColor: .systemGroupedBackground)
                LinearGradient(
                    colors: [color.opacity(0.25), color.opacity(0.10), .clear, .clear],
                    startPoint: .topLeading, endPoint: UnitPoint(x: 0.82, y: 0.89))
                RadialGradient(
                    colors: [
                        .white.opacity(scheme == .dark ? 0.06 : 0.93),
                        .white.opacity(scheme == .dark ? 0.01 : 0.10), .clear,
                    ],
                    center: UnitPoint(x: 0.68, y: 0.26), startRadius: 42, endRadius: 290)
            }.animation(movement, value: color).ignoresSafeArea()
        }
        .sheet(isPresented: $browse) {
            Departments(path: $route, selected: card.company, choose: choose)
        }
        .fullScreenCover(isPresented: $scan) {
            BarcodeScannerView(
                company: card.company,
                selectingBrand: scanBrands,
                selectBrand: {
                    route = []
                    scanBrands = true
                }
            ) { result in
                if let result { card.number = result }
                scan = false
            }
            .sheet(isPresented: $scanBrands) {
                Departments(path: $route, selected: card.company, choose: choose)
                    .preferredColorScheme(scheme)
            }
        }
        .sheet(isPresented: $date) {
            NavigationStack {
                ScrollView {
                    DatePicker(
                        "만료일", selection: $expirySelection,
                        in: Calendar.current.startOfDay(for: Date())..., displayedComponents: .date
                    )
                    .datePickerStyle(.graphical)
                    Button("만료일 없음") {
                        card.expiration = nil
                        date = false
                    }.frame(minHeight: 44)
                }
                .padding(.horizontal, 20)
                .navigationTitle("만료일")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("완료") {
                            card.expiration = expirySelection
                            date = false
                        }
                    }
                }
            }
            .presentationDetents([.height(520), .large])
            .presentationDragIndicator(.visible)
        }
    }

    @ViewBuilder private var brandHeader: some View {
        if card.company.isEmpty {
            Button {
                openGroups()
            } label: {
                CollectiveMark().frame(height: 120)
            }.buttonStyle(.plain).accessibilityLabel("업종별 브랜드 선택").padding(.top, 42)
            HStack(spacing: 12) {
                Button {
                    openGroups()
                } label: {
                    HStack(spacing: 9) {
                        Text("업종별로 찾기").font(.headline)
                        Image(systemName: "chevron.down").font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }.padding(.horizontal, 20).frame(minHeight: 52)
                }.buttonStyle(.plain).walletGlass()
                GlassCircle(
                    icon: "magnifyingglass", label: "브랜드 검색 또는 직접 입력", action: startSearch)
            }.padding(.top, 20)
        } else {
            Button {
                openGroups()
            } label: {
                VStack(spacing: 20) {
                    BrandMark(name: card.company, size: 96).clipShape(Circle())
                        .id(card.company)
                        .transition(reduced ? .identity : .opacity.combined(with: .scale(scale: 0.92)))
                        .shadow(color: .black.opacity(0.08), radius: 12, y: 5).frame(height: 120)
                    HStack(spacing: 10) {
                        Text(card.company).font(.headline).lineLimit(2)
                        Image(systemName: "chevron.down").font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                    }.padding(.horizontal, 19).frame(minHeight: 52).walletGlass()
                }.contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityHint("브랜드 변경")
                .padding(.horizontal, 20).padding(.top, 42)
        }
    }

    private var searchBox: some View {
        HStack(spacing: 10) {
            BrandField(query: $query, focus: $brandedFocus, submit: choose)
            GlassCircle(icon: "xmark", label: "취소") { endSearch() }
        }.padding(.horizontal, 20)
            .onAppear { brandedFocus = true }
    }

    private func startSearch() {
        focus = nil
        query = ""
        withAnimation(movement) { editing = true }
    }

    private func endSearch() {
        brandedFocus = false
        editing = false
    }

    private func openGroups() {
        focus = nil
        route = []
        browse = true
    }

    private func choose(_ name: String) {
        card.company = name
        browse = false
        scanBrands = false
        endSearch()
    }

    private var memberFields: some View {
        VStack(spacing: 0) {
            field("회원 번호", .number, value: $card.number)
            Divider()
            field("이름", .name, value: $card.name)
            Divider()
            Button {
                focus = nil
                expirySelection = max(card.expiration ?? .now, Calendar.current.startOfDay(for: .now))
                date = true
            } label: {
                HStack(spacing: 8) {
                    Text("만료일")
                    Spacer()
                    if let expiry = card.expiration {
                        Text(expiry, format: .dateTime.year().month().day())
                    } else {
                        Text("없음").foregroundStyle(.secondary)
                    }
                    Image(systemName: "chevron.right").font(.footnote.weight(.semibold))
                        .foregroundStyle(.tertiary)
                }.frame(minHeight: 64).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("member.expiry")
        }.padding(.horizontal, 20)
            .background(
                Color(uiColor: .secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 27, style: .continuous)
            )
            .padding(.horizontal, 20)
    }

    private func field(_ title: String, _ entry: Entry, value: Binding<String>) -> some View {
        let layout =
            type.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(spacing: 10))
        return layout {
            if !value.wrappedValue.isEmpty || focus == entry {
                Text(title).frame(minWidth: 72, alignment: .leading).accessibilityHidden(true)
            }
            HStack(spacing: 5) {
                TextField(
                    title,
                    text: Binding(
                        get: {
                            entry == .number && focus != .number
                                ? card.formattedNumber : value.wrappedValue
                        }, set: { value.wrappedValue = $0 }),
                    prompt: Text(focus == entry ? "" : title).foregroundColor(Color(uiColor: .secondaryLabel))
                )
                .frame(minHeight: 44).labelsHidden().multilineTextAlignment(.leading).focused(
                    $focus, equals: entry
                )
                .accessibilityIdentifier(entry == .number ? "member.number" : "member.name")
                .autocorrectionDisabled().keyboardType(entry == .number ? .asciiCapable : .default)
                .textInputAutocapitalization(entry == .number ? .never : .words)
                .submitLabel(entry == .number ? .next : .done)
                .onSubmit { focus = entry == .number ? .name : nil }
            }
        }.frame(minHeight: 64).contentShape(Rectangle()).onTapGesture { focus = entry }
    }
}

#Preview {
    ContentView()
}
