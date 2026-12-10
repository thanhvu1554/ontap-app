import Foundation

/// Khóa vào máy chủ qua internet. Địa chỉ và khóa được nhét vào Info.plist lúc ký app trên box
/// (repo và bản build CI là công khai nên không bao giờ chứa hai thứ này).
enum CuaMayChu {
    private static func plist(_ k: String) -> String {
        ((Bundle.main.object(forInfoDictionaryKey: k) as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static var diaChi: String { plist("OnDefaultHost") }

    /// Header kèm mọi yêu cầu. Chỉ gửi khóa qua https và đúng máy chủ đã ghi lúc ký.
    static func header(_ base: URL) -> [String: String] {
        let khoa = plist("OnKhoa")
        guard !khoa.isEmpty, base.scheme == "https", let h = base.host(), h == URL(string: diaChi)?.host() else { return [:] }
        return ["X-Ontap-Key": khoa]
    }

    /// Trả lời thật từ máy chủ Ôn. Sai khóa thì cửa công khai trả 200 "HELLO WORLD!", không được coi là thành công.
    static func dung(_ r: HTTPURLResponse) -> Bool { r.value(forHTTPHeaderField: "X-Ontap-Api") != nil }
}
