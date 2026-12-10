import Foundation
import Testing
@testable import OnCore

@Suite struct OnLaiTests {
    private var lich: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Ho_Chi_Minh")!
        return c
    }
    /// 8 giờ sáng ngày thứ `n` của tháng 12/2026 (7/12 là thứ Hai).
    private func d(_ n: Int, gio: Int = 8) -> Date {
        lich.date(from: DateComponents(year: 2026, month: 12, day: n, hour: gio))!
    }
    private func l(_ n: Int, _ dung: Bool?, _ id: String = "x", gio: Int = 8) -> LanLam {
        LanLam(ts: Int64(d(n, gio: gio).timeIntervalSince1970 * 1000), ma: "C5.3", cauId: id, dung: dung)
    }
    private func han(_ g: [LanLam], _ n: Int) -> [String] { OnLai.denHan(g, now: d(n), lich: lich).map(\.cauId) }

    @Test func saiThiMaiGapLai() {
        #expect(han([l(7, false, gio: 23)], 7).isEmpty)
        #expect(han([l(7, false, gio: 23)], 8) == ["x"])
        #expect(han([l(7, true)], 20).isEmpty)
        #expect(han([l(7, nil)], 20).isEmpty)
    }

    @Test func dungNgayTrongHomThiChuaTinh() {
        #expect(han([l(7, false), l(7, true, gio: 9)], 8) == ["x"])
    }

    @Test func gianDanRoiThuoc() {
        var g = [l(7, false), l(8, true)]
        #expect(han(g, 10).isEmpty)
        #expect(han(g, 11) == ["x"])
        g.append(l(11, true))
        #expect(han(g, 17).isEmpty)
        #expect(han(g, 18) == ["x"])
        g.append(l(18, true))
        #expect(han(g, 31).isEmpty)
        g.append(l(19, false))
        #expect(han(g, 20) == ["x"])
    }

    @Test func cauChuaOnDungTruoc() {
        let g = [l(1, false, "a"), l(2, true, "a"), l(6, false, "b")]
        #expect(han(g, 9) == ["b", "a"])
    }

    @Test func demDeTrongTuan() {
        let de = (0..<5).map { l(8, true, "toan-d01:TN\($0)") }
        let deCu = (0..<5).map { l(6, true, "toan-d02:TN\($0)") }   // Chủ nhật tuần trước
        let on = [l(9, true, "toan-d01:TN1"), l(9, true, "C5.3-L1", gio: 9)]
        #expect(TuanDe.dem(deCu + de + on, now: d(10), lich: lich) == 1)
    }
}
