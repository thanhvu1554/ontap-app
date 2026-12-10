import OnCore
import SwiftUI

/// Bộ tem trên màn chính: mỗi dạng của chương trọng tâm là một con tem, xếp theo chương.
/// Dạng vững thì có tem đóng dấu; tem nào vừa vững từ lần mở trước thì được đóng dấu ngay trước mắt.
struct BoTemCard: View {
    let model: AppModel
    let goi: GoiDuLieu
    @State private var caBo = false
    @State private var moiDong: Set<String> = []

    private var tatCa: [String] { goi.chuongSapXep }
    private var trongTam: [String] {
        let t = tatCa.filter { c in goi.phamViDang(goi.taxonomy[c]?.dang.first?.ma ?? c) == "trong_tam" }
        return t.isEmpty ? tatCa : t
    }

    private func dang(_ cs: [String]) -> [String] { cs.flatMap { goi.taxonomy[$0]?.dang.map(\.ma) ?? [] } }

    var body: some View {
        let ds = dang(trongTam)
        let vung = ds.filter { MucTem.tu(model.tienDo.thongKe($0)) == .vung }
        VStack(alignment: .leading, spacing: Space.l) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Bộ tem trọng tâm").font(TypeScale.section).foregroundStyle(Palette.ink)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: Space.s)
                    Text("\(vung.count)/\(ds.count)")
                        .font(TypeScale.headline.monospacedDigit())
                        .foregroundStyle(Palette.ink)
                        .contentTransition(.numericText())
                }
                Text(vung.isEmpty ? "Làm vững một dạng để có con tem đầu tiên." : "Mỗi dạng vững là một con tem đã đóng dấu.")
                    .font(TypeScale.caption)
                    .foregroundStyle(Ink.secondary)
            }
            ForEach(trongTam, id: \.self) { c in
                DaiTem(model: model, goi: goi, chuong: c, moiDong: moiDong)
            }
            if tatCa.count > trongTam.count {
                Button {
                    Haptics.tap()
                    caBo = true
                } label: { Text("Xem cả bộ, \(dang(tatCa).count) tem") }
                    .buttonStyle(QuietButtonStyle(compact: true))
            }
        }
        .onAppear {
            danhDauMoi(vung)
            if model.options.screen == .botem { caBo = true }
        }
        .sheet(isPresented: $caBo) {
            Group {
            NavigationStack {
                ScrollView {
                    VStack(alignment: .leading, spacing: Space.xl) {
                        ForEach(tatCa, id: \.self) { c in
                            DaiTem(model: model, goi: goi, chuong: c, moiDong: model.options.mock ? moiDong : [], xuongDong: true) { caBo = false }
                        }
                    }
                    .padding(Space.l)
                }
                .background(Palette.paper.ignoresSafeArea())
                .navigationTitle("Bộ tem \(model.mon.tenNgan)")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Xong") { caBo = false } }.sharedBackgroundVisibility(ThemeState.shared.laVuon ? .hidden : .automatic) }
            }
            }
            .presentationCornerRadius(ThemeState.shared.laVuon ? 0 : nil)
            .kieuGiaoDien()
        }
    }

    /// So với lần mở trước: dạng nào mới vững thì đóng dấu có hiệu ứng, rồi ghi nhớ.
    private func danhDauMoi(_ vung: [String]) {
        let khoa = "temDaDong-\(model.mon.rawValue)"
        let cu = Set(UserDefaults.standard.stringArray(forKey: khoa) ?? [])
        let hienTai = Set(vung)
        // Lần đầu (chưa có gì ghi) thì không đóng dấu dồn dập cả loạt.
        moiDong = UserDefaults.standard.object(forKey: khoa) == nil ? [] : hienTai.subtracting(cu)
        if model.options.mock, let dau = vung.first { moiDong = [dau] }
        UserDefaults.standard.set(Array(hienTai), forKey: khoa)
    }
}

/// Một chương: tên chương và dải tem (cuộn ngang, hoặc xuống dòng trong bộ đầy đủ).
private struct DaiTem: View {
    let model: AppModel
    let goi: GoiDuLieu
    let chuong: String
    let moiDong: Set<String>
    var xuongDong = false
    var truocKhiMo: (() -> Void)? = nil

    var body: some View {
        let ds = goi.taxonomy[chuong]?.dang ?? []
        VStack(alignment: .leading, spacing: Space.s) {
            HStack(alignment: .firstTextBaseline, spacing: Space.s) {
                Text(chuong).font(TypeScale.calloutStrong.monospacedDigit()).foregroundStyle(Palette.ink)
                Text(goi.taxonomy[chuong]?.ten ?? "")
                    .font(TypeScale.callout)
                    .foregroundStyle(Ink.secondary)
                    .lineLimit(1)
            }
            if xuongDong {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 66), spacing: Space.m)], alignment: .leading, spacing: Space.m) {
                    ForEach(ds, id: \.ma) { d in tem(d.ma) }
                }
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: Space.m) {
                        ForEach(ds, id: \.ma) { d in tem(d.ma) }
                    }
                    .padding(.vertical, 4)
                    .padding(.horizontal, 4)
                }
                .scrollIndicators(.hidden)
                .padding(.horizontal, -4)
            }
        }
    }

    private func tem(_ ma: String) -> some View {
        let st = model.tienDo.thongKe(ma)
        return Button {
            Haptics.tap()
            truocKhiMo?()
            model.open(.dang(ma))
        } label: {
            TemView(nhan: ma,
                    goc: st.lan > 0 ? "\(Int((st.tiLeDung * 100).rounded()))" : nil,
                    muc: MucTem.tu(st),
                    mau: Palette.accent,
                    trongTam: goi.laVang(ma),
                    vuaDong: moiDong.contains(ma))
        }
        .buttonStyle(PressScaleStyle(scale: 0.94))
    }
}
