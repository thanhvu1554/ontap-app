import Foundation
import Testing
@testable import OnCore

@Suite struct ProgressTests {
    private func lan(_ ma: String, _ n: Int, dung: Bool?, ts: Int64 = 0) -> [LanLam] {
        (0..<n).map { LanLam(ts: ts + Int64($0), ma: ma, cauId: "\(ma)-\($0)-\(ts)", dung: dung) }
    }

    @Test func thanhThaoTheoCuaSo() {
        var td = TienDo()
        for l in lan("C5.3", 5, dung: true) { td.them(l) }
        let st = td.thongKe("C5.3")
        #expect(st.lan == 5 && st.dung == 5 && st.daThanhThao)
        #expect(td.thongKe("C5.4").muc == .chuaHoc)
    }

    @Test func lamItChuaTinhLaThanhThao() {
        var td = TienDo()
        for l in lan("C5.3", 2, dung: true) { td.them(l) }
        let st = td.thongKe("C5.3")
        #expect(!st.daThanhThao)
        #expect(abs(st.thanhThao - 0.4) < 1e-9)
    }

    @Test func tlChuaChamKhongTinh() {
        var td = TienDo()
        for l in lan("C5.3", 3, dung: nil) { td.them(l) }
        #expect(td.thongKe("C5.3").lan == 0)
    }

    @Test func cuaSoChiLayMuoiLanGanNhat() {
        var td = TienDo()
        for l in lan("C5.3", 10, dung: false, ts: 0) { td.them(l) }
        for l in lan("C5.3", 10, dung: true, ts: 100) { td.them(l) }
        let st = td.thongKe("C5.3")
        #expect(st.lan == 10 && st.dung == 10 && st.tong == 20)
    }

    @Test func gopBoTrung() {
        var td = TienDo()
        let a = Attempt(ts: 5, ma: "C5.3", cauId: "x", loai: .TN, dung: true, giay: 3, cheDo: "dang")
        td.them(a)
        td.gop([a, Attempt(ts: 6, ma: "C5.3", cauId: "y", loai: .TN, dung: false, giay: 3, cheDo: "dang")])
        #expect(td.ghi.count == 2)
    }

    private func goiMau() throws -> GoiDuLieu {
        let json = #"""
        {"etag":"e","mon":"toan","meta":{"ten":"Toán"},"muc_luc":{"chuong":[]},
         "pham_vi":{"chuong":{"C1":{"muc":"cu","trong_so":0.25},"C5":{"muc":"trong_tam","trong_so":1}},"ngoai_khung":{"C5.n1":"ngoai"}},
         "taxonomy":{"C1":{"ten":"Mệnh đề","dang":[{"ma":"C1.1","ten":"a"}]},
                     "C5":{"ten":"Hàm bậc hai","dang":[{"ma":"C5.1","ten":"b"},{"ma":"C5.2","ten":"c"},{"ma":"C5.n1","ten":"d"}]}},
         "tan_suat":{"C5.1":{"de_that":3,"tong":4}},
         "kienthuc":{},
         "tom_tat":{"C5":{"cd":"C5","dang":[{"ma":"C5.1","hang":"vang","hang_chuong":"vang","chot":["x"]},{"ma":"C5.2","hang":"dong","hang_chuong":"dong"}]}},
         "cau_that":[],"de":[],"luyen":{}}
        """#
        return try OnJSON.decode(GoiDuLieu.self, from: Data(json.utf8))
    }

    @Test func dangYeuUuTienVangVaBoNgoai() throws {
        let g = try goiMau()
        #expect(g.laVang("C5.1") && !g.laVang("C5.2") && g.soDangVang("C5") == 1)
        let r = DangYeu.chon(goi: g, tienDo: TienDo(), gioiHan: 10)
        #expect(r.first?.ma == "C5.1")
        #expect(!r.contains(where: { $0.ma == "C5.n1" }))
        #expect(r.contains(where: { $0.ma == "C1.1" }))
    }

    @Test func dangDaThanhThaoKhongDuocChon() throws {
        let g = try goiMau()
        var td = TienDo()
        for l in lan("C5.1", 6, dung: true) { td.them(l) }
        let r = DangYeu.chon(goi: g, tienDo: td, gioiHan: 10)
        #expect(!r.contains(where: { $0.ma == "C5.1" }))
        #expect(r.first?.ma == "C5.2")
    }

    @Test func jobLuyenMaHoa() throws {
        let j = JobRequest.luyen(ma: "C5.3", model: "haiku-high", soCau: 6)
        let s = String(decoding: try OnJSON.encode(j), as: UTF8.self)
        #expect(s.contains("\"loai\":\"luyen\"") && s.contains("\"so_cau\":6") && s.contains("\"loai_cau\":[\"TN\",\"TLN\"]"))
        #expect(!s.contains("khung"))
    }
}
