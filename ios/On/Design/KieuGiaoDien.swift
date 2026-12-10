import SwiftUI

/// Giao diện của app, chọn trong Cài đặt. `gon`: bản phẳng quen thuộc; `vuon`: làng pixel hoa lá.
/// Kiểu đang dùng nằm ở `ThemeState.shared.kieu` nên màu, chữ, thẻ, nút tự đổi theo.
enum KieuGiaoDien: String, CaseIterable, Identifiable, Sendable {
    case gon, vuon

    var id: String { rawValue }
    var ten: String {
        switch self {
        case .gon: return "Gọn gàng"
        case .vuon: return "Vườn pixel"
        }
    }
    var moTa: String {
        switch self {
        case .gon: return "Phẳng, ít hình"
        case .vuon: return "Làng hoa, nhiều bạn nhỏ"
        }
    }
}

// MARK: - Kính / khung pixel

/// Thay cho `Glass`: kiểu Gọn gàng thì là Liquid Glass, kiểu Vườn thì thành khung pixel.
struct OnKinh: Sendable {
    var mau: Color?
    var bam = false

    static let regular = OnKinh()

    func tint(_ c: Color?) -> OnKinh {
        var k = self
        k.mau = c
        return k
    }

    func interactive(_ b: Bool = true) -> OnKinh {
        var k = self
        k.bam = b
        return k
    }

    var glass: Glass {
        var g = Glass.regular
        if let mau { g = g.tint(mau) }
        if bam { g = g.interactive() }
        return g
    }
}

private struct KinhModifier<S: Shape>: ViewModifier {
    let kinh: OnKinh
    let shape: S

    func body(content: Content) -> some View {
        if ThemeState.shared.laVuon {
            content.background { NenPixel(mau: kinh.mau) }
        } else {
            content.glassEffect(kinh.glass, in: shape)
        }
    }
}

extension View {
    func kinh(_ k: OnKinh = .regular, in shape: some Shape) -> some View {
        modifier(KinhModifier(kinh: k, shape: shape))
    }
}

/// Nền khung pixel: lòng giấy (pha `mau` nếu có), viền nâu, mép dưới dày như nút gỗ.
struct NenPixel: View {
    var mau: Color?
    var nen = Palette.card

    var body: some View {
        let s = KhungPixel(p: 3)
        ZStack {
            s.fill(Palette.vienPixel).offset(y: 3)
            s.fill(nen)
            if let mau { s.fill(mau) }
            s.stroke(Palette.vienPixel, lineWidth: 2)
        }
        .accessibilityHidden(true)
    }
}
