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
    @State private var card = MembershipForm()
    @State private var date = false
    @State private var scan = false
    @State private var scanBrands = false
    @State private var browse = false
    @ScaledMetric(relativeTo: .largeTitle) private var brandSize: CGFloat = 40
    @FocusState private var focus: Entry?
    @Environment(\.accessibilityReduceMotion) private var reduced
    private enum Entry { case number, name }
    private var movement: Animation? { reduced ? nil : .smooth(duration: 0.36) }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("멤버십 추가").font(.largeTitle.bold()).tracking(-1.3)
                Spacer()
                Button {
                    focus = nil
                    scan = true
                } label: {
                    Image(systemName: "barcode.viewfinder").font(.system(size: 23, weight: .medium))
                        .frame(width: 48, height: 48)
                }.buttonStyle(.plain).accessibilityLabel("바코드 스캔")
                    .walletGlass(in: Circle())
            }.frame(minHeight: 48).padding(.horizontal, 24).padding(.top, 15)

            ScrollView {
                VStack(spacing: 0) {
                    brandHeader
                    memberFields.padding(.top, 42)
                    if let message = card.validationMessage {
                        Text(message).font(.footnote).foregroundStyle(.red)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 10)
                    }
                    if let policy = URL(string: "https://github.com/DevDon-iOS/CardtoWallet/blob/main/PRIVACY.md") {
                        Link("개인정보 처리방침", destination: policy)
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                            .frame(minHeight: 46)
                            .accessibilityIdentifier("privacy.policy")
                    }
                }.padding(.horizontal, 24).padding(.bottom, 16)
            }.scrollDismissesKeyboard(.interactively).scrollIndicators(.hidden)

            if focus == nil {
                WalletAction(card: $card, issuing: $issuing)
                    .frame(maxWidth: 510).padding(.horizontal, 24)
                    .padding(.bottom, 20).padding(.top, 12)
                    .transition(reduced ? .identity : .opacity)
            }
        }
        .frame(maxWidth: 580).frame(maxWidth: .infinity)
        .disabled(issuing)
        .animation(reduced ? nil : .easeOut(duration: 0.18), value: focus == nil)
        .background {
            LinearGradient(
                colors: [
                    scheme == .dark ? Color(red: 0.09, green: 0.16, blue: 0.26) : Color(red: 0.81, green: 0.89, blue: 1),
                    Color(uiColor: .systemGroupedBackground),
                ],
                startPoint: .topLeading, endPoint: UnitPoint(x: 0.35, y: 0.58)
            )
            .overlay {
                RadialGradient(
                    colors: [.white.opacity(scheme == .dark ? 0.06 : 0.75), .clear],
                    center: .topTrailing, startRadius: 0, endRadius: 355)
            }
            .ignoresSafeArea()
        }
        .sheet(isPresented: $browse) {
            Departments(selected: card.company, choose: choose)
        }
        .fullScreenCover(isPresented: $scan) {
            BarcodeScannerView(
                company: card.company,
                selectingBrand: scanBrands,
                selectBrand: { scanBrands = true }
            ) { result in
                if let result { card.number = result }
                scan = false
            }
            .sheet(isPresented: $scanBrands) {
                Departments(selected: card.company, choose: choose)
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

    private var brandHeader: some View {
        VStack(spacing: 24) {
            Group {
                if card.company.isEmpty {
                    MembershipBarcode()
                } else {
                    Text(card.company)
                        .font(.system(size: brandSize, weight: .bold)).tracking(-1.4)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                        .id(card.company)
                }
            }
            .frame(minHeight: 76)
            .transition(reduced ? .identity : .opacity.combined(with: .scale(scale: 0.96)))

            Button {
                focus = nil
                browse = true
            } label: {
                Label(
                    card.company.isEmpty ? "브랜드 선택" : "브랜드 변경",
                    systemImage: card.company.isEmpty ? "magnifyingglass" : "arrow.triangle.2.circlepath"
                )
                .font(.body.weight(.semibold))
                .padding(.horizontal, 21).padding(.vertical, 8).frame(minHeight: 50)
                .contentShape(Capsule())
            }.buttonStyle(.plain).walletGlass()
        }
        .padding(.top, 46)
        .animation(movement, value: card.company)
    }

    private func choose(_ name: String) {
        card.company = name
        browse = false
        scanBrands = false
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
                }.frame(minHeight: 65).contentShape(Rectangle())
            }.buttonStyle(.plain).accessibilityIdentifier("member.expiry")
        }.padding(.horizontal, 20)
            .background(
                Color(uiColor: .secondarySystemGroupedBackground),
                in: RoundedRectangle(cornerRadius: 26, style: .continuous)
            )
    }

    private func field(_ title: String, _ entry: Entry, value: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            if !value.wrappedValue.isEmpty || focus == entry {
                Text(title).font(.caption).foregroundStyle(.secondary).accessibilityHidden(true)
            }
            TextField(
                title,
                text: Binding(
                    get: {
                        entry == .number && focus != .number
                            ? card.formattedNumber : value.wrappedValue
                    }, set: { value.wrappedValue = $0 }),
                prompt: Text(focus == entry ? "" : title).foregroundColor(Color(uiColor: .secondaryLabel))
            )
            .multilineTextAlignment(.leading).focused(
                $focus, equals: entry
            )
            .accessibilityIdentifier(entry == .number ? "member.number" : "member.name")
            .autocorrectionDisabled().keyboardType(entry == .number ? .asciiCapable : .default)
            .textInputAutocapitalization(entry == .number ? .never : .words)
            .submitLabel(entry == .number ? .next : .done)
            .onSubmit { focus = entry == .number ? .name : nil }
        }
        .padding(.vertical, 8)
        .frame(minHeight: 65).contentShape(Rectangle()).onTapGesture { focus = entry }
    }
}

#Preview {
    ContentView()
}
