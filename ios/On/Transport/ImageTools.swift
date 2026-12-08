import Foundation
import UIKit

/// Ảnh đính kèm: nén còn cạnh dài 1600 px, JPEG 0,8 (PROTOCOL §4); thumbnail nhỏ để hiện trong transcript.
struct PreparedImage: Sendable {
    var jpeg: Data
    var thumbJPEG: Data

    var thumbDataURL: String { "data:image/jpeg;base64," + thumbJPEG.base64EncodedString() }
}

enum ImageTools {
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
