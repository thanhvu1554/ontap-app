import Foundation

/// Buổi trong ngày: quyết định ảnh nền và lời chào.
public enum BuoiTrongNgay: String, Sendable, CaseIterable {
    case sang, chieu, toi, khuya

    public init(gio: Int) {
        switch gio {
        case 5..<11: self = .sang
        case 11..<17: self = .chieu
        case 17..<22: self = .toi
        default: self = .khuya
        }
    }

    public init(date: Date, calendar: Calendar = .current) {
        self.init(gio: calendar.component(.hour, from: date))
    }

    public var loiChao: String {
        switch self {
        case .sang: return "Chào buổi sáng"
        case .chieu: return "Chào buổi chiều"
        case .toi: return "Buổi tối vui vẻ"
        case .khuya: return "Khuya rồi, ôn nhẹ thôi"
        }
    }

    /// Tên file ảnh trong Resources/Photos.
    public var tenAnh: String { rawValue }
}

/// Sáu màn chào khi mở app (docs/SPEC.md).
public enum SplashKind: Int, Sendable, CaseIterable {
    case netMuc = 1, demNgay, vecto, anh, chuoiNgay, trucSo
}

public struct SplashContext: Sendable {
    public var now: Date
    public var kyThi: Date?
    public var streak: Int
    public var lanTruoc: SplashKind?
    public var calendar: Calendar

    public init(now: Date, kyThi: Date?, streak: Int, lanTruoc: SplashKind?, calendar: Calendar = .current) {
        self.now = now; self.kyThi = kyThi; self.streak = streak; self.lanTruoc = lanTruoc; self.calendar = calendar
    }

    /// Số ngày còn lại tới kỳ thi (0 nếu hôm nay là ngày thi; nil nếu không có hoặc đã qua).
    public var ngayConLai: Int? {
        guard let kyThi else { return nil }
        let a = calendar.startOfDay(for: now)
        let b = calendar.startOfDay(for: kyThi)
        guard let d = calendar.dateComponents([.day], from: a, to: b).day, d >= 0 else { return nil }
        return d
    }
}

public enum SplashPicker {
    /// Trọng số từng màn theo ngữ cảnh.
    public static func trongSo(_ ctx: SplashContext) -> [SplashKind: Double] {
        var w: [SplashKind: Double] = [:]
        for k in SplashKind.allCases { w[k] = 1 }
        let buoi = BuoiTrongNgay(date: ctx.now, calendar: ctx.calendar)
        // Ảnh theo giờ hợp nhất lúc sáng sớm và buổi tối/khuya.
        switch buoi {
        case .sang, .khuya: w[.anh] = 2
        case .toi: w[.anh] = 1.6
        case .chieu: w[.anh] = 1
        }
        if let d = ctx.ngayConLai {
            if d <= 7 { w[.demNgay] = 4 }
            else if d <= 30 { w[.demNgay] = 2.5 }
        } else {
            w[.demNgay] = 0   // không có ngày thi để đếm
        }
        if ctx.streak >= 2 { w[.chuoiNgay] = 2.2 } else { w[.chuoiNgay] = 0.15 }
        if let last = ctx.lanTruoc { w[last] = 0 }
        return w
    }

    public static func chon<G: RandomNumberGenerator>(_ ctx: SplashContext, using rng: inout G) -> SplashKind {
        let w = trongSo(ctx)
        let kinds = SplashKind.allCases.filter { (w[$0] ?? 0) > 0 }
        guard !kinds.isEmpty else { return SplashKind.allCases.first { $0 != ctx.lanTruoc } ?? .netMuc }
        let total = kinds.reduce(0.0) { $0 + (w[$1] ?? 0) }
        var r = Double.random(in: 0 ..< total, using: &rng)
        for k in kinds {
            r -= w[k] ?? 0
            if r < 0 { return k }
        }
        return kinds[kinds.count - 1]
    }

    public static func chon(_ ctx: SplashContext) -> SplashKind {
        var g = SystemRandomNumberGenerator()
        return chon(ctx, using: &g)
    }
}

/// Chuỗi ngày học liên tiếp tính từ các lần làm bài (mốc thời gian mili-giây).
public enum Streak {
    /// Số ngày liên tiếp kết thúc hôm nay (hoặc hôm qua nếu hôm nay chưa học) có ít nhất một lần làm.
    public static func dem(ts: [Int64], now: Date, calendar: Calendar = .current) -> Int {
        let days = Set(ts.map { calendar.startOfDay(for: Date(timeIntervalSince1970: Double($0) / 1000)) })
        var cursor = calendar.startOfDay(for: now)
        if !days.contains(cursor) {
            guard let y = calendar.date(byAdding: .day, value: -1, to: cursor) else { return 0 }
            cursor = y
        }
        var n = 0
        while days.contains(cursor) {
            n += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return n
    }

    /// Bảy ngày của tuần chứa `now` (thứ Hai trước): true nếu có học.
    public static func tuanNay(ts: [Int64], now: Date, calendar: Calendar = .current) -> [Bool] {
        var cal = calendar
        cal.firstWeekday = 2
        let days = Set(ts.map { cal.startOfDay(for: Date(timeIntervalSince1970: Double($0) / 1000)) })
        guard let start = cal.dateInterval(of: .weekOfYear, for: now)?.start else { return Array(repeating: false, count: 7) }
        return (0..<7).map { i in
            guard let d = cal.date(byAdding: .day, value: i, to: start) else { return false }
            return days.contains(cal.startOfDay(for: d))
        }
    }
}
