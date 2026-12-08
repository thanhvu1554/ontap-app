import Foundation
import Testing
@testable import OnCore

/// Bộ sinh số giả ngẫu nhiên có hạt giống (SplitMix64) để test lặp lại được.
struct SplitMix: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state &+= 0x9E3779B97F4A7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58476D1CE4E5B9
        z = (z ^ (z >> 27)) &* 0x94D049BB133111EB
        return z ^ (z >> 31)
    }
}

@Suite struct SplashTests {
    private var cal: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        return c
    }

    private func ngay(_ y: Int, _ m: Int, _ d: Int, gio: Int = 9) -> Date {
        cal.date(from: DateComponents(year: y, month: m, day: d, hour: gio))!
    }

    @Test func buoiTrongNgay() {
        #expect(BuoiTrongNgay(gio: 6) == .sang)
        #expect(BuoiTrongNgay(gio: 13) == .chieu)
        #expect(BuoiTrongNgay(gio: 19) == .toi)
        #expect(BuoiTrongNgay(gio: 23) == .khuya)
        #expect(BuoiTrongNgay(gio: 2) == .khuya)
        #expect(BuoiTrongNgay(gio: 5) == .sang)
        #expect(BuoiTrongNgay(gio: 22) == .khuya)
    }

    @Test func ngayConLai() {
        let thi = ngay(2027, 1, 5, gio: 7)
        #expect(SplashContext(now: ngay(2026, 12, 8, gio: 22), kyThi: thi, streak: 0, lanTruoc: nil, calendar: cal).ngayConLai == 28)
        #expect(SplashContext(now: ngay(2027, 1, 5, gio: 23), kyThi: thi, streak: 0, lanTruoc: nil, calendar: cal).ngayConLai == 0)
        #expect(SplashContext(now: ngay(2027, 1, 6), kyThi: thi, streak: 0, lanTruoc: nil, calendar: cal).ngayConLai == nil)
        #expect(SplashContext(now: ngay(2027, 1, 6), kyThi: nil, streak: 0, lanTruoc: nil, calendar: cal).ngayConLai == nil)
    }

    @Test func khongLapLanTruoc() {
        var rng = SplitMix(state: 42)
        for k in SplashKind.allCases {
            let ctx = SplashContext(now: ngay(2026, 12, 8), kyThi: ngay(2027, 1, 5), streak: 3, lanTruoc: k, calendar: cal)
            for _ in 0..<200 {
                let chon = SplashPicker.chon(ctx, using: &rng)
                #expect(chon != k)
            }
        }
    }

    @Test func gancKyThiUuTienDemNgay() {
        var rng = SplitMix(state: 7)
        let ctx = SplashContext(now: ngay(2027, 1, 3), kyThi: ngay(2027, 1, 5), streak: 0, lanTruoc: nil, calendar: cal)
        var dem = 0
        for _ in 0..<1000 where SplashPicker.chon(ctx, using: &rng) == .demNgay { dem += 1 }
        #expect(dem > 300)   // trọng số 4 trên tổng ~8,2
    }

    @Test func khongCoNgayThiThiKhongDemNgay() {
        var rng = SplitMix(state: 3)
        let ctx = SplashContext(now: ngay(2027, 1, 20), kyThi: ngay(2027, 1, 5), streak: 5, lanTruoc: nil, calendar: cal)
        for _ in 0..<300 {
            let chon = SplashPicker.chon(ctx, using: &rng)
            #expect(chon != .demNgay)
        }
    }

    @Test func chuoiNgayChiHayKhiCoStreak() {
        var rng = SplitMix(state: 11)
        let hai = SplashContext(now: ngay(2026, 12, 8), kyThi: ngay(2027, 1, 5), streak: 0, lanTruoc: nil, calendar: cal)
        var dem0 = 0
        for _ in 0..<2000 where SplashPicker.chon(hai, using: &rng) == .chuoiNgay { dem0 += 1 }
        let co = SplashContext(now: ngay(2026, 12, 8), kyThi: ngay(2027, 1, 5), streak: 6, lanTruoc: nil, calendar: cal)
        var dem6 = 0
        for _ in 0..<2000 where SplashPicker.chon(co, using: &rng) == .chuoiNgay { dem6 += 1 }
        #expect(dem6 > dem0 * 3)
    }

    @Test func streak() {
        let now = ngay(2026, 12, 8, gio: 20)
        func ts(_ d: Date) -> Int64 { Int64(d.timeIntervalSince1970 * 1000) }
        let lam = [ts(ngay(2026, 12, 8, gio: 8)), ts(ngay(2026, 12, 7, gio: 22)), ts(ngay(2026, 12, 6, gio: 9)), ts(ngay(2026, 12, 3))]
        #expect(Streak.dem(ts: lam, now: now, calendar: cal) == 3)
        // Hôm nay chưa học: tính từ hôm qua.
        #expect(Streak.dem(ts: Array(lam.dropFirst()), now: now, calendar: cal) == 2)
        #expect(Streak.dem(ts: [], now: now, calendar: cal) == 0)
        // Bỏ một ngày thì chuỗi gãy.
        #expect(Streak.dem(ts: [ts(ngay(2026, 12, 8)), ts(ngay(2026, 12, 6))], now: now, calendar: cal) == 1)
    }

    @Test func tuanNay() {
        // 8/12/2026 là thứ Ba.
        let now = ngay(2026, 12, 8)
        func ts(_ d: Date) -> Int64 { Int64(d.timeIntervalSince1970 * 1000) }
        let t = Streak.tuanNay(ts: [ts(ngay(2026, 12, 7)), ts(ngay(2026, 12, 8))], now: now, calendar: cal)
        #expect(t == [true, true, false, false, false, false, false])
    }
}
