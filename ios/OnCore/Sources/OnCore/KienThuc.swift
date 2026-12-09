import Foundation

// Trình bày phần Kiến thức: tách lời giải thành bước, rút công thức nổi bật, nhãn tư duy, tìm dạng, dạng kề,
// đọc LaTeX thành lời cho VoiceOver. Thuần logic, có test (KienThucTests).

public enum KienThucTrinhBay {
    /// Một ý "Tư duy" đã tách nhãn: "Nhận dạng: …" → (nhan: "Nhận dạng", noiDung: "…").
    public struct TuDuyMuc: Sendable, Hashable {
        public var nhan: String?
        public var noiDung: String
    }

    public static let nhanTuDuy = ["Nhận dạng", "Hướng nghĩ", "Bẫy", "Nâng cao"]

    public static func tachNhan(_ s: String) -> TuDuyMuc {
        for n in nhanTuDuy where s.hasPrefix(n + ":") {
            return TuDuyMuc(nhan: n, noiDung: String(s.dropFirst(n.count + 1)).trimmingCharacters(in: .whitespaces))
        }
        return TuDuyMuc(nhan: nil, noiDung: s)
    }

    /// Ý tư duy có nhãn `nhan` (nếu có).
    public static func tuDuy(_ d: KienThucDang, _ nhan: String) -> String? {
        (d.tuDuy ?? []).lazy.map(tachNhan).first(where: { $0.nhan == nhan })?.noiDung
    }

    /// Tách lời giải thành các bước: theo dòng, rồi theo câu (dấu chấm ngoài công thức, sau đó là chữ hoa hoặc
    /// công thức). Mẩu quá ngắn gộp vào bước trước. Không tách được thì trả về nguyên văn một bước.
    public static func tachBuoc(_ giai: String, toiThieu: Int = 14) -> [String] {
        var raw: [String] = []
        for dong in giai.split(separator: "\n", omittingEmptySubsequences: true) {
            let c = Array(dong)
            var cur = ""
            var inMath = false
            var i = 0
            while i < c.count {
                let ch = c[i]
                if ch == "\\", i + 1 < c.count {
                    cur.append(ch); cur.append(c[i + 1]); i += 2; continue
                }
                if ch == "$" { inMath.toggle() }
                cur.append(ch)
                if !inMath, ch == ".", i + 1 < c.count, c[i + 1] == " " {
                    var k = i + 1
                    while k < c.count, c[k] == " " { k += 1 }
                    if k < c.count, c[k].isUppercase || c[k] == "$" {
                        raw.append(cur)
                        cur = ""
                        i = k
                        continue
                    }
                }
                i += 1
            }
            raw.append(cur)
        }
        var out: [String] = []
        for r in raw {
            let t = r.trimmingCharacters(in: .whitespaces)
            guard !t.isEmpty else { continue }
            if let last = out.last, t.count < toiThieu || last.count < toiThieu {
                out[out.count - 1] = last + " " + t
            } else {
                out.append(t)
            }
        }
        return out.isEmpty ? [giai] : out
    }

    /// Bước cuối là kết luận ("Kết luận", "Vậy", "Đáp số")?
    public static func laKetLuan(_ buoc: String) -> Bool {
        let t = buoc.trimmingCharacters(in: .whitespaces)
        return ["Kết luận", "Vậy", "Đáp số", "Đáp án"].contains { t.hasPrefix($0) }
    }

    /// Các đoạn `$…$` trong một câu (bỏ `\$`).
    public static func congThucTrong(_ s: String) -> [String] {
        let c = Array(s)
        var out: [String] = []
        var i = 0
        while i < c.count {
            if c[i] == "\\" { i += 2; continue }
            if c[i] == "$" {
                var j = i + 1
                if j < c.count, c[j] == "$" { i += 2; continue } // $$ trình bày: bỏ qua dấu mở
                var buf = ""
                var closed = false
                while j < c.count {
                    if c[j] == "\\", j + 1 < c.count { buf.append(c[j]); buf.append(c[j + 1]); j += 2; continue }
                    if c[j] == "$" { closed = true; break }
                    buf.append(c[j]); j += 1
                }
                if closed, !buf.trimmingCharacters(in: .whitespaces).isEmpty { out.append(buf) }
                i = j + 1
                continue
            }
            i += 1
        }
        return out
    }

    /// Công thức đáng làm thẻ: có dấu "=", đủ dài, không bỏ dở.
    static func laCongThuc(_ m: String) -> Bool {
        let t = m.trimmingCharacters(in: .whitespaces)
        guard t.count >= 7, t.contains("="), !t.hasSuffix("="), !t.hasPrefix("=") else { return false }
        return true
    }

    /// Công thức dùng trong dạng (rút từ "Cách làm" rồi "Hướng nghĩ"), bỏ trùng, tối đa `gioiHan`, dạng `$…$`.
    public static func congThucNoiBat(_ d: KienThucDang, gioiHan: Int = 4) -> [String] {
        var nguon = d.cachLam ?? []
        if let h = tuDuy(d, "Hướng nghĩ") { nguon.append(h) }
        var seen = Set<String>()
        var out: [String] = []
        for s in nguon {
            for m in congThucTrong(s) where laCongThuc(m) {
                let k = m.filter { !$0.isWhitespace }
                guard seen.insert(k).inserted else { continue }
                // Đã có công thức dài hơn chứa nó thì bỏ.
                if out.contains(where: { $0.filter { !$0.isWhitespace }.contains(k) }) { continue }
                out.append("$" + m.trimmingCharacters(in: .whitespaces) + "$")
                if out.count >= gioiHan { return out }
            }
        }
        return out
    }
}

// MARK: - Tìm kiếm

public enum TimKiem {
    /// Chữ thường, bỏ dấu tiếng Việt (cả "đ"), bỏ ký hiệu LaTeX, gộp khoảng trắng.
    public static func chuan(_ s: String) -> String {
        let folded = s.replacingOccurrences(of: "đ", with: "d").replacingOccurrences(of: "Đ", with: "D")
            .folding(options: [.diacriticInsensitive, .caseInsensitive, .widthInsensitive], locale: Locale(identifier: "vi_VN"))
            .lowercased()
        var out = ""
        var space = false
        for ch in folded {
            if ch.isLetter || ch.isNumber || ch == "." {
                out.append(ch); space = false
            } else if !space, !out.isEmpty {
                out.append(" "); space = true
            }
        }
        return out.trimmingCharacters(in: .whitespaces)
    }
}

extension GoiDuLieu {
    /// Tìm dạng theo mã, tên, và nội dung kiến thức (cách làm, tư duy). Mọi từ khoá phải có mặt;
    /// điểm: trùng mã > tên chứa cả cụm > từ khoá trong tên > từ khoá trong kiến thức. Đồng điểm: thứ tự chương.
    public func timDang(_ q: String, gioiHan: Int = 30) -> [String] {
        let k = TimKiem.chuan(q)
        guard !k.isEmpty else { return [] }
        let tokens = k.split(separator: " ").map(String.init)
        var found: [(ma: String, diem: Int, thuTu: Int)] = []
        var thuTu = 0
        for cd in chuongSapXep {
            for d in taxonomy[cd]?.dang ?? [] {
                thuTu += 1
                let ma = TimKiem.chuan(d.ma)
                let ten = TimKiem.chuan(d.ten)
                var kt = ""
                if let x = kienthuc[cd]?.dang.first(where: { $0.id == d.ma }) {
                    kt = TimKiem.chuan(((x.cachLam ?? []) + (x.tuDuy ?? [])).joined(separator: " "))
                }
                var diem = 0
                if ma == k { diem += 200 } else if ma.hasPrefix(k) { diem += 120 }
                if ten.contains(k) { diem += 80 }
                var du = true
                for t in tokens {
                    if ten.contains(t) { diem += 10 }
                    else if kt.contains(t) { diem += 2 }
                    else if !ma.hasPrefix(t) { du = false; break }
                }
                if du, diem > 0 { found.append((ma: d.ma, diem: diem, thuTu: thuTu)) }
            }
        }
        found.sort { $0.diem != $1.diem ? $0.diem > $1.diem : $0.thuTu < $1.thuTu }
        return found.prefix(max(0, gioiHan)).map { $0.ma }
    }

    /// Dạng liền trước / liền sau trong cùng chương (theo taxonomy); `chiVang`: chỉ đi qua dạng vàng.
    public func dangKe(_ ma: String, chiVang: Bool = false) -> (truoc: String?, sau: String?) {
        var ds = (taxonomy[Self.chuongCua(ma)]?.dang ?? []).map { $0.ma }
        if chiVang { ds = ds.filter { laVang($0) || $0 == ma } }
        guard let i = ds.firstIndex(of: ma) else { return (nil, nil) }
        return (i > 0 ? ds[i - 1] : nil, i + 1 < ds.count ? ds[i + 1] : nil)
    }
}

extension DangYeu {
    /// Xếp các dạng theo điểm ưu tiên ôn (giảm dần); dạng đã thành thạo xếp sau, dạng ngoài phạm vi cuối cùng.
    /// Đồng hạng giữ thứ tự ban đầu.
    public static func sapXep(_ ds: [String], goi: GoiDuLieu, tienDo: TienDo) -> [String] {
        var keyed: [(ma: String, nhom: Int, diem: Double, i: Int)] = []
        for (i, ma) in ds.enumerated() {
            if let d = diemUuTien(goi: goi, tienDo: tienDo, ma: ma) {
                keyed.append((ma: ma, nhom: 0, diem: d, i: i))
            } else {
                keyed.append((ma: ma, nhom: goi.phamViDang(ma) == "ngoai" ? 2 : 1, diem: 0, i: i))
            }
        }
        return keyed.sorted { a, b in
            if a.nhom != b.nhom { return a.nhom < b.nhom }
            if a.diem != b.diem { return a.diem > b.diem }
            return a.i < b.i
        }
        .map { $0.ma }
    }
}

// MARK: - Đọc LaTeX thành lời (VoiceOver)

public enum LoiDoc {
    /// Markdown + LaTeX → câu đọc được: "$x^2-4=0$" → "x bình phương trừ 4 bằng 0".
    public static func doc(_ s: String) -> String {
        let c = Array(s)
        var out = ""
        var plain = ""
        var i = 0
        func flush() {
            out += chu(plain)
            plain = ""
        }
        while i < c.count {
            if c[i] == "\\", i + 1 < c.count, c[i + 1] == "(" || c[i + 1] == "[" {
                let close: Character = c[i + 1] == "(" ? ")" : "]"
                var j = i + 2
                while j + 1 < c.count, !(c[j] == "\\" && c[j + 1] == close) { j += 1 }
                if j + 1 < c.count {
                    flush()
                    out += " " + toan(String(c[(i + 2)..<j])) + " "
                    i = j + 2
                    continue
                }
            }
            if c[i] == "\\", i + 1 < c.count, c[i + 1] == "$" { plain.append("$"); i += 2; continue }
            if c[i] == "$" {
                let dbl = i + 1 < c.count && c[i + 1] == "$"
                let start = i + (dbl ? 2 : 1)
                var j = start
                while j < c.count, c[j] != "$" { j += (c[j] == "\\") ? 2 : 1 }
                if j < c.count {
                    flush()
                    out += " " + toan(String(c[start..<j])) + " "
                    i = min(c.count, j + (dbl ? 2 : 1))
                    continue
                }
            }
            plain.append(c[i])
            i += 1
        }
        flush()
        return gon(out)
    }

    private static func chu(_ s: String) -> String {
        var t = s
        for (a, b) in [("@tip ", "Mẹo: "), ("@trap ", "Bẫy: "), ("@key ", "Cốt lõi: "), ("@note ", "Lưu ý: "),
                       ("**", ""), ("__", ""), ("`", ""), ("### ", ""), ("## ", ""), ("# ", "")] {
            t = t.replacingOccurrences(of: a, with: b)
        }
        return t
    }

    private static func gon(_ s: String) -> String {
        s.split(whereSeparator: { $0 == " " || $0 == "\t" }).joined(separator: " ")
            .replacingOccurrences(of: " ,", with: ",").replacingOccurrences(of: " .", with: ".")
    }

    static let tu: [String: String] = [
        "le": "nhỏ hơn hoặc bằng", "leq": "nhỏ hơn hoặc bằng", "leqslant": "nhỏ hơn hoặc bằng",
        "ge": "lớn hơn hoặc bằng", "geq": "lớn hơn hoặc bằng", "geqslant": "lớn hơn hoặc bằng",
        "ne": "khác", "neq": "khác", "approx": "xấp xỉ",
        "Rightarrow": "suy ra", "Leftrightarrow": "tương đương", "Leftarrow": "được suy từ", "to": "tới", "implies": "suy ra",
        "in": "thuộc", "notin": "không thuộc", "subset": "là tập con của", "subseteq": "là tập con của",
        "cap": "giao", "cup": "hợp", "setminus": "hiệu", "emptyset": "tập rỗng", "varnothing": "tập rỗng",
        "forall": "với mọi", "exists": "tồn tại", "infty": "vô cực",
        "cdot": "nhân", "times": "nhân", "div": "chia", "pm": "cộng trừ", "mp": "trừ cộng",
        "Delta": "đen ta", "delta": "đen ta", "alpha": "an pha", "beta": "bê ta", "gamma": "gam ma", "pi": "pi",
        "varphi": "phi", "phi": "phi", "theta": "tê ta", "lambda": "lam đa",
        "circ": "độ", "perp": "vuông góc", "parallel": "song song", "angle": "góc",
        "sin": "sin", "cos": "cos", "tan": "tan", "cot": "cot", "log": "log",
        "quad": "", "qquad": "", "displaystyle": "", "limits": "", "left": "", "right": "", "big": "", "Big": "",
    ]

    static func toan(_ m: String) -> String {
        let c = Array(m)
        var i = 0
        return parse(c, &i, stop: nil)
    }

    private static func parse(_ c: [Character], _ i: inout Int, stop: Character?) -> String {
        var out = ""
        while i < c.count {
            let ch = c[i]
            if let stop, ch == stop { return out }
            switch ch {
            case "\\":
                out += command(c, &i)
            case "^":
                i += 1
                let g = group(c, &i).trimmingCharacters(in: .whitespaces)
                if g == "2" { out += " bình phương " }
                else if g == "3" { out += " lập phương " }
                else if g == "\\circ" || g == "độ" || g == "o" { out += " độ " }
                else { out += " mũ \(g) " }
            case "_":
                i += 1
                out += " " + group(c, &i)
            case "{":
                i += 1
                out += parse(c, &i, stop: "}")
                if i < c.count { i += 1 }
            case "}":
                i += 1
            case "=": out += " bằng "; i += 1
            case "<": out += " nhỏ hơn "; i += 1
            case ">": out += " lớn hơn "; i += 1
            case "+": out += " cộng "; i += 1
            case "-": out += " trừ "; i += 1
            case "|": out += " giá trị tuyệt đối "; i += 1
            case "&": out += " "; i += 1
            default:
                out.append(ch); i += 1
            }
        }
        return out
    }

    private static func group(_ c: [Character], _ i: inout Int) -> String {
        while i < c.count, c[i] == " " { i += 1 }
        guard i < c.count else { return "" }
        if c[i] == "{" {
            i += 1
            let r = parse(c, &i, stop: "}")
            if i < c.count { i += 1 }
            return r
        }
        if c[i] == "\\" { return command(c, &i) }
        let ch = c[i]
        i += 1
        return String(ch)
    }

    private static func command(_ c: [Character], _ i: inout Int) -> String {
        i += 1 // bỏ "\"
        guard i < c.count else { return "" }
        if !c[i].isLetter {
            let ch = c[i]
            i += 1
            switch ch {
            case "\\": return ", "
            case "{", "}": return " "
            case "%", "$", "#": return String(ch)
            default: return " "
            }
        }
        var name = ""
        while i < c.count, c[i].isLetter { name.append(c[i]); i += 1 }
        switch name {
        case "frac", "dfrac", "tfrac":
            let a = group(c, &i)
            let b = group(c, &i)
            return " \(a) trên \(b) "
        case "sqrt":
            if i < c.count, c[i] == "[" {
                var n = ""
                i += 1
                while i < c.count, c[i] != "]" { n.append(c[i]); i += 1 }
                if i < c.count { i += 1 }
                return " căn bậc \(n) của \(group(c, &i)) "
            }
            return " căn \(group(c, &i)) "
        case "overrightarrow", "vec": return " vectơ \(group(c, &i)) "
        case "widehat", "hat": return " góc \(group(c, &i)) "
        case "overline", "text", "textrm", "mathrm", "mathbf", "mathbb", "mathit", "operatorname", "boxed":
            return " " + group(c, &i) + " "
        default:
            if let w = tu[name] { return " \(w) " }
            return " \(name) "
        }
    }
}
