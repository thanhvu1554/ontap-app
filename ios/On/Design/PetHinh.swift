import SwiftUI

/// Hình pet vẽ tay trên lưới 200×200 (mặt đất y = 184). Phần bên phải là ảnh gương của bên trái (x → 200 − x).
enum PetHinh {
    private static func p(_ d: String) -> Path {
        var q = Path()
        SVGPath.add(d, to: &q)
        return q
    }

    // thân
    static let than = p("M100 60 C144 60 170 94 170 134 C170 169 146 183 100 183 C54 183 30 169 30 134 C30 94 56 60 100 60 Z")
    static let bung = p("M100 142 C124 142 136 156 136 172 C136 188 64 188 64 172 C64 156 76 142 100 142 Z")
    static let chan = p("M62 183 C62 173 92 173 92 183 C92 190 62 190 62 183 Z")
    static let tay = p("M42 138 C32 142 26 152 30 160 C36 164 46 158 50 150 Z")

    // tai
    static let taiMeo = p("M38 108 C32 76 34 48 42 44 C52 42 78 58 92 72 Z")
    static let taiMeoTrong = p("M48 88 C44 74 44 62 47 59 C53 59 64 66 72 72 Z")
    static let taiTho = p("M62 82 C44 54 42 10 60 6 C80 4 90 42 90 72 Z")
    static let taiThoTrong = p("M66 64 C56 46 54 20 62 17 C72 18 78 42 80 62 Z")
    static let taiGau = p("M40 92 C26 76 32 48 54 48 C72 48 84 62 84 74 Z")
    static let taiGauTrong = p("M50 80 C42 70 46 59 56 59 C64 59 70 64 72 70 Z")
    static let taiCu = p("M42 100 C36 76 36 56 42 48 C54 56 74 64 92 66 Z")

    // đuôi
    static let duoiMeo = p("M158 168 C194 176 202 142 182 126")
    static let duoiTho = p("M162 150 C172 140 190 148 188 162 C186 176 168 178 160 170 Z")
    static let duoiGau = p("M164 156 C172 150 184 156 182 166 C180 174 168 174 162 168 Z")

    // mặt
    static let mieng = p("M88 128 C90 135 98 135 100 128 C102 135 110 135 112 128")
    static let miengMo = p("M90 128 C92 124 108 124 110 128 C112 142 88 142 90 128 Z")
    static let mui = p("M94 121 C96 119 104 119 106 121 C106 124 102 128 100 128 C98 128 94 124 94 121 Z")
    static let mo = p("M90 120 C94 114 106 114 110 120 C108 128 103 134 100 136 C97 134 92 128 90 120 Z")
    static let rau = p("M28 118 L50 123 M27 132 L50 131")
    static let mat = p("M66 117 C66 104 84 104 84 117 C84 130 66 130 66 117 Z")
    static let matNham = p("M65 117 C69 124 81 124 85 117")
    static let matCuoi = p("M65 121 C69 110 81 110 85 121")

    // hoa văn
    static let vanTran = p("M100 58 L100 82 M84 60 L86 76 M116 60 L114 76")
    static let vanHong = p("M28 128 L46 132 M30 146 L46 147")
    static let mang = p("M100 60 C150 56 176 100 168 138 C150 140 138 126 134 108 C130 88 118 74 100 60 Z")
    static let matNa = p("M100 100 C120 92 146 104 146 126 C146 148 122 152 100 152 C78 152 54 148 54 126 C54 104 80 92 100 100 Z")

    // đội đầu
    static let muLen = p("M54 80 C52 42 76 28 100 28 C124 28 148 42 146 80 Z")
    static let muLenVien = p("M50 72 C80 62 120 62 150 72 C156 75 156 88 150 90 C120 80 80 80 50 90 C44 88 44 75 50 72 Z")
    static let muLenCuc = p("M88 24 C88 8 112 8 112 24 C112 40 88 40 88 24 Z")
    static let noCanh = p("M136 66 C122 46 108 50 110 66 C111 80 124 82 136 70 Z")
    static let noCanhPhai = p("M136 66 C150 46 164 50 162 66 C161 80 148 82 136 70 Z")
    static let noNut = p("M128 68 C128 58 144 58 144 68 C144 78 128 78 128 68 Z")
    static let vuongMien = p("M66 70 L60 32 L82 48 L100 24 L118 48 L140 32 L134 70 C114 63 86 63 66 70 Z")
    static let mamThan = p("M100 62 C100 52 99 46 100 40")
    static let mamLa = p("M100 42 C82 44 70 34 68 16 C88 14 100 24 100 42 Z")
    static let muTren = p("M100 22 L160 44 L100 66 L40 44 Z")
    static let muDuoi = p("M66 52 L66 74 C80 66 120 66 134 74 L134 52 L100 66 Z")
    static let muDay = p("M100 44 C124 46 144 50 146 72")

    // đeo
    static let khan = p("M34 142 C70 158 130 158 166 142 C172 148 171 156 168 160 C130 176 70 176 32 160 C29 156 28 148 34 142 Z")
    static let khanDuoi = p("M124 162 L144 158 L152 184 L132 188 Z")
    static let noCo = p("M100 154 L78 144 C74 152 74 160 78 166 Z")
    static let kinhCau = p("M92 115 C96 111 104 111 108 115 M58 114 L40 108 M142 114 L160 108")

    // đồ ăn, tim
    static let ca = p("M-22 0 C-12 -14 8 -14 16 0 C8 14 -12 14 -22 0 Z M12 0 L26 -10 L24 10 Z")
    static let tim = p("M0 10 C-14 0 -12 -12 -5 -11 C-2 -11 0 -8 0 -6 C0 -8 2 -11 5 -11 C12 -12 14 0 0 10 Z")
}
