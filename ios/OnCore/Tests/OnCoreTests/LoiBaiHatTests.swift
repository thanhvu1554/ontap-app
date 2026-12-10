import Foundation
import Testing
@testable import OnCore

@Suite struct LoiBaiHatTests {
    @Test func lrc() {
        let d = LoiBaiHat.doc("[ar:Ai đó]\n[00:12.50] Câu một\n[01:02.00][00:20.00]Câu hai\n\n[00:15.00]\n")
        #expect(d.map(\.t) == [12.5, 15, 20, 62])
        #expect(d.map(\.chu) == ["Câu một", "", "Câu hai", "Câu hai"])
    }

    @Test func chuTron() {
        let d = LoiBaiHat.doc("Câu một\r\n\r\n[Điệp khúc]\nCâu hai")
        #expect(d.map(\.chu) == ["Câu một", "[Điệp khúc]", "Câu hai"])
        #expect(LoiBaiHat.viTri(d, 10) == -1)
    }

    @Test func viTri() {
        let d = LoiBaiHat.doc("[00:10.00]a\n[00:20.00]b")
        #expect(LoiBaiHat.viTri(d, 5) == -1)
        #expect(LoiBaiHat.viTri(d, 10) == 0)
        #expect(LoiBaiHat.viTri(d, 99) == 1)
    }

    @Test func gonTen() {
        #expect(LoiBaiHat.gonTen("Bài A (feat. B) [Live]") == "Bài A")
        #expect(LoiBaiHat.gonTen("Bài A - Remastered 2011") == "Bài A")
        #expect(LoiBaiHat.gonTen("(Không tên)") == "(Không tên)")
    }
}
