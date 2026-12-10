import SwiftUI

/// Bộ icon riêng của app, vẽ tay bằng đường path kiểu SVG trên lưới 24×24 (nét bút bi tròn đầu).
/// Không dùng SF Symbols: icon hệ thống làm app giống mọi app khác.
///
/// Dùng: `Ico(.kienThuc)`, `Ico(.de, size: 20, weight: .semibold)`, hoặc `Ico(sf: "doc.text")` khi tên đến từ chỗ cũ
/// (tên SF không có trong bộ thì rơi về Image(systemName:) để không vỡ giao diện).
/// Màu theo `foregroundStyle` như chữ. Cỡ co giãn theo Dynamic Type.
enum IcoTen: String, CaseIterable, Sendable {
    // điều hướng
    case chevronRight, chevronLeft, chevronDown, chevronUpDown, menu, house, settings, arrowUpRight, arrowUpDown, undo, refresh, share
    // trạng thái
    case check, xmark, plus, star, starFill, starSlash, seal, checkCircle, xCircle, minusCircle, question, alert, warning, wifiSlash, flame, bolt, flag, timer
    // học
    case kienThuc, luyen, de, taoDe, maTran, nap, camera, photo, chat, pencil, eraser, bulb, wand, stairs, grid2, stack, quote, listNumber, tray, trash, play, eyeSlash, hand, server
    // nghe nói, thao tác
    case speaker, nhac, mic, waveform, eye, stop, arrowUp, circle, sparkles, minus, deleteLeft, copy, contrast
    // môn
    case toan, ly, hoa, anh, ngoaiNgu

    /// Đổi tên SF Symbol cũ sang icon tự vẽ.
    init?(sf: String) {
        switch sf {
        case "chevron.right": self = .chevronRight
        case "chevron.left": self = .chevronLeft
        case "chevron.down": self = .chevronDown
        case "chevron.up.chevron.down": self = .chevronUpDown
        case "line.3.horizontal": self = .menu
        case "house": self = .house
        case "gearshape": self = .settings
        case "arrow.up.right": self = .arrowUpRight
        case "arrow.up.arrow.down": self = .arrowUpDown
        case "arrow.uturn.backward", "arrow.uturn.down": self = .undo
        case "arrow.triangle.2.circlepath", "arrow.counterclockwise": self = .refresh
        case "square.and.arrow.up": self = .share
        case "checkmark": self = .check
        case "xmark": self = .xmark
        case "plus": self = .plus
        case "star": self = .star
        case "star.fill": self = .starFill
        case "star.slash": self = .starSlash
        case "checkmark.seal", "checkmark.seal.fill": self = .seal
        case "checkmark.circle", "checkmark.circle.fill": self = .checkCircle
        case "xmark.circle", "xmark.circle.fill": self = .xCircle
        case "minus.circle": self = .minusCircle
        case "questionmark.circle": self = .question
        case "exclamationmark.circle", "exclamationmark": self = .alert
        case "exclamationmark.triangle": self = .warning
        case "wifi.slash", "wifi.exclamationmark": self = .wifiSlash
        case "flame.fill", "flame": self = .flame
        case "bolt.fill", "bolt": self = .bolt
        case "flag.fill", "flag": self = .flag
        case "timer": self = .timer
        case "book.closed", "text.book.closed", "book": self = .kienThuc
        case "scope": self = .luyen
        case "doc.text": self = .de
        case "pencil.and.list.clipboard": self = .taoDe
        case "square.grid.3x3": self = .maTran
        case "camera.viewfinder": self = .nap
        case "camera": self = .camera
        case "photo", "photo.on.rectangle": self = .photo
        case "bubble.left", "bubble.left.and.text.bubble.right", "bubble.left.and.text.bubble.right.fill": self = .chat
        case "pencil", "pencil.and.scribble", "square.and.pencil": self = .pencil
        case "eraser", "pencil.slash": self = .eraser
        case "lightbulb": self = .bulb
        case "wand.and.stars", "wand.and.sparkles": self = .wand
        case "stairs": self = .stairs
        case "square.grid.2x2": self = .grid2
        case "rectangle.stack": self = .stack
        case "quote.opening": self = .quote
        case "list.number": self = .listNumber
        case "tray.and.arrow.down": self = .tray
        case "trash": self = .trash
        case "play.fill", "play": self = .play
        case "eye.slash": self = .eyeSlash
        case "hand.raised": self = .hand
        case "internaldrive": self = .server
        case "speaker.wave.1", "speaker.wave.2", "speaker.wave.2.fill", "speaker.wave.3.fill": self = .speaker
        case "mic.fill", "mic": self = .mic
        case "music.note": self = .nhac
        case "waveform": self = .waveform
        case "eye": self = .eye
        case "stop.fill": self = .stop
        case "arrow.up": self = .arrowUp
        case "circle": self = .circle
        case "sparkles": self = .sparkles
        case "minus": self = .minus
        case "delete.left": self = .deleteLeft
        case "doc.on.doc": self = .copy
        case "circle.lefthalf.filled": self = .contrast
        case "arrow.counterclockwise.circle.fill", "arrow.counterclockwise.circle": self = .refresh
        case "function": self = .toan
        case "atom": self = .ly
        case "testtube.2": self = .hoa
        case "textformat.abc": self = .anh
        case "globe.asia.australia": self = .ngoaiNgu
        default: return nil
        }
    }

    /// Nét vẽ (stroke) và phần tô (fill) của icon, toạ độ trên lưới 24.
    var glyph: IcoGlyph {
        switch self {
        case .chevronRight: return IcoGlyph(.p("M9 5.5 L15.5 12 L9 18.5"))
        case .chevronLeft: return IcoGlyph(.p("M15 5.5 L8.5 12 L15 18.5"))
        case .chevronDown: return IcoGlyph(.p("M5.5 9 L12 15.5 L18.5 9"))
        case .chevronUpDown: return IcoGlyph(.p("M8 9.5 L12 5.5 L16 9.5 M8 14.5 L12 18.5 L16 14.5"))
        // Ba vạch dài ngắn khác nhau, như dòng chữ trong vở.
        case .menu: return IcoGlyph(.p("M4 7 H20 M4 12 H14 M4 17 H17"))
        case .house: return IcoGlyph(.p("M4 10.5 L12 4 L20 10.5 M6.5 8.7 V20 H17.5 V8.7 M10 20 V14.5 H14 V20"))
        // Cài đặt: hai thanh trượt, không dùng bánh răng.
        case .settings: return IcoGlyph(.p("M4 7 H11 M15 7 H20 M4 17 H7 M11 17 H20"), .c(13, 7, 2), .c(9, 17, 2))
        case .arrowUpRight: return IcoGlyph(.p("M7 17 L17 7 M9 7 H17 V15"))
        case .arrowUpDown: return IcoGlyph(.p("M8 19 V5 M4.5 8.5 L8 5 L11.5 8.5 M16 5 V19 M12.5 15.5 L16 19 L19.5 15.5"))
        case .undo: return IcoGlyph(.p("M9 6 L4.5 10.5 L9 15 M4.5 10.5 H14.5 C17.3 10.5 19.5 12.7 19.5 15.5 C19.5 18.3 17.3 20 14.5 20 H11"))
        case .refresh: return IcoGlyph(.p("M19.5 11.5 C19.2 7.4 16 4.5 12 4.5 C9.3 4.5 7 5.9 5.7 8 M4.5 12.5 C4.8 16.6 8 19.5 12 19.5 C14.7 19.5 17 18.1 18.3 16 M5 4 V8.3 H9.3 M19 20 V15.7 H14.7"))
        case .share: return IcoGlyph(.p("M12 3.5 V14.5 M8 7.5 L12 3.5 L16 7.5 M7.5 10.5 H6 C5.2 10.5 4.5 11.2 4.5 12 V19 C4.5 19.8 5.2 20.5 6 20.5 H18 C18.8 20.5 19.5 19.8 19.5 19 V12 C19.5 11.2 18.8 10.5 18 10.5 H16.5"))

        case .check: return IcoGlyph(.p("M4.5 12.5 L9.5 17.5 L19.5 6.5"))
        case .xmark: return IcoGlyph(.p("M6.5 6.5 L17.5 17.5 M17.5 6.5 L6.5 17.5"))
        case .plus: return IcoGlyph(.p("M12 5 V19 M5 12 H19"))
        case .star: return IcoGlyph(.p(Self.sao))
        case .starFill: return IcoGlyph(stroke: [.p(Self.sao)], fill: [.p(Self.sao)])
        case .starSlash: return IcoGlyph(.p(Self.sao), .p("M4 4 L20 20"))
        // Dấu "đạt" của cô: vòng tròn đóng dấu + tích.
        case .seal: return IcoGlyph(.c(12, 12, 8.5), .p("M8 12.3 L10.8 15 L16 9.3"))
        case .checkCircle: return IcoGlyph(.c(12, 12, 8.5), .p("M8 12.3 L10.8 15 L16 9.3"))
        case .xCircle: return IcoGlyph(.c(12, 12, 8.5), .p("M9 9 L15 15 M15 9 L9 15"))
        case .minusCircle: return IcoGlyph(.c(12, 12, 8.5), .p("M8 12 H16"))
        case .question:
            return IcoGlyph(stroke: [.c(12, 12, 8.5), .p("M9.6 9.6 C9.6 8.2 10.7 7.2 12 7.2 C13.3 7.2 14.4 8.2 14.4 9.5 C14.4 11.3 12 11.5 12 13.5")],
                            fill: [.c(12, 16.6, 1)])
        case .alert: return IcoGlyph(stroke: [.c(12, 12, 8.5), .p("M12 7.5 V13")], fill: [.c(12, 16.3, 1)])
        case .warning: return IcoGlyph(stroke: [.p("M12 4 L21 19.5 H3 Z"), .p("M12 9.5 V14")], fill: [.c(12, 16.8, 1)])
        case .wifiSlash:
            return IcoGlyph(stroke: [.p("M3.5 9.5 C8.3 5.5 15.7 5.5 20.5 9.5 M6.5 13 C9.6 10.6 14.4 10.6 17.5 13 M9.5 16.3 C11 15.2 13 15.2 14.5 16.3 M4 4 L20 20")],
                            fill: [.c(12, 19, 1)])
        case .flame:
            // Ngọn lửa: viền ngoài hai lưỡi (nét), lõi lửa nhỏ tô đặc ở đáy — đọc ra lửa chứ không ra giọt nước.
            let ngoai = "M12 21.5 C7.9 21.5 5 18.7 5 15 C5 11.2 7.8 9.2 8.6 5.6 C9 3.9 8.8 2.8 8.6 2.2 C12.6 3.9 15.2 7.3 15 11.2 C16 10.6 16.6 9.5 16.7 8.2 C18.3 10 19 12.4 19 15 C19 18.7 16.1 21.5 12 21.5 Z"
            let loi = "M12 21.5 C10.2 21.5 9 20.2 9 18.6 C9 16.6 10.6 15.6 11.2 13.3 C13.4 14.6 15 16.4 15 18.6 C15 20.2 13.8 21.5 12 21.5 Z"
            return IcoGlyph(stroke: [.p(ngoai)], fill: [.p(loi)])
        case .bolt:
            let b = "M13.5 3 L5.5 13.5 H11.5 L10.5 21 L18.5 10.5 H12.5 Z"
            return IcoGlyph(stroke: [.p(b)], fill: [.p(b)])
        case .flag:
            let co = "M5.5 4.5 C9 3 11.5 6 15 5 C16.5 4.6 17.5 4.2 18.5 3.8 V13 C17.5 13.4 16.5 13.8 15 14.2 C11.5 15.2 9 12.2 5.5 13.7 Z"
            return IcoGlyph(stroke: [.p("M5.5 21 V4"), .p(co)], fill: [.p(co)])
        case .timer: return IcoGlyph(.c(12, 13.5, 7), .p("M12 13.5 V9.5 M10 3.5 H14 M18 7 L19.5 5.5"))

        // Vở mở, trang trái có hai dòng kẻ.
        case .kienThuc:
            return IcoGlyph(.p("M3 5.8 C5.8 4.8 9 5 12 6.8 C15 5 18.2 4.8 21 5.8 V18.8 C18.2 17.8 15 18 12 19.8 C9 18 5.8 17.8 3 18.8 Z M12 6.8 V19.8"),
                            .p("M6 9.6 C7.3 9.4 8.4 9.6 9.5 10.1 M6 13.1 C7.3 12.9 8.4 13.1 9.5 13.6"))
        // Bia và mũi tên cắm vào tâm: luyện cho trúng dạng.
        case .luyen: return IcoGlyph(.c(11, 13, 7.5), .c(11, 13, 3.2), .p("M11 13 L19.5 4.5 M16.5 4.5 H19.5 V7.5"))
        // Tờ đề gấp góc.
        case .de: return IcoGlyph(.p("M6 3.5 H14.5 L18.5 7.5 V20.5 H6 Z M14.5 3.5 V7.5 H18.5 M9 12 H15.5 M9 15.5 H13"))
        case .taoDe: return IcoGlyph(.p("M11 20.5 H5 V3.5 H15 V9 M8 8 H12 M8 11.5 H10.5"), .p("M12.5 20 L13 17 L18.3 11.7 L20.8 14.2 L15.5 19.5 Z"))
        // Ma trận: lưới 3×3, ba ô tô đậm như ô "hay ra".
        case .maTran:
            let o: [(CGFloat, CGFloat)] = [(4, 4), (9.75, 4), (15.5, 4), (4, 9.75), (9.75, 9.75), (15.5, 9.75), (4, 15.5), (9.75, 15.5), (15.5, 15.5)]
            let all = o.map { IcoPrim.r($0.0, $0.1, 4.5, 4.5, 1.2) }
            return IcoGlyph(stroke: all, fill: [all[0], all[4], all[6]])
        case .nap:
            return IcoGlyph(.p("M4 8.5 V6 C4 4.9 4.9 4 6 4 H8.5 M15.5 4 H18 C19.1 4 20 4.9 20 6 V8.5 M20 15.5 V18 C20 19.1 19.1 20 18 20 H15.5 M8.5 20 H6 C4.9 20 4 19.1 4 18 V15.5"),
                            .c(12, 12, 3.5))
        case .camera:
            return IcoGlyph(.p("M3.5 8.5 C3.5 7.4 4.4 6.5 5.5 6.5 H7.5 L9 4.5 H15 L16.5 6.5 H18.5 C19.6 6.5 20.5 7.4 20.5 8.5 V17.5 C20.5 18.6 19.6 19.5 18.5 19.5 H5.5 C4.4 19.5 3.5 18.6 3.5 17.5 Z"),
                            .c(12, 13, 3.6))
        case .photo: return IcoGlyph(.r(3.5, 5, 17, 14, 2), .p("M3.5 16 L9 11 L13.5 15 L16 12.5 L20.5 16.5"), .c(15.5, 9, 1.5))
        case .chat:
            return IcoGlyph(stroke: [.p("M4 6.5 C4 5.4 4.9 4.5 6 4.5 H18 C19.1 4.5 20 5.4 20 6.5 V14.5 C20 15.6 19.1 16.5 18 16.5 H10.5 L6.5 20 V16.5 H6 C4.9 16.5 4 15.6 4 14.5 Z")],
                            fill: [.c(8.5, 10.5, 1), .c(12, 10.5, 1), .c(15.5, 10.5, 1)])
        case .pencil: return IcoGlyph(.p("M4 20 L5 15.5 L15.5 5 C16.3 4.2 17.7 4.2 18.5 5 L19 5.5 C19.8 6.3 19.8 7.7 19 8.5 L8.5 19 Z M14 6.5 L17.5 10"))
        case .eraser:
            return IcoGlyph(.p("M8.5 19.5 L3.8 14.8 C3.1 14.1 3.1 12.9 3.8 12.2 L12.2 3.8 C12.9 3.1 14.1 3.1 14.8 3.8 L20.2 9.2 C20.9 9.9 20.9 11.1 20.2 11.8 L12.5 19.5 Z M8.5 19.5 H20.5 M9 7 L17 15"))
        case .bulb: return IcoGlyph(.p("M9 17.5 H15 M10 20.5 H14 M9 17.5 C9 15 6 13.8 6 10 C6 6.7 8.7 4 12 4 C15.3 4 18 6.7 18 10 C18 13.8 15 15 15 17.5"))
        case .wand: return IcoGlyph(.p("M4 20 L15 9 M13.5 7.5 L16.5 10.5"), .p("M18 3 V6 M16.5 4.5 H19.5 M7 4 V6 M6 5 H8 M19 13 V15 M18 14 H20"))
        case .stairs: return IcoGlyph(.p("M3.5 20 H8 V15.5 H12.5 V11 H17 V6.5 H20.5"))
        case .grid2: return IcoGlyph(.r(4, 4, 7, 7, 1.5), .r(13, 4, 7, 7, 1.5), .r(4, 13, 7, 7, 1.5), .r(13, 13, 7, 7, 1.5))
        case .stack: return IcoGlyph(.r(4, 8.5, 16, 11.5, 2), .p("M6.5 5.5 H17.5"))
        case .quote: return IcoGlyph(.p("M10 7 C6.5 7.5 5 10 5 13 V17 H10 V12.5 H7 M19 7 C15.5 7.5 14 10 14 13 V17 H19 V12.5 H16"))
        case .listNumber:
            return IcoGlyph(.p("M10 6.5 H20 M10 12 H20 M10 17.5 H20"),
                            .p("M4.5 5.5 L6 4.8 V8.5 M4.3 11 C4.6 10.3 5.9 10.2 6.3 11 C6.6 11.7 4.3 13.2 4.3 13.2 H6.6 M4.3 16.2 H6.4 L5.2 17.5 C6.2 17.4 6.8 18 6.6 18.7 C6.3 19.5 4.9 19.6 4.3 19"))
        case .tray:
            return IcoGlyph(.p("M4 13.5 V18 C4 19.1 4.9 20 6 20 H18 C19.1 20 20 19.1 20 18 V13.5 H15.5 C15.5 15.4 13.9 17 12 17 C10.1 17 8.5 15.4 8.5 13.5 H4 M12 3.5 V12 M8.5 8.5 L12 12 L15.5 8.5"))
        case .trash: return IcoGlyph(.p("M4.5 6.5 H19.5 M9.5 6.5 V4.5 H14.5 V6.5 M6.5 6.5 L7.5 20 H16.5 L17.5 6.5 M10 10.5 V16 M14 10.5 V16"))
        case .play:
            let t = "M8 5.5 V18.5 L18.5 12 Z"
            return IcoGlyph(stroke: [.p(t)], fill: [.p(t)])
        case .eyeSlash:
            return IcoGlyph(.p("M3 12 C5.5 7.5 8.5 5.5 12 5.5 C15.5 5.5 18.5 7.5 21 12 C18.5 16.5 15.5 18.5 12 18.5 C8.5 18.5 5.5 16.5 3 12 Z M4 4 L20 20"), .c(12, 12, 3))
        case .hand:
            return IcoGlyph(.p("M8 13 V6.5 C8 5.7 8.7 5 9.5 5 C10.3 5 11 5.7 11 6.5 V11 M11 5.5 C11 4.7 11.7 4 12.5 4 C13.3 4 14 4.7 14 5.5 V11 M14 6.5 C14 5.7 14.7 5 15.5 5 C16.3 5 17 5.7 17 6.5 V14 C17 18 14.5 20.5 11.5 20.5 C9 20.5 7.6 19.2 6.5 17.3 L4.6 14 C4.1 13.2 4.4 12.3 5.2 12 C5.9 11.7 6.6 12 7 12.6 L8 14"))
        case .server: return IcoGlyph(stroke: [.r(3.5, 6, 17, 12, 2.5), .p("M3.5 13 H20.5")], fill: [.c(16.5, 15.6, 0.9)])

        case .speaker: return IcoGlyph(.p("M4 9.5 H7.5 L12 5.5 V18.5 L7.5 14.5 H4 Z M15.5 9 C16.6 10.6 16.6 13.4 15.5 15 M18 6.5 C20.3 9.6 20.3 14.4 18 17.5"))
        case .nhac: return IcoGlyph(stroke: [.p("M9.5 17 V5.5 L18.5 4 V15.5"), .c(7, 17, 2.5), .c(16, 15.5, 2.5)], fill: [.c(7, 17, 2.5), .c(16, 15.5, 2.5)])
        case .mic: return IcoGlyph(.r(9, 3.5, 6, 11, 3), .p("M5.5 11.5 C5.5 15.1 8.4 18 12 18 C15.6 18 18.5 15.1 18.5 11.5 M12 18 V21"))
        case .waveform: return IcoGlyph(.p("M4 10.5 V13.5 M7.5 7.5 V16.5 M11 4.5 V19.5 M14.5 8 V16 M18 10 V14 M21 11.3 V12.7"))
        case .eye: return IcoGlyph(.p("M3 12 C5.5 7.5 8.5 5.5 12 5.5 C15.5 5.5 18.5 7.5 21 12 C18.5 16.5 15.5 18.5 12 18.5 C8.5 18.5 5.5 16.5 3 12 Z"), .c(12, 12, 3))
        case .stop: return IcoGlyph(stroke: [.r(6.5, 6.5, 11, 11, 2.5)], fill: [.r(6.5, 6.5, 11, 11, 2.5)])
        case .arrowUp: return IcoGlyph(.p("M12 19.5 V4.5 M6 10.5 L12 4.5 L18 10.5"))
        case .circle: return IcoGlyph(.c(12, 12, 8.5))
        // Lấp lánh: một sao bốn cánh lớn, một nhỏ.
        case .sparkles:
            let lon = "M10 4 C10.6 8.2 11.8 9.4 16 10 C11.8 10.6 10.6 11.8 10 16 C9.4 11.8 8.2 10.6 4 10 C8.2 9.4 9.4 8.2 10 4 Z"
            let nho = "M17.5 14.5 C17.8 16.4 18.4 17 20.3 17.3 C18.4 17.6 17.8 18.2 17.5 20.1 C17.2 18.2 16.6 17.6 14.7 17.3 C16.6 17 17.2 16.4 17.5 14.5 Z"
            return IcoGlyph(stroke: [.p(lon), .p(nho)], fill: [.p(lon), .p(nho)])
        case .minus: return IcoGlyph(.p("M5 12 H19"))
        case .deleteLeft: return IcoGlyph(.p("M9 5.5 H19 C19.8 5.5 20.5 6.2 20.5 7 V17 C20.5 17.8 19.8 18.5 19 18.5 H9 L3.5 12 Z M11.5 9.5 L16 14 M16 9.5 L11.5 14"))
        case .copy: return IcoGlyph(.r(8.5, 8.5, 11.5, 11.5, 2), .p("M15.5 5.5 V5.8 C15.5 4.8 14.7 4 13.7 4 H6 C5 4 4 5 4 6 V13.7 C4 14.7 4.8 15.5 5.8 15.5"))
        case .contrast: return IcoGlyph(stroke: [.c(12, 12, 8.5)], fill: [.p("M12 3.5 C7.3 3.5 3.5 7.3 3.5 12 C3.5 16.7 7.3 20.5 12 20.5 Z")])

        // Toán: parabol và chấm đỉnh, dấu hiệu riêng của app.
        case .toan: return IcoGlyph(stroke: [.p("M4 5.5 C7 21.5 17 21.5 20 5.5")], fill: [.c(12, 17.5, 1.8)])
        // Lí: con lắc.
        case .ly: return IcoGlyph(.p("M5 4 H19 M12 4 L15.6 14.6"), .c(16.4, 16.8, 2.4), .p("M7.6 15.4 C9 17 10.4 17.8 12 18"))
        // Hóa: bình tam giác có vạch chất lỏng và bọt.
        case .hoa:
            return IcoGlyph(stroke: [.p("M9.5 3.5 H14.5 M10.5 3.5 V9.5 L5 18.5 C4.4 19.6 5.1 20.5 6.3 20.5 H17.7 C18.9 20.5 19.6 19.6 19 18.5 L13.5 9.5 V3.5 M7.3 15 H16.7")],
                            fill: [.c(11, 17.6, 0.9), .c(14.2, 17.1, 0.7)])
        // Anh: chữ A cạnh ba dòng chữ.
        case .anh: return IcoGlyph(.p("M3.5 19 L8.5 5 L13.5 19 M5.4 14 H11.6 M16 11 H20.5 M16 15 H20.5 M16 19 H20.5"))
        case .ngoaiNgu: return IcoGlyph(.c(12, 12, 8.5), .e(12, 12, 3.6, 8.5), .p("M3.5 12 H20.5 M5 7.5 H19 M5 16.5 H19"))
        }
    }

    private static let sao = "M12 3.5 L14.6 8.9 L20.5 9.6 L16.1 13.6 L17.3 19.5 L12 16.6 L6.7 19.5 L7.9 13.6 L3.5 9.6 L9.4 8.9 Z"
}

/// Một nét: path SVG (lệnh tuyệt đối M L H V C Q Z), tròn, elip, chữ nhật bo góc.
enum IcoPrim: Sendable {
    case p(String)
    case c(CGFloat, CGFloat, CGFloat)
    case e(CGFloat, CGFloat, CGFloat, CGFloat)
    case r(CGFloat, CGFloat, CGFloat, CGFloat, CGFloat)

    func add(to path: inout Path) {
        switch self {
        case .p(let d): SVGPath.add(d, to: &path)
        case let .c(x, y, r): path.addEllipse(in: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
        case let .e(x, y, rx, ry): path.addEllipse(in: CGRect(x: x - rx, y: y - ry, width: rx * 2, height: ry * 2))
        case let .r(x, y, w, h, r): path.addRoundedRect(in: CGRect(x: x, y: y, width: w, height: h), cornerSize: CGSize(width: r, height: r), style: .continuous)
        }
    }
}

struct IcoGlyph: Sendable {
    var stroke: [IcoPrim]
    var fill: [IcoPrim] = []

    init(stroke: [IcoPrim], fill: [IcoPrim] = []) {
        self.stroke = stroke
        self.fill = fill
    }

    init(_ prims: IcoPrim...) {
        self.stroke = prims
    }
}

/// Bộ đọc path SVG tối giản (chỉ lệnh tuyệt đối), đủ cho các icon vẽ tay ở trên.
enum SVGPath {
    static func add(_ d: String, to path: inout Path) {
        var tokens: [String] = []
        var cur = ""
        for ch in d {
            if ch.isLetter {
                if !cur.isEmpty { tokens.append(cur); cur = "" }
                tokens.append(String(ch))
            } else if ch == " " || ch == "," {
                if !cur.isEmpty { tokens.append(cur); cur = "" }
            } else if ch == "-" && !cur.isEmpty {
                tokens.append(cur); cur = "-"
            } else {
                cur.append(ch)
            }
        }
        if !cur.isEmpty { tokens.append(cur) }

        var i = 0
        var cmd: Character = "M"
        var p = CGPoint.zero
        func num() -> CGFloat {
            guard i < tokens.count, let v = Double(tokens[i]) else { i += 1; return 0 }
            i += 1
            return CGFloat(v)
        }
        while i < tokens.count {
            if let c = tokens[i].first, c.isLetter {
                cmd = c
                i += 1
                if c == "Z" || c == "z" { path.closeSubpath(); continue }
            }
            switch cmd {
            case "M":
                p = CGPoint(x: num(), y: num()); path.move(to: p)
                cmd = "L"  // các cặp số sau M là L
            case "L": p = CGPoint(x: num(), y: num()); path.addLine(to: p)
            case "H": p.x = num(); path.addLine(to: p)
            case "V": p.y = num(); path.addLine(to: p)
            case "C":
                let c1 = CGPoint(x: num(), y: num()), c2 = CGPoint(x: num(), y: num())
                p = CGPoint(x: num(), y: num()); path.addCurve(to: p, control1: c1, control2: c2)
            case "Q":
                let c1 = CGPoint(x: num(), y: num())
                p = CGPoint(x: num(), y: num()); path.addQuadCurve(to: p, control: c1)
            default: i += 1
            }
        }
    }
}

private struct IcoShape: Shape {
    let prims: [IcoPrim]
    func path(in rect: CGRect) -> Path {
        var p = Path()
        for x in prims { x.add(to: &p) }
        let k = min(rect.width, rect.height) / 24
        return p.applying(CGAffineTransform(translationX: rect.minX, y: rect.minY).scaledBy(x: k, y: k))
    }
}

/// Icon vẽ tay. `size` là cỡ khung (pt, ở cỡ chữ mặc định), co giãn theo Dynamic Type.
struct Ico: View {
    private let ten: IcoTen?
    private let sf: String
    var size: CGFloat
    var weight: Font.Weight
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1

    init(_ ten: IcoTen, size: CGFloat = 17, weight: Font.Weight = .regular) {
        self.ten = ten
        self.sf = ""
        self.size = size
        self.weight = weight
    }

    init(sf: String, size: CGFloat = 17, weight: Font.Weight = .regular) {
        self.ten = IcoTen(sf: sf)
        self.sf = sf
        self.size = size
        self.weight = weight
    }

    private var net: CGFloat {
        switch weight {
        case .ultraLight, .thin, .light: return 1.4
        case .regular: return 1.75
        case .medium: return 1.95
        case .semibold: return 2.15
        default: return 2.4
        }
    }

    var body: some View {
        let s = size * scale
        if let ten {
            if ThemeState.shared.laVuon {
                IcoPixelShape(o: IcoPixel.o(ten)).fill().frame(width: s, height: s).accessibilityHidden(true)
            } else {
            let g = ten.glyph
            ZStack {
                IcoShape(prims: g.stroke)
                    .stroke(style: StrokeStyle(lineWidth: s / 24 * net, lineCap: .round, lineJoin: .round))
                if !g.fill.isEmpty { IcoShape(prims: g.fill).fill() }
            }
            .frame(width: s, height: s)
            .accessibilityHidden(true)
            }
        } else {
            Image(systemName: sf).font(.system(size: s * 0.82, weight: weight))
        }
    }
}
