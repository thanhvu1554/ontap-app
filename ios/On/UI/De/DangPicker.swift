import OnCore
import SwiftUI

struct DangItem: Identifiable, Hashable {
    let ma: String
    let ten: String
    let phamVi: String
    let deThat: Int
    let vang: Bool
    var id: String { ma }
}

struct DangNhom: Identifiable {
    let cd: String
    let ten: String
    let phamVi: String
    let items: [DangItem]
    var id: String { cd }
}

enum DangCatalog {
    /// Các dạng hợp lệ để chọn: không thuộc "ngoài khung"; nếu có `loai` thì chương phải cho phép loại đó.
    static func nhom(goi g: GoiDuLieu?, vang: Set<String>, loai: String? = nil, tim: String = "") -> [DangNhom] {
        guard let g else { return [] }
        let key = tim.trimmingCharacters(in: .whitespaces).lowercased()
        return g.chuongSapXep.compactMap { cd -> DangNhom? in
            guard let c = g.taxonomy[cd] else { return nil }
            let pvChuong = g.phamVi.chuong[cd]
            if let loai, let ok = pvChuong?.loai, !ok.contains(loai) { return nil }
            let items = c.dang.compactMap { x -> DangItem? in
                let pv = g.phamVi.ngoaiKhung?[x.ma] ?? pvChuong?.muc ?? "trong_tam"
                if pv == "ngoai" || x.ngoaiKhung == true { return nil }
                if !key.isEmpty, !(x.ma.lowercased().contains(key) || x.ten.lowercased().contains(key)) { return nil }
                return DangItem(ma: x.ma, ten: x.ten, phamVi: pv, deThat: g.tanSuat[x.ma]?.deThat ?? 0, vang: vang.contains(x.ma))
            }
            return items.isEmpty ? nil : DangNhom(cd: cd, ten: c.ten, phamVi: pvChuong?.muc ?? "trong_tam", items: items)
        }
    }
}

private struct DangRowLabel: View {
    let item: DangItem
    let loai: String?
    let tanSuat: TanSuat?

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(spacing: 6) {
                Text(item.ma)
                    .font(TypeScale.mono)
                    .foregroundStyle(Palette.accent)
                if item.vang { VangStar() }
                PhamViChip(phamVi: item.phamVi)
            }
            Text(item.ten)
                .font(TypeScale.callout)
                .foregroundStyle(Palette.ink)
                .multilineTextAlignment(.leading)
            if let loai, let n = tanSuat?.theoLoai?[loai], n > 0 {
                Text("Ra \(n) lần ở loại \(LoaiTen.ten(loai).lowercased()) trong đề thật")
                    .font(TypeScale.caption)
                    .foregroundStyle(Ink.tertiary)
            } else if item.deThat > 0 {
                Text("Ra \(item.deThat) lần trong đề thật")
                    .font(TypeScale.caption)
                    .foregroundStyle(Ink.tertiary)
            }
        }
        .padding(.vertical, 2)
    }
}

/// Chọn một dạng cho một ô của khung (chỉ liệt kê dạng hợp lệ với loại câu của ô).
struct DangChonMotSheet: View {
    let goi: GoiDuLieu?
    let vang: Set<String>
    let loai: String
    let hienTai: String
    let onPick: (String) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var tim = ""

    var body: some View {
        NavigationStack {
            List {
                ForEach(DangCatalog.nhom(goi: goi, vang: vang, loai: loai, tim: tim)) { n in
                    Section {
                        ForEach(n.items) { it in
                            Button {
                                Haptics.select()
                                onPick(it.ma)
                                dismiss()
                            } label: {
                                HStack {
                                    DangRowLabel(item: it, loai: loai, tanSuat: goi?.tanSuat[it.ma])
                                    Spacer(minLength: Space.s)
                                    if it.ma == hienTai {
                                        Ico(.check, size: 17.5, weight: .semibold).foregroundStyle(Palette.accent)
                                    }
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        Text("\(n.cd) · \(n.ten)")
                    }
                    .listRowBackground(Palette.card)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.paper.ignoresSafeArea())
            .navigationTitle("Đổi dạng · \(LoaiTen.ten(loai))")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $tim, placement: .navigationBarDrawer(displayMode: .always), prompt: "Tìm mã hoặc tên dạng")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Đóng") { dismiss() } }.sharedBackgroundVisibility(ThemeState.shared.laVuon ? .hidden : .automatic) }
        }
    }
}

/// Chọn nhiều dạng cho chế độ "Theo dạng".
struct DangChonNhieuSheet: View {
    let goi: GoiDuLieu?
    let vang: Set<String>
    @Binding var chon: Set<String>
    @Environment(\.dismiss) private var dismiss
    @State private var tim = ""

    var body: some View {
        NavigationStack {
            List {
                Section {
                    HStack(spacing: Space.s) {
                        Button { withAnimation(Motion.snappy) { chon = vang } } label: {
                            Label { Text("Dạng vàng") } icon: { Ico(.starFill) }
                        }
                        .buttonStyle(QuietButtonStyle(compact: true))
                        .disabled(vang.isEmpty)
                        Button { withAnimation(Motion.snappy) { chon = [] } } label: { Text("Bỏ chọn hết") }
                            .buttonStyle(QuietButtonStyle(compact: true))
                            .disabled(chon.isEmpty)
                        Spacer()
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets())
                    .padding(.vertical, Space.xs)
                }
                ForEach(DangCatalog.nhom(goi: goi, vang: vang, tim: tim)) { n in
                    Section {
                        ForEach(n.items) { it in
                            Button {
                                Haptics.select()
                                withAnimation(Motion.snappy) {
                                    if chon.contains(it.ma) { chon.remove(it.ma) } else { chon.insert(it.ma) }
                                }
                            } label: {
                                HStack(alignment: .top) {
                                    DangRowLabel(item: it, loai: nil, tanSuat: goi?.tanSuat[it.ma])
                                    Spacer(minLength: Space.s)
                                    Ico(sf: chon.contains(it.ma) ? "checkmark.circle.fill" : "circle", size: 25)
                                        .foregroundStyle(chon.contains(it.ma) ? Palette.accent : Ink.faint)
                                        .padding(.top, 2)
                                }
                            }
                            .buttonStyle(.plain)
                        }
                    } header: {
                        Text("\(n.cd) · \(n.ten)")
                    }
                    .listRowBackground(Palette.card)
                }
            }
            .scrollContentBackground(.hidden)
            .background(Palette.paper.ignoresSafeArea())
            .navigationTitle("Chọn dạng · \(chon.count)")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $tim, placement: .navigationBarDrawer(displayMode: .always), prompt: "Tìm mã hoặc tên dạng")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Xong") { dismiss() } }.sharedBackgroundVisibility(ThemeState.shared.laVuon ? .hidden : .automatic) }
        }
    }
}
