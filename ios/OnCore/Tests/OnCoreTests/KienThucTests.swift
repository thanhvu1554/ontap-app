import Foundation
import Testing
@testable import OnCore

@Suite struct KienThucTests {
    private func goiMau() throws -> GoiDuLieu {
        let json = #"""
        {"etag":"e","mon":"toan","meta":{"ten":"Toán"},"muc_luc":{"chuong":[]},
         "pham_vi":{"chuong":{"C5":{"muc":"trong_tam","trong_so":1}},"ngoai_khung":{"C5.n1":"ngoai"}},
         "taxonomy":{"C5":{"ten":"Hàm bậc hai","dang":[{"ma":"C5.1","ten":"Tìm đỉnh parabol"},{"ma":"C5.2","ten":"Xác định dấu a, b, c"},
                     {"ma":"C5.3","ten":"Giá trị lớn nhất, nhỏ nhất"},{"ma":"C5.n1","ten":"Xét dấu tam thức"}]}},
         "tan_suat":{},
         "kienthuc":{"C5":{"cd":"C5","ten":"Hàm bậc hai","dang":[
            {"id":"C5.2","ten":"Xác định dấu a, b, c","cach_lam":["Dấu $b$: dùng $x_I=-\\dfrac{b}{2a}$."],
             "tu_duy":["Nhận dạng: đề cho đồ thị parabol.","Hướng nghĩ: bề lõm cho dấu $a$."]}]}},
         "tom_tat":{"C5":{"cd":"C5","dang":[{"ma":"C5.1","hang":"vang"},{"ma":"C5.3","hang":"vang"},{"ma":"C5.2","hang":"dong"}]}},
         "cau_that":[],"de":[],"luyen":{}}
        """#
        return try OnJSON.decode(GoiDuLieu.self, from: Data(json.utf8))
    }

    @Test func tachBuocTheoCauNgoaiCongThuc() {
        let g = "$x_1+x_2=-\\dfrac{b}{a}=2$ nên $b=-2a>0$ (vì $a<0$). Giao Oy nằm trên O nên $c>0$. Kết luận: $b>0$, $c>0$."
        let b = KienThucTrinhBay.tachBuoc(g)
        #expect(b.count == 3)
        #expect(b[1] == "Giao Oy nằm trên O nên $c>0$.")
        #expect(KienThucTrinhBay.laKetLuan(b[2]))
    }

    @Test func tachBuocKhongCatTrongCongThucVaSoThapPhan() {
        let g = "Ta có $x = 2.5$. Vậy $S = 3{,}5$ m."
        let b = KienThucTrinhBay.tachBuoc(g)
        #expect(b == ["Ta có $x = 2.5$.", "Vậy $S = 3{,}5$ m."])
    }

    @Test func tachBuocGopMauNgan() {
        let b = KienThucTrinhBay.tachBuoc("$n=30$. Tích lũy: $4;\\ 11;\\ 20$.")
        #expect(b.count == 1)
        #expect(KienThucTrinhBay.tachBuoc("").count == 1)
    }

    @Test func congThucNoiBatRutTuCachLam() throws {
        let g = try goiMau()
        let d = try #require(g.kienthuc["C5"]?.dang.first)
        #expect(KienThucTrinhBay.congThucNoiBat(d) == ["$x_I=-\\dfrac{b}{2a}$"])
        #expect(KienThucTrinhBay.tuDuy(d, "Nhận dạng") == "đề cho đồ thị parabol.")
        #expect(KienThucTrinhBay.tachNhan("Bẫy: quên $a\\ne0$").nhan == "Bẫy")
        #expect(KienThucTrinhBay.tachNhan("không nhãn").nhan == nil)
    }

    @Test func congThucTrongBoDolaThoat() {
        #expect(KienThucTrinhBay.congThucTrong("Giá \\$5 và $a=b$ rồi $$c$$") == ["a=b"])
    }

    @Test func timDangBoDauVaTheoMa() throws {
        let g = try goiMau()
        #expect(g.timDang("c5.2").first == "C5.2")
        #expect(g.timDang("gia tri lon nhat").first == "C5.3")
        #expect(g.timDang("đỉnh").first == "C5.1")
        #expect(g.timDang("parabol").contains("C5.2")) // chỉ có trong phần kiến thức của C5.2 và tên C5.1
        #expect(g.timDang("   ").isEmpty)
        #expect(g.timDang("xyzzy").isEmpty)
        #expect(TimKiem.chuan("Đồ thị  $y=ax^2$") == "do thi y ax 2")
    }

    @Test func dangKeTrongChuong() throws {
        let g = try goiMau()
        let k = g.dangKe("C5.2")
        #expect(k.truoc == "C5.1" && k.sau == "C5.3")
        let v = g.dangKe("C5.1", chiVang: true)
        #expect(v.truoc == nil && v.sau == "C5.3")
        #expect(g.dangKe("C9.9").truoc == nil)
    }

    @Test func sapXepUuTienDangVangLenTruocNgoaiCuoi() throws {
        let g = try goiMau()
        let ds = ["C5.n1", "C5.2", "C5.1", "C5.3"]
        let r = DangYeu.sapXep(ds, goi: g, tienDo: TienDo())
        #expect(r.last == "C5.n1")
        #expect(Set(r.prefix(2)) == ["C5.1", "C5.3"])
        #expect(r[2] == "C5.2")
    }

    @Test func docLatexThanhLoi() {
        #expect(LoiDoc.doc("$x^2-4=0$") == "x bình phương trừ 4 bằng 0")
        #expect(LoiDoc.doc("Đỉnh $x_I=-\\dfrac{b}{2a}$.") == "Đỉnh x I bằng trừ b trên 2a.")
        #expect(LoiDoc.doc("@trap Quên $a\\ne 0$") == "Bẫy: Quên a khác 0")
        #expect(LoiDoc.doc("**Đề.** $\\sqrt{x}\\ge 1$") == "Đề. căn x lớn hơn hoặc bằng 1")
    }
}
