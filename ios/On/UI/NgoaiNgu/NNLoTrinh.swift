import SwiftUI

/// Lộ trình theo giai đoạn: mỗi giai đoạn là một điểm đến (cảnh pixel), bài vàng 80/20 nằm trên đường đi,
/// pet đứng ở bài đang học; bài còn lại xếp vào "Thêm khi rảnh".
struct NNLoTrinh: View {
    let model: AppModel
    let gds: [NNGiaiDoan]
    @State private var mo: Set<String>

    init(model: AppModel, gds: [NNGiaiDoan]) {
        self.model = model
        self.gds = gds
        _mo = State(initialValue: [model.nn.dangO(gds).gd?.id ?? ""])
    }

    var body: some View {
        let dang = model.nn.dangO(gds)
        VStack(spacing: Space.l) {
            ForEach(Array(gds.enumerated()), id: \.element.id) { i, g in
                NNGiaiDoanCard(model: model, so: i + 1, gd: g, dangHoc: dang.bai?.id, laHienTai: dang.gd?.id == g.id,
                               mo: mo.contains(g.id)) {
                    Haptics.select()
                    withAnimation(Motion.smooth) { mo.formSymmetricDifference([g.id]) }
                }
            }
        }
    }
}

/// Dải cảnh ngang cắt từ ảnh dọc 220×478 của Máy nhạc, canh vào vật chính.
struct NNCanh: View {
    let canh: Int
    let cao: CGFloat
    @Environment(\.colorScheme) private var scheme

    /// Hàng điểm ảnh nằm giữa dải.
    private static let tam: [Int: CGFloat] = [0: 225, 1: 175, 2: 190, 5: 165, 9: 165, 6: 140, 10: 165, 12: 115, 13: 215, 14: 235, 16: 150]

    var body: some View {
        GeometryReader { g in
            let k = g.size.width / 220
            Image(uiImage: AnhMay.noi(canh, dem: scheme == .dark))
                .interpolation(.none)
                .resizable()
                .frame(width: g.size.width, height: 478 * k)
                .offset(y: cao / 2 - (Self.tam[canh] ?? 200) * k)
        }
        .frame(height: cao)
        .clipped()
        .accessibilityHidden(true)
    }
}

struct NNGiaiDoanCard: View {
    let model: AppModel
    let so: Int
    let gd: NNGiaiDoan
    let dangHoc: String?
    let laHienTai: Bool
    let mo: Bool
    let bam: () -> Void
    @State private var moKho: Set<String> = []

    private var nn: NgoaiNguStore { model.nn }

    var body: some View {
        let tatCa = nn.baiCua(gd)
        let vang = tatCa.filter { gd.vang.contains($0.id) }
        let them = tatCa.filter { !gd.vang.contains($0.id) }
        let p = vang.isEmpty ? 0 : vang.map(nn.tienDo).reduce(0, +) / Double(vang.count)
        let qua = !vang.isEmpty && vang.allSatisfy(nn.xong)
        VStack(alignment: .leading, spacing: 0) {
            Button(action: bam) { dau(vang.count, p, qua) }
                .buttonStyle(.plain)
                .accessibilityLabel("Giai đoạn \(so), \(gd.ten), \(Int(p * 100)) phần trăm")
                .accessibilityHint(mo ? "Thu gọn" : "Mở ra")
            if mo {
                VStack(alignment: .leading, spacing: Space.l) {
                    chot
                    duong(vang)
                    thuSuc
                    if !them.isEmpty {
                        khoThem(them)
                    }
                }
                .padding(Space.l)
                .transition(.opacity)
            }
        }
        .surface()
    }

    private func dau(_ soVang: Int, _ p: Double, _ qua: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            NNCanh(canh: gd.canh, cao: mo ? 168 : 96)
                .overlay(alignment: .bottomTrailing) {
                    if laHienTai {
                        PetView(cauHinh: PetKho.shared.cauHinh)
                            .frame(width: 72, height: 80)
                            .padding(.trailing, Space.m)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: Radius.m, style: .continuous))
                .padding(Space.xs + 1)
            VStack(alignment: .leading, spacing: Space.s) {
                HStack(spacing: Space.s) {
                    Text("Giai đoạn \(so), \(gd.cap)")
                        .font(TypeScale.eyebrow).foregroundStyle(Palette.accent)
                    if qua {
                        Label { Text("Đã qua") } icon: { Ico(.seal) }
                            .font(TypeScale.eyebrow).foregroundStyle(Palette.dung)
                    }
                    Spacer(minLength: 0)
                    Ico(.chevronDown, size: 18, weight: .semibold)
                        .foregroundStyle(Ink.tertiary)
                        .rotationEffect(.degrees(mo ? 180 : 0))
                }
                Text(gd.ten).font(TypeScale.title).foregroundStyle(Palette.ink)
                Text("\(gd.noi). \(gd.mucTieu)")
                    .font(TypeScale.callout).foregroundStyle(Ink.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: Space.m) {
                    InkProgressBar(progress: p, height: 10)
                    Label { Text("\(soVang) bài") } icon: { Ico(.starFill, size: 16) }
                        .font(TypeScale.caption.weight(.semibold))
                        .foregroundStyle(Palette.vang)
                }
            }
            .multilineTextAlignment(.leading)
            .padding(.horizontal, Space.l)
            .padding(.top, Space.s)
            .padding(.bottom, Space.l)
        }
        .contentShape(Rectangle())
    }

    /// Câu chốt 80/20 của giai đoạn.
    private var chot: some View {
        HStack(alignment: .top, spacing: Space.s) {
            Ico(.starFill, size: 20).foregroundStyle(Palette.vang)
            VStack(alignment: .leading, spacing: 2) {
                Text("Chốt 80/20").font(TypeScale.calloutStrong).foregroundStyle(Palette.vang)
                Text(gd.chot).font(TypeScale.callout).foregroundStyle(Palette.ink)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(Space.m)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Palette.vang.opacity(0.14), in: RoundedRectangle(cornerRadius: Radius.m, style: .continuous))
    }

    /// Bài ngoài đường chính, gom theo nhóm (Kanji, Kho từ…), bấm mới xổ ra.
    private func khoThem(_ ds: [NNBai]) -> some View {
        let nhom = ds.reduce(into: [String]()) { if !$0.contains($1.nhom) { $0.append($1.nhom) } }
        return VStack(alignment: .leading, spacing: Space.s) {
            SectionLabel(text: "Học thêm cho đủ")
            ForEach(nhom, id: \.self) { n in
                let cua = ds.filter { $0.nhom == n }
                let mo = moKho.contains(n)
                Button {
                    Haptics.select()
                    withAnimation(Motion.smooth) { moKho.formSymmetricDifference([n]) }
                } label: {
                    HStack(spacing: Space.m) {
                        Ico(cua[0].ico, size: 24, weight: .semibold).foregroundStyle(Palette.accent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(n).font(TypeScale.headline).foregroundStyle(Palette.ink)
                            Text("\(cua.count) bài, xong \(cua.filter(nn.xong).count)")
                                .font(TypeScale.caption).foregroundStyle(Ink.secondary)
                        }
                        Spacer(minLength: 0)
                        Ico(.chevronDown, size: 18, weight: .semibold)
                            .foregroundStyle(Ink.tertiary)
                            .rotationEffect(.degrees(mo ? 180 : 0))
                    }
                    .padding(Space.m)
                    .frame(minHeight: Size.tap)
                    .background(Palette.paperDeep, in: RoundedRectangle(cornerRadius: Radius.m, style: .continuous))
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint(mo ? "Thu gọn" : "Mở ra")
                if mo { ForEach(cua) { NNBaiRow(model: model, bai: $0) } }
            }
        }
    }

    // MARK: Đường đi

    /// Độ lệch trái của ô thứ i, tạo đường uốn lượn.
    private func lech(_ i: Int) -> CGFloat { [0, 28, 52, 28][i % 4] }

    private func duong(_ ds: [NNBai]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(Array(ds.enumerated()), id: \.element.id) { i, b in
                if i > 0 {
                    // mấy viên đá lót đường giữa hai ô
                    ForEach(1..<4, id: \.self) { k in
                        let q = CGFloat(k) / 4
                        Circle()
                            .fill(nn.xong(ds[i - 1]) ? Palette.dung.opacity(0.7) : Palette.rule)
                            .frame(width: 9, height: 9)
                            .padding(.leading, lech(i - 1) * (1 - q) + lech(i) * q + 27)
                    }
                    .accessibilityHidden(true)
                }
                o(b).padding(.leading, lech(i))
            }
        }
    }

    private func o(_ b: NNBai) -> some View {
        let xong = nn.xong(b)
        let dang = b.id == dangHoc
        let nen: Color = xong ? Palette.dung : (dang ? Palette.accent : Palette.paperDeep)
        return Button {
            Haptics.tap()
            model.open(.nnBai(b.ngonNgu, b.id))
        } label: {
            HStack(spacing: Space.m) {
                Ico(xong ? .check : b.ico, size: 28, weight: .semibold)
                    .foregroundStyle(xong || dang ? Palette.onAccent : Palette.accent)
                    .frame(width: 62, height: 62)
                    .background(nen, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                VStack(alignment: .leading, spacing: 2) {
                    Text(b.ten)
                        .font(TypeScale.calloutStrong).foregroundStyle(Palette.ink)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(dang ? "Học tiếp ở đây" : "\(b.nhom), \(Int(nn.tienDo(b) * 100))%")
                        .font(TypeScale.caption)
                        .foregroundStyle(dang ? Palette.accent : Ink.secondary)
                }
                Spacer(minLength: 0)
                if dang {
                    PetView(cauHinh: PetKho.shared.cauHinh).frame(width: 46, height: 52)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(PressScaleStyle(scale: 0.97))
        .accessibilityElement(children: .combine)
    }

    /// Trạm cuối giai đoạn: 20 câu trộn từ các bài vàng.
    private var thuSuc: some View {
        Button {
            Haptics.tap()
            model.open(.nnLuyen(nn.lang, "gd:\(gd.id)"))
        } label: {
            Label { Text("Thử sức cả giai đoạn") } icon: { Ico(.flag) }
                .font(TypeScale.headline)
                .foregroundStyle(Palette.accent)
                .frame(maxWidth: .infinity)
                .frame(height: 50)
        }
        .buttonStyle(.plain)
        .kinh(.regular.tint(Palette.accent.opacity(0.14)).interactive(), in: .capsule)
    }
}

extension NNBai {
    /// Icon theo loại bài.
    var ico: IcoTen {
        switch dang {
        case "chu_cai", "kanji": return .pencil
        case "phat_am": return .speaker
        case "tu_vung": return .kienThuc
        case "hoi_thoai": return .chat
        case "nghe": return .speaker
        case "noi": return .mic
        default: return .listNumber
        }
    }
}

extension NgoaiNguStore {
    func baiCua(_ g: NNGiaiDoan) -> [NNBai] { g.bai.compactMap { bai(lang, $0) } }

    func xong(_ b: NNBai) -> Bool { tienDo(b) >= 0.8 }

    /// Bài vàng đầu tiên chưa thuộc và giai đoạn chứa nó; xong hết thì là giai đoạn cuối.
    func dangO(_ gds: [NNGiaiDoan]) -> (gd: NNGiaiDoan?, bai: NNBai?) {
        for g in gds {
            if let b = baiCua(g).first(where: { g.vang.contains($0.id) && !xong($0) }) { return (g, b) }
        }
        return (gds.last, nil)
    }
}
