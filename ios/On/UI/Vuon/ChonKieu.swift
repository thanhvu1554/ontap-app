import SwiftUI

/// Hai ô chọn giao diện trong Cài đặt, mỗi ô là một hình thu nhỏ.
struct ChonKieu: View {
    let settings: AppSettings

    var body: some View {
        HStack(alignment: .top, spacing: Space.m) {
            ForEach(KieuGiaoDien.allCases) { k in nut(k) }
        }
    }

    private func nut(_ k: KieuGiaoDien) -> some View {
        let on = settings.kieu == k.rawValue
        return Button {
            guard !on else { return }
            Haptics.ok()
            settings.kieu = k.rawValue
        } label: {
            VStack(spacing: Space.s) {
                hinh(k)
                    .frame(maxWidth: .infinity)
                    .frame(height: 130)
                    .clipShape(KhungPixel(p: 4))
                    .overlay(KhungPixel(p: 4).stroke(on ? Palette.accent : Palette.rule, lineWidth: on ? 4 : 2))
                HStack(spacing: 4) {
                    if on { Ico(.check, size: 15, weight: .bold).foregroundStyle(Palette.accent) }
                    Text(k.ten).font(TypeScale.calloutStrong).foregroundStyle(Palette.ink)
                }
                Text(k.moTa)
                    .font(TypeScale.caption)
                    .foregroundStyle(Ink.secondary)
                    .multilineTextAlignment(.center)
            }
        }
        .buttonStyle(PressScaleStyle(scale: 0.96))
        .accessibilityLabel("Giao diện \(k.ten)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    @ViewBuilder
    private func hinh(_ k: KieuGiaoDien) -> some View {
        switch k {
        case .gon:
            VStack(spacing: 8) {
                HStack(spacing: 5) {
                    ForEach(0..<4, id: \.self) { i in
                        SwiftUI.Capsule().fill(i == 0 ? Color(hex: 0x4B3BC9) : Color(hex: 0xDDE0E9)).frame(height: 14)
                    }
                }
                SwiftUI.RoundedRectangle(cornerRadius: 10).fill(Color.white).frame(height: 40)
                SwiftUI.RoundedRectangle(cornerRadius: 10).fill(Color.white)
            }
            .padding(12)
            .background(Color(hex: 0xF3F4F8))
        case .vuon:
            Color.clear
                .overlay { VuonAnh.anh("lang_ngay", 220, 190).offset(x: 80, y: 30) }
                .overlay(alignment: .bottomTrailing) {
                    PetView(cauHinh: PetKho.shared.cauHinh, dong: false).frame(width: 64, height: 72)
                }
                .clipped()
        }
    }
}

/// Màn chào kiểu Vườn: trời, làng và pet nhảy lên chào.
struct VuonChao: View {
    let data: SplashData
    let p: Double
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let len = Ease.back(Ease.seg(p, 0.05, 0.5))
        GeometryReader { g in
            ZStack(alignment: .bottom) {
                VStack(spacing: 0) {
                    VuonAnh.troi(scheme)
                    Color(hex: VuonAnh.dem(scheme) ? 0x4F7F79 : 0x8FCF74).frame(height: g.size.height * 0.4)
                }
                VStack(spacing: 0) {
                    Text("Ôn").font(.on(size: 84, weight: .heavy)).foregroundStyle(VuonAnh.chuTroi(scheme))
                    if let n = data.ngayConLai, n > 0 {
                        Text("Còn \(n) ngày nữa thi").font(.on(size: 22, weight: .bold)).foregroundStyle(VuonAnh.chuTroi(scheme))
                    }
                    Spacer(minLength: 0)
                }
                .padding(.top, g.size.height * 0.14)
                .opacity(Ease.seg(p, 0.2, 0.6))
                VuonAnh.anh(VuonAnh.dem(scheme) ? "lang_toi" : "lang_ngay", 220, 190)
                    .frame(width: g.size.width, height: 380)
                    .clipped()
                    .padding(.bottom, g.size.height * 0.18)
                PetView(cauHinh: PetKho.shared.cauHinh)
                    .frame(width: 180, height: 210)
                    .offset(y: CGFloat((1 - len) * 320))
                VuonVien()
            }
        }
        .ignoresSafeArea()
    }
}
