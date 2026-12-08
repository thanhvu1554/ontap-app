import Foundation
import Testing
@testable import OnCore

@Suite struct StreamPacerTests {
    private func xaHet(_ p: inout StreamPacer, dt: Double = 1.0 / 60, toiDa: Int = 2000) -> String {
        var out = ""
        var n = 0
        while !p.isDrained, n < toiDa { out += p.tick(dt: dt); n += 1 }
        return out
    }

    @Test func khongNhaKhiRong() {
        var p = StreamPacer()
        #expect(p.tick(dt: 0.016) == "")
        #expect(p.isDrained)
    }

    @Test func nhaDeoTheoKhung() {
        var p = StreamPacer(baseRate: 60)
        p.push("abcdefghijklmnopqrstuvwxyz")
        var frames = 0
        var out = ""
        while !p.isDrained, frames < 1000 {
            let s = p.tick(dt: 1.0 / 60)
            #expect(s.count <= 5)   // không nhả cục lớn khi đệm ngắn
            out += s
            frames += 1
        }
        #expect(out == "abcdefghijklmnopqrstuvwxyz")
        #expect(frames >= 20)
        #expect(p.revealed == out)
    }

    @Test func demDaiNhaNhanhHon() {
        var ngan = StreamPacer()
        ngan.push(String(repeating: "x", count: 30))
        var dai = StreamPacer()
        dai.push(String(repeating: "x", count: 600))
        #expect(dai.currentRate > ngan.currentRate * 3)
        // Đệm 600 ký tự: sau 1 giây đã hiện phần lớn dù tốc độ nền chỉ 60 ký tự/giây.
        var t = 0.0
        while t < 1.0 { _ = dai.tick(dt: 1.0 / 60); t += 1.0 / 60 }
        #expect(dai.revealed.count >= 480)
        var tiep = 0.0
        while !dai.isDrained, tiep < 5 { _ = dai.tick(dt: 1.0 / 60); tiep += 1.0 / 60 }
        #expect(dai.isDrained && tiep < 3)
    }

    @Test func demLaiDonCuc() {
        var p = StreamPacer()
        p.push("Xin chào các bạn, ")
        _ = p.tick(dt: 0.1)
        p.push("hôm nay ôn hàm số bậc hai.")
        var out = p.revealed
        out += xaHet(&p)
        #expect(out == "Xin chào các bạn, hôm nay ôn hàm số bậc hai.")
    }

    @Test func finishXaNhanh() {
        var p = StreamPacer(baseRate: 20, catchUp: 5, flush: 0.25)
        p.push(String(repeating: "a", count: 100))
        p.finish()
        var t = 0.0
        while !p.isDrained, t < 3 { _ = p.tick(dt: 1.0 / 60); t += 1.0 / 60 }
        #expect(t <= 0.4)
        #expect(p.isComplete)
    }

    @Test func nhaVeCuoiTu() {
        var p = StreamPacer(baseRate: 60)
        p.push("hello world again")
        var gioiHan = 0
        var daThayCatGiuaTu = false
        while !p.isDrained, gioiHan < 500 {
            _ = p.tick(dt: 1.0 / 60)
            let r = p.revealed
            if let last = r.last, last != " ", p.pendingCount > 0, let next = Array("hello world again".dropFirst(r.count)).first, next != " " {
                // đang cắt giữa từ: chỉ được phép nếu từ còn dài hơn 4 ký tự phía sau
                let rest = "hello world again".dropFirst(r.count).prefix(while: { $0 != " " })
                if rest.count <= 3 { daThayCatGiuaTu = true }
            }
            gioiHan += 1
        }
        #expect(!daThayCatGiuaTu)
        #expect(p.revealed == "hello world again")
    }

    @Test func flushAll() {
        var p = StreamPacer()
        p.push("abc")
        _ = p.tick(dt: 0.02)
        let rest = p.flushAll()
        #expect(p.revealed == "abc")
        #expect(p.revealed.hasSuffix(rest))
        #expect(p.isDrained)
    }

    @Test func tiengVietCoDau() {
        var p = StreamPacer()
        p.push("Đồ thị hàm số y = ax² đi qua gốc tọa độ ✓")
        p.finish()
        let out = xaHet(&p)
        #expect(out == "Đồ thị hàm số y = ax² đi qua gốc tọa độ ✓")
    }
}
