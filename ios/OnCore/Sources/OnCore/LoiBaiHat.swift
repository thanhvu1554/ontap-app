import Foundation

/// Một câu hát; `t` là giây bắt đầu, âm khi lời không kèm thời gian.
public struct CauHat: Equatable, Sendable {
    public let t: Double
    public let chu: String

    public init(t: Double, chu: String) {
        self.t = t
        self.chu = chu
    }
}

/// Đọc lời dạng LRC (`[01:23.45] câu hát`) hoặc chữ trơn.
public enum LoiBaiHat {
    public static func doc(_ s: String) -> [CauHat] {
        var co: [CauHat] = []
        var tron: [CauHat] = []
        for dong in s.split(whereSeparator: \.isNewline) {
            var con = Substring(dong).drop(while: \.isWhitespace)
            var moc: [Double] = []
            while con.first == "[", let dong = con.firstIndex(of: "]") {
                let trong = con[con.index(after: con.startIndex)..<dong]
                guard let t = giay(trong) else {
                    // nhãn như [ar:…], [length:…]: bỏ cả dòng; còn [Điệp khúc] thì là chữ
                    if trong.contains(":") { con = "" ; moc = [-1] }
                    break
                }
                moc.append(t)
                con = con[con.index(after: dong)...]
            }
            if moc == [-1] { continue }
            let chu = con.trimmingCharacters(in: .whitespaces)
            if moc.isEmpty {
                if !chu.isEmpty { tron.append(CauHat(t: -1, chu: chu)) }
            } else {
                for t in moc { co.append(CauHat(t: t, chu: chu)) }
            }
        }
        return co.isEmpty ? tron : co.sorted { $0.t < $1.t }
    }

    /// `mm:ss.xx` ra giây.
    static func giay(_ s: Substring) -> Double? {
        let p = s.split(separator: ":", omittingEmptySubsequences: false)
        guard p.count == 2, let m = Int(p[0]), m >= 0, let g = Double(p[1].replacingOccurrences(of: ",", with: ".")), g >= 0 else { return nil }
        return Double(m) * 60 + g
    }

    /// Câu đang hát ở giây `t`; -1 khi chưa vào câu nào hoặc lời không có thời gian.
    public static func viTri(_ ds: [CauHat], _ t: Double) -> Int {
        guard let d = ds.first, d.t >= 0 else { return -1 }
        var a = 0, b = ds.count
        while a < b {
            let m = (a + b) / 2
            if ds[m].t <= t { a = m + 1 } else { b = m }
        }
        return a - 1
    }

    /// Bỏ phần thừa trong tên bài để dễ tìm: "(feat. X)", "- Remastered 2011"…
    public static func gonTen(_ s: String) -> String {
        var r = s
        for mau in [#"\s*[\(\[][^\)\]]*[\)\]]"#, #"\s+-\s+.*$"#] {
            r = r.replacingOccurrences(of: mau, with: "", options: .regularExpression)
        }
        r = r.trimmingCharacters(in: .whitespaces)
        return r.isEmpty ? s : r
    }
}
