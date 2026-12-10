import Foundation

/// Ôn lại câu sai theo nhịp 1, 3, 7 ngày. Tính thẳng từ lịch sử làm bài nên không phải lưu thêm gì.
/// Sai một câu thì mai gặp lại; đúng khi tới hạn thì giãn ra 3 rồi 7 ngày; đúng đủ ba lần là thuộc; sai lại thì về đầu.
public enum OnLai {
    public static let nhip = [1, 3, 7]

    public struct Muc: Sendable, Equatable, Identifiable {
        public var cauId: String
        public var ma: String
        /// Số lần đã ôn đúng (0...2).
        public var buoc: Int
        /// Ngày tới hạn, đếm từ mốc chung (chỉ để so sánh).
        public var han: Int
        public var id: String { cauId }
    }

    /// Các câu tới hạn hôm nay: câu chưa ôn lại được lần nào đứng trước, rồi tới câu quá hạn lâu hơn.
    public static func denHan(_ ghi: [LanLam], now: Date, lich: Calendar = .current) -> [Muc] {
        let moc = Date(timeIntervalSince1970: 0)
        func ngay(_ d: Date) -> Int {
            lich.dateComponents([.day], from: lich.startOfDay(for: moc), to: lich.startOfDay(for: d)).day ?? 0
        }
        var m: [String: Muc] = [:]
        for l in ghi {
            guard let dung = l.dung else { continue }
            if dung, m[l.cauId] == nil { continue }
            let n = ngay(Date(timeIntervalSince1970: Double(l.ts) / 1000))
            if !dung {
                m[l.cauId] = Muc(cauId: l.cauId, ma: l.ma, buoc: 0, han: n + nhip[0])
            } else if var x = m[l.cauId], n >= x.han {   // đúng trước hạn (làm lại ngay) thì chưa tính là nhớ
                x.buoc += 1
                if x.buoc >= nhip.count {
                    m[l.cauId] = nil
                } else {
                    x.han = n + nhip[x.buoc]
                    m[l.cauId] = x
                }
            }
        }
        let nay = ngay(now)
        return m.values.filter { $0.han <= nay }.sorted {
            ($0.buoc, $0.han, $0.cauId) < ($1.buoc, $1.han, $1.cauId)
        }
    }
}

/// Số đề đã nộp trong tuần (từ thứ Hai).
public enum TuanDe {
    /// Câu trong đề có mã `"<id đề>:<câu>"` và cả đề nộp cùng một `ts`; ôn lại từng câu thì mỗi câu một `ts`.
    public static func dem(_ ghi: [LanLam], now: Date, lich: Calendar = .current) -> Int {
        var l = lich
        l.firstWeekday = 2
        guard let dau = l.dateInterval(of: .weekOfYear, for: now)?.start else { return 0 }
        let tu = Int64(dau.timeIntervalSince1970 * 1000)
        var so: [String: Int] = [:]
        for x in ghi where x.ts >= tu {
            guard let i = x.cauId.firstIndex(of: ":") else { continue }
            so["\(x.ts)|\(x.cauId[..<i])", default: 0] += 1
        }
        return so.values.filter { $0 >= 3 }.count
    }
}
