import UniformTypeIdentifiers
import PDFKit
import Foundation
import UIKit

/// Ảnh đính kèm: nén còn cạnh dài 1600 px, JPEG 0,8 (PROTOCOL §4); thumbnail nhỏ để hiện trong transcript.
struct PreparedImage: Sendable {
    /// Dữ liệu gửi lên: JPEG đã thu nhỏ, hoặc nguyên tệp PDF/Word.
    var jpeg: Data
    var thumbJPEG: Data
    var kieu = "image/jpeg"
    var ten: String?

    var thumbDataURL: String { "data:image/jpeg;base64," + thumbJPEG.base64EncodedString() }
}

enum ImageTools {
    static let toiDaTep = 30 * 1024 * 1024
    static let docx = UTType("org.openxmlformats.wordprocessingml.document") ?? .data

    /// Tệp chọn từ app Tệp: ảnh thì thu nhỏ như ảnh chụp; PDF/Word giữ nguyên, thumbnail là trang đầu / thẻ tên tệp.
    static func prepareFile(_ url: URL) -> PreparedImage? {
        let mo = url.startAccessingSecurityScopedResource()
        defer { if mo { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url), data.count <= toiDaTep else { return nil }
        let ext = url.pathExtension.lowercased()
        let ten = url.lastPathComponent
        if ext == "pdf" || data.starts(with: Array("%PDF-".utf8)) {
            let anh = PDFDocument(data: data)?.page(at: 0)?.thumbnail(of: CGSize(width: 360, height: 480), for: .mediaBox)
            let thumb = (anh ?? theTep(ten, mau: .systemRed)).jpegData(compressionQuality: 0.7) ?? Data()
            return PreparedImage(jpeg: data, thumbJPEG: thumb, kieu: "application/pdf", ten: ten)
        }
        if ext == "docx" {
            let thumb = theTep(ten, mau: .systemBlue).jpegData(compressionQuality: 0.8) ?? Data()
            return PreparedImage(jpeg: data, thumbJPEG: thumb,
                                 kieu: "application/vnd.openxmlformats-officedocument.wordprocessingml.document", ten: ten)
        }
        return prepare(data)
    }

    /// Thẻ thay thumbnail cho tệp không có ảnh xem trước: nhãn loại tệp + tên.
    private static func theTep(_ ten: String, mau: UIColor) -> UIImage {
        let size = CGSize(width: 240, height: 300)
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 2
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            UIColor(white: 0.97, alpha: 1).setFill()
            ctx.fill(CGRect(origin: .zero, size: size))
            mau.setFill()
            UIBezierPath(roundedRect: CGRect(x: 60, y: 60, width: 120, height: 64), cornerRadius: 12).fill()
            let duoi = (ten as NSString).pathExtension.uppercased()
            let p = NSMutableParagraphStyle()
            p.alignment = .center
            p.lineBreakMode = .byTruncatingMiddle
            (duoi as NSString).draw(in: CGRect(x: 60, y: 74, width: 120, height: 40), withAttributes: [
                .font: UIFont.systemFont(ofSize: 30, weight: .bold), .foregroundColor: UIColor.white, .paragraphStyle: p])
            (ten as NSString).draw(in: CGRect(x: 16, y: 160, width: 208, height: 100), withAttributes: [
                .font: UIFont.systemFont(ofSize: 22, weight: .medium), .foregroundColor: UIColor.darkGray, .paragraphStyle: p])
        }
    }

    static func prepare(_ data: Data) -> PreparedImage? {
        guard let image = UIImage(data: data) else { return nil }
        guard let big = scaled(image, maxEdge: 1600).jpegData(compressionQuality: 0.8),
              let thumb = scaled(image, maxEdge: 360).jpegData(compressionQuality: 0.7) else { return nil }
        return PreparedImage(jpeg: big, thumbJPEG: thumb)
    }

    static func scaled(_ image: UIImage, maxEdge: CGFloat) -> UIImage {
        let size = image.size
        let longest = max(size.width, size.height)
        guard longest > maxEdge, longest > 0 else { return normalized(image) }
        let k = maxEdge / longest
        let target = CGSize(width: (size.width * k).rounded(), height: (size.height * k).rounded())
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: target, format: format).image { _ in
            image.draw(in: CGRect(origin: .zero, size: target))
        }
    }

    /// Vẽ lại để xoay đúng chiều theo EXIF.
    private static func normalized(_ image: UIImage) -> UIImage {
        guard image.imageOrientation != .up else { return image }
        let format = UIGraphicsImageRendererFormat.default()
        format.scale = 1
        return UIGraphicsImageRenderer(size: image.size, format: format).image { _ in
            image.draw(at: .zero)
        }
    }
}
