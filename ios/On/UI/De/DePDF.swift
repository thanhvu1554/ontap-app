import OnCore
import SwiftUI
import UIKit
import WebKit

// Xuất PDF đề để in: dựng HTML đề (web/de_in.html + de_in.js, KaTeX trong gói) trong WKWebView ẩn,
// chờ công thức + phông xong, phân trang A4 bằng UIPrintPageRenderer rồi mở share sheet (In, Lưu vào Tệp, Zalo).

// MARK: - Kiểu xuất

enum DePDFKieu: String, CaseIterable, Identifiable, Sendable {
    case de, dapAn, caHai

    var id: String { rawValue }

    var nhan: String {
        switch self {
        case .de: return "Đề"
        case .dapAn: return "Đáp án + lời giải"
        case .caHai: return "Cả hai"
        }
    }

    var icon: String {
        switch self {
        case .de: return "doc.text"
        case .dapAn: return "checkmark.seal"
        case .caHai: return "doc.on.doc"
        }
    }

    /// (kiểu trong de_in.js, hậu tố tên file)
    var phan: [(kieu: String, hauTo: String)] {
        switch self {
        case .de: return [("de", "_De")]
        case .dapAn: return [("dapAn", "_DapAn")]
        case .caHai: return [("de", "_De"), ("dapAn", "_DapAn")]
        }
    }
}

enum DePDFLoi: LocalizedError {
    case khongCoCuaSo, hetGio, webChet, rong
    case trang(String)

    var errorDescription: String? {
        switch self {
        case .khongCoCuaSo: return "Không dựng được trang in (không có cửa sổ)."
        case .hetGio: return "Dựng trang in quá lâu. Thử lại."
        case .webChet: return "Trang in bị hệ điều hành đóng giữa chừng. Thử lại."
        case .rong: return "Trang in rỗng, không có gì để xuất."
        case .trang(let m): return m.isEmpty ? "Lỗi khi dựng trang in." : "Lỗi khi dựng trang in: \(m)"
        }
    }
}

// MARK: - Khổ giấy

/// A4 = 595×842 pt, lề ~2 cm (57 pt); chân trang 26 pt nằm trong vùng in.
enum DePDFTrang {
    static let paper = CGRect(x: 0, y: 0, width: 595.2, height: 841.8)
    static let vung = CGRect(x: 57, y: 51, width: 481.2, height: 841.8 - 51 - 48)
    static let chan: CGFloat = 26
}

/// Vẽ "Trang n/N" ở chân; nội dung do print formatter của WKWebView vẽ.
private final class DePrintRenderer: UIPrintPageRenderer {
    override var paperRect: CGRect { DePDFTrang.paper }
    override var printableRect: CGRect { DePDFTrang.vung }

    override init() {
        super.init()
        footerHeight = DePDFTrang.chan
    }

    override func drawFooterForPage(at pageIndex: Int, in footerRect: CGRect) {
        let text = "Trang \(pageIndex + 1)/\(max(numberOfPages, 1))" as NSString
        let attrs: [NSAttributedString.Key: Any] = [
            .font: UIFont(name: "TimesNewRomanPSMT", size: 11) ?? UIFont.systemFont(ofSize: 11),
            .foregroundColor: UIColor.black
        ]
        let size = text.size(withAttributes: attrs)
        text.draw(at: CGPoint(x: footerRect.midX - size.width / 2, y: footerRect.midY - size.height / 2), withAttributes: attrs)
    }
}

// MARK: - Dựng PDF

private struct DePDFPayload: Encodable {
    let de: De
    let kieu: String
}

/// Một lần xuất: một WKWebView ẩn (gắn ngoài màn hình vì WebKit chỉ chạy rAF và phân trang khi nằm trong cửa sổ).
@MainActor
private final class DePDFRenderer {
    private let page = WebPage(name: "de_in")
    private var cho: CheckedContinuation<Void, any Error>?
    private var timeout: Task<Void, Never>?

    init() {
        page.onMessage = { [weak self] body in
            guard let self else { return }
            switch body["type"] as? String {
            case "rendered": self.xong(nil)
            case "error": self.xong(DePDFLoi.trang(body["message"] as? String ?? ""))
            default: break
            }
        }
        page.onReload = { [weak self] in self?.xong(DePDFLoi.webChet) }
    }

    func gan() throws {
        let window = UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .flatMap { $0.windows }
            .first(where: { $0.isKeyWindow })
        guard let window else { throw DePDFLoi.khongCoCuaSo }
        let v = page.webView
        v.frame = CGRect(x: -6000, y: 0, width: DePDFTrang.paper.width, height: DePDFTrang.paper.height)
        v.isUserInteractionEnabled = false
        v.scrollView.isScrollEnabled = false
        v.overrideUserInterfaceStyle = .light
        window.insertSubview(v, at: 0)
    }

    func dong() {
        xong(DePDFLoi.webChet)
        page.onMessage = nil
        page.onReload = nil
        page.webView.removeFromSuperview()
    }

    private func xong(_ loi: (any Error)?) {
        timeout?.cancel()
        timeout = nil
        guard let c = cho else { return }
        cho = nil
        if let loi { c.resume(throwing: loi) } else { c.resume() }
    }

    private func veTrang(_ de: De, kieu: String) async throws {
        let js = "deIn.render(\(WebPage.literal(DePDFPayload(de: de, kieu: kieu))))"
        try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, any Error>) in
            cho = c
            timeout = Task { [weak self] in
                try? await Task.sleep(for: .seconds(30))
                if Task.isCancelled { return }
                self?.xong(DePDFLoi.hetGio)
            }
            page.call(js)   // xếp hàng tới khi trang báo ready
        }
    }

    func pdf(de: De, kieu: String, tieuDe: String) async throws -> Data {
        try await veTrang(de, kieu: kieu)
        try? await Task.sleep(for: .milliseconds(250))   // cho bố cục ổn định sau rAF
        let pr = DePrintRenderer()
        pr.addPrintFormatter(page.webView.viewPrintFormatter(), startingAtPageAt: 0)
        let n = pr.numberOfPages
        guard n > 0 else { throw DePDFLoi.rong }
        pr.prepare(forDrawingPages: NSRange(location: 0, length: n))
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = [kCGPDFContextTitle as String: tieuDe, kCGPDFContextCreator as String: "Ôn"]
        let renderer = UIGraphicsPDFRenderer(bounds: DePDFTrang.paper, format: format)
        return renderer.pdfData { ctx in
            for i in 0..<n {
                ctx.beginPage()
                pr.drawPage(at: i, in: ctx.pdfContextBounds)
            }
        }
    }
}

// MARK: - Điều khiển (trạng thái cho giao diện)

@MainActor @Observable
final class DePDFXuat {
    private(set) var dangTao = false
    private(set) var dangLam = "Đang tạo PDF…"
    var loi: String?
    private(set) var chia: [URL] = []
    var hienChia = false

    /// `de` đã có sẵn (đang ở màn làm bài) thì dùng luôn; chưa có thì tải như LamBaiSession (mạng, rồi bản lưu).
    func xuat(_ kieu: DePDFKieu, deID: String, de: De?, model: AppModel) async {
        guard !dangTao else { return }
        dangTao = true
        dangLam = "Đang tạo PDF…"
        loi = nil
        defer { dangTao = false }
        do {
            let d: De
            if let de { d = de } else { d = try await LamBaiSession.layDe(deID, model: model) }
            chia = try await Self.tao(d, kieu)
            hienChia = true
            Haptics.ok()
        } catch {
            loi = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            Haptics.fail()
        }
    }

    /// Bản Word (công thức sửa được trong Word) do máy chủ dựng, cùng mẫu với bản in trên laptop.
    func xuatWord(_ kieu: DePDFKieu, deID: String, model: AppModel) async {
        guard !dangTao else { return }
        dangTao = true
        dangLam = "Đang tạo Word…"
        loi = nil
        defer { dangTao = false }
        do {
            let mon = (MonHoc.tuIdDe(deID) ?? model.mon).rawValue
            let api = DeKit.shared.api(for: model)
            let base = (try? await LamBaiSession.layDe(deID, model: model)).map(Self.tenFile) ?? deID
            let fm = FileManager.default
            let dir = fm.temporaryDirectory.appendingPathComponent("DeWord", isDirectory: true)
            try? fm.removeItem(at: dir)
            try fm.createDirectory(at: dir, withIntermediateDirectories: true)
            var urls: [URL] = []
            for p in kieu.phan {
                let data = try await api.docx(id: deID, mon: mon, kieu: p.kieu == "de" ? "de" : "dapan")
                let url = dir.appendingPathComponent(base + p.hauTo + ".docx")
                try data.write(to: url, options: .atomic)
                urls.append(url)
            }
            chia = urls
            hienChia = true
            Haptics.ok()
        } catch {
            loi = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
            Haptics.fail()
        }
    }

    private static func tao(_ de: De, _ kieu: DePDFKieu) async throws -> [URL] {
        let fm = FileManager.default
        let dir = fm.temporaryDirectory.appendingPathComponent("DePDF", isDirectory: true)
        try? fm.removeItem(at: dir)
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let base = tenFile(de)
        let r = DePDFRenderer()
        defer { r.dong() }
        try r.gan()
        var urls: [URL] = []
        for p in kieu.phan {
            let data = try await r.pdf(de: de, kieu: p.kieu, tieuDe: de.ten)
            let url = dir.appendingPathComponent(base + p.hauTo + ".pdf")
            try data.write(to: url, options: .atomic)
            urls.append(url)
        }
        return urls
    }

    /// Tên đề không dấu, an toàn cho tên file (Zalo, Tệp).
    static func tenFile(_ de: De) -> String {
        let bo = de.ten
            .replacingOccurrences(of: "đ", with: "d")
            .replacingOccurrences(of: "Đ", with: "D")
            .folding(options: .diacriticInsensitive, locale: nil)
        let sach = String(bo.map { ($0.isLetter || $0.isNumber) ? $0 : Character("_") })
        let gon = sach.split(separator: "_", omittingEmptySubsequences: true).joined(separator: "_")
        let cat = String(gon.prefix(60))
        return cat.isEmpty ? de.id : cat
    }
}

// MARK: - Giao diện

/// Nút "Xuất file": PDF (tạo ngay trên máy) hoặc Word (máy chủ dựng), mỗi loại Đề / Đáp án + lời giải / Cả hai.
/// Dùng cùng `.dePDF(xuat)` ở màn chứa nó.
struct XuatPDFMenu: View {
    let xuat: DePDFXuat
    let model: AppModel
    let deID: String
    var de: De?

    var body: some View {
        Menu {
            Section("PDF: in hoặc gửi ngay") {
                ForEach(DePDFKieu.allCases) { k in
                    Button {
                        Haptics.tap()
                        Task { await xuat.xuat(k, deID: deID, de: de, model: model) }
                    } label: { Label { Text(k.nhan) } icon: { Ico(sf: k.icon) } }
                }
            }
            Section("Word: sửa được, công thức chuẩn") {
                ForEach(DePDFKieu.allCases) { k in
                    Button {
                        Haptics.tap()
                        Task { await xuat.xuatWord(k, deID: deID, model: model) }
                    } label: { Label { Text("Word: " + k.nhan) } icon: { Ico(sf: k.icon) } }
                }
            }
        } label: {
            if xuat.dangTao {
                ProgressView()
            } else {
                Label { Text("Xuất PDF") } icon: { Ico(.share) }.labelStyle(.iconOnly)
            }
        }
        .disabled(xuat.dangTao)
        .accessibilityLabel("Xuất PDF hoặc Word")
    }
}

private struct DePDFChiaSe: UIViewControllerRepresentable {
    let urls: [URL]

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: urls, applicationActivities: nil)
    }

    func updateUIViewController(_ uiViewController: UIActivityViewController, context: Context) {}
}

private struct DePDFPresenter: ViewModifier {
    @Bindable var xuat: DePDFXuat

    func body(content: Content) -> some View {
        content
            .overlay {
                if xuat.dangTao {
                    ZStack {
                        Color.black.opacity(0.25).ignoresSafeArea()
                        VStack(spacing: Space.s) {
                            ProgressView()
                            Text(xuat.dangLam)
                                .font(TypeScale.callout)
                                .foregroundStyle(Palette.ink)
                        }
                        .padding(Space.l)
                        .background(Palette.card, in: RoundedRectangle(cornerRadius: Radius.card, style: .continuous))
                    }
                    .transition(.opacity)
                }
            }
            .animation(Motion.smooth, value: xuat.dangTao)
            .sheet(isPresented: $xuat.hienChia) {
            Group {
                DePDFChiaSe(urls: xuat.chia)
                    .presentationDetents([.medium, .large])
                    .ignoresSafeArea()
            }
            .presentationCornerRadius(ThemeState.shared.laVuon ? 0 : nil)
            .kieuGiaoDien()
        }
            .alert("Không xuất được tệp", isPresented: Binding(
                get: { xuat.loi != nil },
                set: { if !$0 { xuat.loi = nil } }
            )) {
                Button("Đóng", role: .cancel) {}
            } message: {
                Text(xuat.loi ?? "")
            }
    }
}

extension View {
    /// Gắn trạng thái đang tạo, share sheet và báo lỗi của `DePDFXuat` vào màn.
    func dePDF(_ xuat: DePDFXuat) -> some View { modifier(DePDFPresenter(xuat: xuat)) }
}
