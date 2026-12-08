import Foundation
import Testing
@testable import OnCore

@Suite struct ModelsTests {
    @Test func giaiMaCauTN() throws {
        let json = #"{"id":"1","loai":"TN","dang":"C2.3","muc":"NB","de":"Cho $A$…","pa":["a","b","c","d"],"dap_an":"A","loi_giai":"Vẽ trục số"}"#
        let c = try OnJSON.decode(Cau.self, from: Data(json.utf8))
        #expect(c.loai == .TN && c.dapAn == "A" && c.loiGiai == "Vẽ trục số" && c.pa?.count == 4)
    }

    @Test func giaiMaCauDS() throws {
        let json = #"{"id":"8","loai":"DS","dang":"C5.8","muc":"TH","de":"Xét","y":[{"t":"a)","d":true,"gt":"x","dang":"C5.2"},{"t":"b)","d":false,"gt":"y"}],"loi_giai":"…"}"#
        let c = try OnJSON.decode(Cau.self, from: Data(json.utf8))
        #expect(c.y?.count == 2 && c.y?[0].d == true && c.y?[1].dang == nil)
    }

    @Test func maHoaAttemptSnakeCase() throws {
        let a = Attempt(ts: 1765200000000, deId: "toan-d01", ma: "C5.3", cauId: "7", loai: .TN, dung: true, diem: nil, giay: 31.5, cheDo: "de")
        let s = String(decoding: try OnJSON.encode(a), as: UTF8.self)
        #expect(s.contains("\"de_id\":\"toan-d01\""))
        #expect(s.contains("\"cau_id\":\"7\""))
        #expect(s.contains("\"che_do\":\"de\""))
        #expect(s.contains("\"loai\":\"TN\""))
        let back = try OnJSON.decode(Attempt.self, from: Data(s.utf8))
        #expect(back == a)
    }

    @Test func baiSGKLaMang() throws {
        let json = #"{"so":"I","tap":1,"ten":"Mệnh đề","bai":[[1,"Mệnh đề"],[2,"Tập hợp"]]}"#
        let c = try OnJSON.decode(ChuongSGK.self, from: Data(json.utf8))
        #expect(c.bai == [BaiSGK(so: 1, ten: "Mệnh đề"), BaiSGK(so: 2, ten: "Tập hợp")])
    }

    @Test func giaiMaHealthVaModels() throws {
        let h = try OnJSON.decode(Health.self, from: Data(#"{"ok":true,"ver":"1.0.0","bundle_etag":"\"b-3f2a\"","claude":{"ok":true,"busy":false,"queue":0,"warm":1},"mem_mb":{"free":410,"total":787},"ky_thi":"2027-01-05"}"#.utf8))
        #expect(h.claude?.warm == 1 && h.memMb?.free == 410 && h.kyThi == "2027-01-05")
        let m = try OnJSON.decode(ModelsResponse.self, from: Data(#"{"chat":[{"id":"sonnet-medium","ten":"Sonnet","model":"sonnet","effort":"medium","mac_dinh":true}],"ra_de":[{"id":"haiku-high","ten":"Haiku"}],"nap":[]}"#.utf8))
        #expect(m.chat[0].macDinh == true && m.raDe[0].id == "haiku-high")
    }

    @Test func giaiMaChat() throws {
        let c = try OnJSON.decode(ChatSummary.self, from: Data(#"{"id":"c_ab12","tieu_de":"Hàm số","cap_nhat":1765200000000,"model":"sonnet-medium","boi_canh":{"ma":"C5.3"}}"#.utf8))
        #expect(c.boiCanh?.ma == "C5.3" && c.capNhat == 1765200000000)
        let d = try OnJSON.decode(ChatChiTiet.self, from: Data(#"{"id":"c_ab12","tin":[{"id":"m1","vai":"user","noi_dung":"Hi","ts":1,"anh":["u_x.jpg"]},{"id":"m2","vai":"bot","noi_dung":"Chào"}]}"#.utf8))
        #expect(d.tin.count == 2 && d.tin[1].laBot && d.tin[0].anh == ["u_x.jpg"])
    }

    /// Gói mẫu thật (sinh từ dữ liệu Ontap): bảo đảm kiểu Swift giải mã được dữ liệu thật.
    @Test func giaiMaGoiMau() throws {
        let url = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("On/Resources/mock-bundle.json")
        let data = try Data(contentsOf: url)
        let goi = try OnJSON.decode(GoiDuLieu.self, from: data)
        #expect(goi.mon == "toan")
        #expect(goi.chuongSapXep.first == "C1" && goi.chuongSapXep.last == "C12")
        #expect(goi.kienthuc["C5"]?.dang.isEmpty == false)
        #expect(goi.tenDang("C5.3") != nil)
        #expect(goi.chuongTrongTam != nil)
        #expect(!goi.cauThat.isEmpty)
        #expect(goi.mucLuc.chuong.count >= 10)
    }
}
