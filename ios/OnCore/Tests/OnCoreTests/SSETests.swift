import Foundation
import Testing
@testable import OnCore

@Suite struct SSETests {
    @Test func motSuKien() {
        var p = SSEParser()
        let ev = p.feed("id: 3\nevent: delta\ndata: {\"t\":\"xin\"}\n\n")
        #expect(ev == [SSEEvent(id: 3, event: "delta", data: "{\"t\":\"xin\"}")])
        #expect(p.lastEventID == 3)
    }

    @Test func chiaNhoTungByte() {
        var p = SSEParser()
        var out: [SSEEvent] = []
        for b in Array("id: 1\nevent: start\ndata: {}\n\nid: 2\nevent: delta\ndata: {\"t\":\"a\"}\n\n".utf8) {
            if let e = p.feed(byte: b) { out.append(e) }
        }
        #expect(out.map(\.id) == [1, 2])
        #expect(out.map(\.event) == ["start", "delta"])
    }

    @Test func pingVaCRLF() {
        var p = SSEParser()
        let ev = p.feed(": ping\r\n\r\nid: 5\r\nevent: done\r\ndata: {}\r\n\r\n")
        #expect(ev.count == 1)
        #expect(ev[0].id == 5 && ev[0].event == "done")
        #expect(p.lastEventID == 5)
    }

    @Test func nhieuDongData() {
        var p = SSEParser()
        let ev = p.feed("data: a\ndata: b\n\n")
        #expect(ev == [SSEEvent(id: nil, event: "message", data: "a\nb")])
    }

    @Test func tiengVietNguyenVen() {
        var p = SSEParser()
        // Cắt giữa ký tự UTF-8 nhiều byte: bộ parse gom theo dòng nên vẫn đúng.
        let bytes = Array("event: delta\ndata: {\"t\":\"Hàm số ơ\"}\n\n".utf8)
        var out: [SSEEvent] = []
        for chunk in [bytes[0..<22], bytes[22...]] { out += p.feed(Data(chunk)) }
        #expect(out.count == 1)
        #expect(out[0].data.contains("Hàm số ơ"))
    }

    @Test func nhanLaiVoiLastEventID() {
        var p = SSEParser(lastEventID: 9)
        #expect(p.lastEventID == 9)
        _ = p.feed("id: 10\nevent: delta\ndata: {}\n\n")
        #expect(p.lastEventID == 10)
        // Sự kiện không có id giữ nguyên lastEventID.
        _ = p.feed("event: think\ndata: {}\n\n")
        #expect(p.lastEventID == 10)
    }

    @Test func giaiMaSuKien() {
        let delta = StreamEvent.decode(SSEEvent(id: 1, event: "delta", data: #"{"t":"Chào"}"#))
        #expect(delta == .delta("Chào"))
        let start = StreamEvent.decode(SSEEvent(id: 0, event: "start", data: #"{"turn_id":"t_9","chat_id":"c_1","model":"sonnet"}"#))
        #expect(start == .start(turnID: "t_9", chatID: "c_1", model: "sonnet"))
        let card = StreamEvent.decode(SSEEvent(id: 2, event: "card", data: #"{"kind":"dang","id":"C5.3"}"#))
        #expect(card == .card(kind: "dang", id: "C5.3"))
        let done = StreamEvent.decode(SSEEvent(id: 3, event: "done", data: #"{"tin_id":"m5","giay":4.2}"#))
        #expect(done == .done(tinID: "m5", giay: 4.2, ketQua: nil))
        #expect(done.ketThuc)
        let err = StreamEvent.decode(SSEEvent(id: 4, event: "error", data: #"{"loi":"Hết giờ","ma":"timeout"}"#))
        #expect(err == .error(loi: "Hết giờ", ma: "timeout"))
        let prog = StreamEvent.decode(SSEEvent(id: 5, event: "progress", data: #"{"buoc":"Kiểm đáp số","phan_tram":60}"#))
        #expect(prog == .progress(buoc: "Kiểm đáp số", phanTram: 60))
        #expect(StreamEvent.decode(SSEEvent(event: "queue", data: #"{"vi_tri":2}"#)) == .queue(viTri: 2))
        #expect(StreamEvent.decode(SSEEvent(event: "weird", data: "x")) == .other(name: "weird"))
    }
}
