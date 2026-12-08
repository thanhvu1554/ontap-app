import Foundation
import Testing
@testable import OnCore

@Suite struct GraderTests {
    @Test func tn() {
        #expect(Grader.chamTN(chon: "A", dapAn: "A"))
        #expect(Grader.chamTN(chon: " b. ", dapAn: "B"))
        #expect(!Grader.chamTN(chon: "C", dapAn: "D"))
        #expect(!Grader.chamTN(chon: "", dapAn: "D"))
    }

    @Test func dsTungPhan() {
        let y = [YDS(t: "a", d: true, gt: nil, dang: nil), YDS(t: "b", d: true, gt: nil, dang: nil),
                 YDS(t: "c", d: false, gt: nil, dang: nil), YDS(t: "d", d: true, gt: nil, dang: nil)]
        let het = Grader.chamDS(chon: [true, true, false, true], y: y)
        #expect(het.soYDung == 4 && het.dungHet && het.tiLeDiem == 1)
        let ba = Grader.chamDS(chon: [true, true, true, true], y: y)
        #expect(ba.soYDung == 3 && !ba.dungHet && ba.tiLeDiem == 0.5)
        #expect(ba.tungY == [true, true, false, true])
        let hai = Grader.chamDS(chon: [true, nil, nil, true], y: y)
        #expect(hai.soYDung == 2 && hai.tiLeDiem == 0.25 && hai.tungY[1] == nil)
        let mot = Grader.chamDS(chon: [false, false, false, false], y: y)
        #expect(mot.soYDung == 1 && mot.tiLeDiem == 0.1)
        #expect(Grader.chamDS(chon: [], y: y).tiLeDiem == 0)
    }

    @Test func tlnSo() {
        #expect(Grader.chamTLN(nhap: "0,5", dapAn: "0,5"))
        #expect(Grader.chamTLN(nhap: "0.5", dapAn: "0,5"))
        #expect(Grader.chamTLN(nhap: "1/2", dapAn: "0,5"))
        #expect(Grader.chamTLN(nhap: " -2 ", dapAn: "-2"))
        #expect(Grader.chamTLN(nhap: "\u{2212}2", dapAn: "-2"))
        #expect(Grader.chamTLN(nhap: "2", dapAn: "2,0"))
        #expect(!Grader.chamTLN(nhap: "0,33", dapAn: "1/3"))
        #expect(!Grader.chamTLN(nhap: "", dapAn: "0"))
        #expect(!Grader.chamTLN(nhap: "3", dapAn: "4"))
    }

    @Test func tlnNhieuDapAn() {
        #expect(Grader.chamTLN(nhap: "1/2", dapAn: "0,5|1/2"))
        #expect(Grader.chamTLN(nhap: "0,5", dapAn: "1|0,5"))
        #expect(!Grader.chamTLN(nhap: "2", dapAn: "1|0,5"))
    }

    @Test func tlnDinhDangLa() {
        #expect(Grader.chamTLN(nhap: "x=3", dapAn: "3"))
        #expect(Grader.chamTLN(nhap: "$-2$", dapAn: "-2"))
        #expect(Grader.chamTLN(nhap: "-\\frac{1}{2}", dapAn: "-1/2"))
        // Không phải số: so chuỗi đã chuẩn hóa
        #expect(Grader.chamTLN(nhap: "(1;2)", dapAn: "(1;2)"))
        #expect(!Grader.chamTLN(nhap: "(1;3)", dapAn: "(1;2)"))
    }

    @Test func parseSo() {
        #expect(Grader.parseSo("-1,5") == -1.5)
        #expect(Grader.parseSo("3/4") == 0.75)
        #expect(Grader.parseSo("1/0") == nil)
        #expect(Grader.parseSo("abc") == nil)
        #expect(Grader.parseSo("+7") == 7)
    }

    @Test func chamChung() {
        let tl = Cau(id: "t", loai: .TL, dang: "C1.1", muc: "TH", de: "…")
        #expect(Grader.cham(tl, .tln("1")).dung == nil)
        let tn = Cau(id: "1", loai: .TN, dang: "C1.1", muc: "NB", de: "…", pa: ["a", "b", "c", "d"], dapAn: "B")
        #expect(Grader.cham(tn, .tn("B")).dung == true)
        #expect(Grader.cham(tn, .tn("A")).tiLe == 0)
        let tln = Cau(id: "2", loai: .TLN, dang: "C1.1", muc: "TH", de: "…", dapAn: "-3")
        let de = De(id: "d", mon: "toan", ten: "t", thoiGian: 45, diem: ["TN": 0.25, "TLN": 0.5], cauTruc: nil, cau: [tn, tln])
        let tong = Grader.tongDiem(de: de, traLoi: ["1": .tn("B"), "2": .tln("-3")])
        #expect(tong == 0.75)
    }
}
