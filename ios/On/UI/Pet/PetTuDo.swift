import SwiftUI

/// Tủ đồ của pet: xem thử ngay ở trên, chọn loài, lông, hoa văn, đồ đội, đồ đeo, cảnh ở dưới.
struct PetTuDo: View {
    let kho: PetKho
    @Environment(\.dismiss) private var dismiss
    @State private var ngan = Ngan.loai
    @State private var hanhDong = PetHanhDong.thuong
    @State private var tenMoi = ""

    enum Ngan: String, CaseIterable {
        case loai = "Loài", long = "Lông", hoaVan = "Hoa văn", doi = "Đội đầu", deo = "Đeo", canh = "Cảnh"
    }

    var body: some View {
        VStack(spacing: 0) {
            PetView(cauHinh: kho.cauHinh, hanhDong: hanhDong, coCanh: true, tiLe: 0.66)
                .frame(height: 290)
                .overlay(alignment: .topTrailing) {
                    Button { dismiss() } label: {
                        Text("Xong")
                            .font(TypeScale.headline)
                            .foregroundStyle(PetVe.muc)
                            .padding(.horizontal, Space.l)
                            .frame(minHeight: Size.tap)
                            .background(Color.white.opacity(0.88), in: Capsule())
                    }
                    .buttonStyle(PressScaleStyle())
                    .padding(Space.l)
                }
            HStack(spacing: Space.m) {
                TextField("Tên pet", text: $tenMoi)
                    .font(TypeScale.title)
                    .foregroundStyle(Palette.ink)
                    .submitLabel(.done)
                    .onSubmit { luuTen() }
                Text("Cấp \(kho.cap), còn \(kho.conLenCap) cá nữa")
                    .font(TypeScale.caption)
                    .foregroundStyle(Ink.secondary)
                    .fixedSize()
            }
            .padding(.horizontal, Space.l)
            .padding(.top, Space.l)
            cacNgan
            ScrollView {
                oDo
                    .padding(.horizontal, Space.l)
                    .padding(.bottom, Space.xl)
            }
        }
        .background(Palette.paper.ignoresSafeArea())
        .onAppear { tenMoi = kho.cauHinh.ten }
        .onDisappear { luuTen() }
    }

    private var cacNgan: some View {
        ScrollView(.horizontal) {
            HStack(spacing: Space.s) {
                ForEach(Ngan.allCases, id: \.self) { n in
                    Button {
                        Haptics.select()
                        ngan = n
                    } label: {
                        Text(n.rawValue)
                            .font(TypeScale.calloutStrong)
                            .foregroundStyle(n == ngan ? Palette.paper : Palette.ink)
                            .padding(.horizontal, Space.l)
                            .frame(minHeight: Size.tap)
                            .background(n == ngan ? Palette.ink : Ink.wash, in: Capsule())
                    }
                    .buttonStyle(PressScaleStyle())
                    .accessibilityAddTraits(n == ngan ? .isSelected : [])
                }
            }
            .padding(.horizontal, Space.l)
            .padding(.vertical, Space.m)
        }
        .scrollIndicators(.hidden)
    }

    @ViewBuilder
    private var oDo: some View {
        switch ngan {
        case .loai: luoi(\PetCauHinh.loai, PetCauHinh.Loai.allCases)
        case .long: luoi(\PetCauHinh.long, PetCauHinh.Long.allCases)
        case .hoaVan: luoi(\PetCauHinh.hoaVan, PetCauHinh.HoaVan.allCases)
        case .doi: luoi(\PetCauHinh.doi, PetCauHinh.Doi.allCases)
        case .deo: luoi(\PetCauHinh.deo, PetCauHinh.Deo.allCases)
        case .canh: luoi(\PetCauHinh.canh, PetCauHinh.Canh.allCases)
        }
    }

    private func luuTen() {
        let s = String(tenMoi.trimmingCharacters(in: .whitespacesAndNewlines).prefix(12))
        if s.isEmpty {
            tenMoi = kho.cauHinh.ten
        } else if s != kho.cauHinh.ten {
            kho.cauHinh.ten = s
        }
    }

    private func luoi<M: PetMon>(_ kp: WritableKeyPath<PetCauHinh, M>, _ ds: [M]) -> some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: Space.m)], spacing: Space.m) {
            ForEach(ds, id: \.self) { m in
                OMon(mon: m, thu: thu(kp, m), khoa: m.cap > kho.cap, chon: kho.cauHinh[keyPath: kp] == m,
                     laCanh: ngan == .canh) {
                    kho.cauHinh[keyPath: kp] = m
                    hanhDong = .vui(moc: Date().timeIntervalSinceReferenceDate)
                }
            }
        }
    }

    /// Cấu hình hiện tại nhưng mặc thử món `m`.
    private func thu<M: PetMon>(_ kp: WritableKeyPath<PetCauHinh, M>, _ m: M) -> PetCauHinh {
        var c = kho.cauHinh
        c[keyPath: kp] = m
        return c
    }
}

/// Một ô trong tủ: pet mặc thử món đó; chưa đủ cấp thì mờ và ghi cấp cần.
private struct OMon<M: PetMon>: View {
    let mon: M
    let thu: PetCauHinh
    let khoa: Bool
    let chon: Bool
    let laCanh: Bool
    let lay: () -> Void

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.l, style: .continuous)
        Button {
            if khoa {
                Haptics.fail()
            } else {
                Haptics.select()
                lay()
            }
        } label: {
            VStack(spacing: Space.xs) {
                PetView(cauHinh: thu, coCanh: laCanh, dong: false, tiLe: laCanh ? 0.6 : 0.95)
                    .frame(height: 92)
                    .clipShape(RoundedRectangle(cornerRadius: Radius.m, style: .continuous))
                    .opacity(khoa ? 0.35 : 1)
                Text(khoa ? "Cấp \(mon.cap)" : mon.ten)
                    .font(TypeScale.caption.weight(.semibold))
                    .foregroundStyle(khoa ? Ink.tertiary : Palette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(Space.s)
            .frame(maxWidth: .infinity)
            .background(Palette.card, in: shape)
            .overlay(shape.strokeBorder(chon ? Palette.ink : Palette.rule, lineWidth: chon ? Stroke.bold : Stroke.hairline))
        }
        .buttonStyle(PressScaleStyle(scale: 0.94))
        .accessibilityLabel(khoa ? "\(mon.ten), mở ở cấp \(mon.cap)" : mon.ten)
        .accessibilityAddTraits(chon ? .isSelected : [])
    }
}
