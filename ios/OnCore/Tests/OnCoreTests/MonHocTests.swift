import Foundation
import Testing
@testable import OnCore

@Suite struct MonHocTests {
    @Test func maTrungThuMucServer() {
        #expect(MonHoc.allCases.map(\.rawValue) == ["toan", "ly", "hoa", "anh"])
        #expect(MonHoc.anh.coCongThuc == false && MonHoc.hoa.coCongThuc)
    }

    @Test func docMonTuIdDe() {
        #expect(MonHoc.tuIdDe("toan-d01") == .toan)
        #expect(MonHoc.tuIdDe("hoa-d12") == .hoa)
        #expect(MonHoc.tuIdDe("d01") == nil)
        #expect(MonHoc.tuIdDe("sinh-d01") == nil)
    }

    @Test func attemptCuKhongCoMonLaToan() throws {
        let json = #"{"ts":1,"ma":"C5.3","cau_id":"7","loai":"TN","dung":true,"giay":3,"che_do":"luyen"}"#
        let a = try OnJSON.decode(Attempt.self, from: Data(json.utf8))
        #expect(a.mon == nil && MonHoc.cua(a) == .toan)
    }

    @Test func attemptGhiMon() throws {
        let a = Attempt(ts: 2, ma: "C1.1", cauId: "x", loai: .TN, dung: false, giay: 1, cheDo: "luyen", mon: "ly")
        let s = String(decoding: try OnJSON.encode(a), as: UTF8.self)
        #expect(s.contains("\"mon\":\"ly\""))
        #expect(MonHoc.cua(try OnJSON.decode(Attempt.self, from: Data(s.utf8))) == .ly)
    }

    @Test func jobLuyenGuiMon() throws {
        let r = JobRequest.luyen(ma: "C2.1", model: nil, mon: "hoa")
        let s = String(decoding: try OnJSON.encode(r), as: UTF8.self)
        #expect(s.contains("\"mon\":\"hoa\""))
    }

    @Test func boiCanhCoMon() throws {
        let b = BoiCanh(ma: "C3.2", cheDo: "dang", mon: "anh")
        let s = String(decoding: try OnJSON.encode(b), as: UTF8.self)
        #expect(s.contains("\"mon\":\"anh\""))
    }
}
