import Foundation

/// Bộ chấm tự động cho TN, Đ/S, TLN. TL không tự chấm được (học sinh đối chiếu lời giải).
public enum Grader {

    // MARK: TN

    /// `chon` là "A"…"D" (không phân biệt hoa thường, bỏ khoảng trắng và dấu chấm sau chữ cái).
    public static func chamTN(chon: String, dapAn: String) -> Bool {
        guard let a = chuCai(chon), let b = chuCai(dapAn) else { return false }
        return a == b
    }

    private static func chuCai(_ s: String) -> Character? {
        s.trimmingCharacters(in: .whitespacesAndNewlines).uppercased().first(where: { $0.isLetter })
    }

    // MARK: Đ/S

    public struct KetQuaDS: Sendable, Equatable {
        /// Từng ý: true = trả lời đúng, false = sai, nil = chưa chọn (tính là sai).
        public var tungY: [Bool?]
        public var soYDung: Int
        /// Điểm theo tỉ lệ BGD: 1 ý = 0,1; 2 ý = 0,25; 3 ý = 0,5; 4 ý = 1 (nhân với điểm của câu).
        public var tiLeDiem: Double
        public var dungHet: Bool { soYDung == tungY.count && !tungY.isEmpty }
    }

    /// `chon[i]` = học sinh bấm "Đúng" (true) hay "Sai" (false) cho ý thứ i; nil = bỏ trống.
    public static func chamDS(chon: [Bool?], y: [YDS]) -> KetQuaDS {
        var tung: [Bool?] = []
        var dung = 0
        for (i, yi) in y.enumerated() {
            let c: Bool? = i < chon.count ? chon[i] : nil
            if let c {
                let ok = c == yi.d
                tung.append(ok)
                if ok { dung += 1 }
            } else {
                tung.append(nil)
            }
        }
        return KetQuaDS(tungY: tung, soYDung: dung, tiLeDiem: tiLeDiemDS(soYDung: dung))
    }

    public static func tiLeDiemDS(soYDung: Int) -> Double {
        switch soYDung {
        case 1: return 0.1
        case 2: return 0.25
        case 3: return 0.5
        case 4: return 1
        default: return 0
        }
    }

    // MARK: TLN

    /// Chấp nhận dấu phẩy thập phân, dấu trừ Unicode, phân số a/b; nhiều đáp án cách nhau bằng "|".
    public static func chamTLN(nhap: String, dapAn: String) -> Bool {
        let nhapChuan = chuanHoa(nhap)
        guard !nhapChuan.isEmpty else { return false }
        let so = parseSo(nhapChuan)
        for phuongAn in dapAn.split(separator: "|", omittingEmptySubsequences: true) {
            let da = chuanHoa(String(phuongAn))
            if da.isEmpty { continue }
            if let x = so, let y = parseSo(da) {
                if bang(x, y) { return true }
            } else if nhapChuan == da {
                return true
            }
        }
        return false
    }

    /// Bỏ `$`, khoảng trắng, "x=" ở đầu; đổi dấu trừ Unicode; chữ thường.
    static func chuanHoa(_ s: String) -> String {
        var t = s.lowercased()
        for dau in ["−", "–", "—", "‑"] { t = t.replacingOccurrences(of: dau, with: "-") }
        t = t.replacingOccurrences(of: "$", with: "")
        t = t.replacingOccurrences(of: "\\dfrac", with: "").replacingOccurrences(of: "\\frac", with: "")
        t = t.filter { !$0.isWhitespace }
        if let eq = t.lastIndex(of: "=") { t = String(t[t.index(after: eq)...]) }
        return t
    }

    static func bang(_ x: Double, _ y: Double) -> Bool {
        abs(x - y) <= 1e-9 + 1e-6 * max(abs(x), abs(y))
    }

    /// "-1,5" → -1.5; "1/2" → 0.5; "3" → 3; "{1}{2}" (từ \frac) → 0.5; không phải số → nil.
    public static func parseSo(_ raw: String) -> Double? {
        var s = chuanHoa(raw)
        if s.isEmpty { return nil }
        if s.hasPrefix("-{"), let v = parseSo(String(s.dropFirst())) { return -v }
        // \frac{a}{b} sau khi bỏ "\\frac" còn "{a}{b}"
        if s.hasPrefix("{"), s.hasSuffix("}") {
            let parts = s.dropFirst().dropLast().components(separatedBy: "}{")
            if parts.count == 2, let a = parseSo(parts[0]), let b = parseSo(parts[1]), b != 0 { return a / b }
            return nil
        }
        s = s.replacingOccurrences(of: ",", with: ".")
        s = s.replacingOccurrences(of: "+", with: "", options: .anchored)
        if s.contains("/") {
            let parts = s.split(separator: "/", omittingEmptySubsequences: false)
            guard parts.count == 2, let a = Double(parts[0]), let b = Double(parts[1]), b != 0 else { return nil }
            return a / b
        }
        guard let v = Double(s), v.isFinite else { return nil }
        return v
    }

    // MARK: Chung

    public enum TraLoi: Sendable, Equatable {
        case tn(String)
        case ds([Bool?])
        case tln(String)
    }

    public struct KetQua: Sendable, Equatable {
        /// nil khi không tự chấm được (TL).
        public var dung: Bool?
        /// Tỉ lệ điểm 0...1 của câu (Đ/S có điểm từng phần).
        public var tiLe: Double
        public var chiTietDS: [Bool?]?
    }

    public static func cham(_ cau: Cau, _ traLoi: TraLoi) -> KetQua {
        switch (cau.loai, traLoi) {
        case (.TN, .tn(let c)):
            let ok = chamTN(chon: c, dapAn: cau.dapAn ?? "")
            return KetQua(dung: ok, tiLe: ok ? 1 : 0, chiTietDS: nil)
        case (.DS, .ds(let c)):
            let r = chamDS(chon: c, y: cau.y ?? [])
            return KetQua(dung: r.dungHet, tiLe: r.tiLeDiem, chiTietDS: r.tungY)
        case (.TLN, .tln(let t)):
            let ok = chamTLN(nhap: t, dapAn: cau.dapAn ?? "")
            return KetQua(dung: ok, tiLe: ok ? 1 : 0, chiTietDS: nil)
        default:
            return KetQua(dung: nil, tiLe: 0, chiTietDS: nil)
        }
    }

    /// Điểm tổng của một bài làm (TL không tính vì chưa chấm).
    public static func tongDiem(de: De, traLoi: [String: TraLoi]) -> Double {
        var tong = 0.0
        for cau in de.cau {
            guard let t = traLoi[cau.id] else { continue }
            let r = cham(cau, t)
            tong += r.tiLe * de.diemCau(cau.loai)
        }
        return tong
    }
}
