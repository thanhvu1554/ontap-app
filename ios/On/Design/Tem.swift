import OnCore
import SwiftUI

// Bộ tem: mỗi dạng bài là một con tem. Vững thì có tem đóng dấu, chưa vững thì chỉ là ô chờ dán tem.
// Vẽ hoàn toàn bằng Path: viền răng cưa (lỗ đục tròn dọc mép), dấu bưu điện (vòng tròn + vạch sóng).

/// Mức của một dạng trên bộ tem.
enum MucTem: Equatable, Sendable {
    /// Chưa làm câu nào: ô trống viền đứt.
    case trong
    /// Đã làm nhưng còn yếu: ô viền đứt có vạch tỉ lệ.
    case yeu
    /// Đang lên: tem in nhạt, chưa đóng dấu.
    case dang
    /// Vững: tem in đậm, có dấu đỏ.
    case vung

    /// Cùng ngưỡng với mức thành thạo của app (đủ 4 lần, thạo ≥ 0,8 thì đóng dấu).
    static func tu(_ st: DangStat) -> MucTem {
        switch st.muc {
        case .chuaHoc: .trong
        case .dangHoc: .yeu
        case .kha: .dang
        case .thanhThao: .vung
        }
    }
}

/// Hình con tem: chữ nhật có lỗ đục nửa tròn đều dọc bốn mép.
struct TemShape: Shape {
    /// Bán kính lỗ đục.
    var lo: CGFloat = 3.2
    /// Khoảng cách giữa tâm hai lỗ (xấp xỉ, chia đều theo cạnh).
    var buoc: CGFloat = 9

    func path(in r: CGRect) -> Path {
        var p = Path()
        let vuong = ThemeState.shared.laVuon
        func duc(_ o: CGRect) { if vuong { p.addRect(o) } else { p.addEllipse(in: o) } }
        func le(_ dai: CGFloat) -> Int { max(2, Int((dai / buoc).rounded())) }
        let nx = le(r.width), ny = le(r.height)
        for i in 0...nx {
            let x = r.minX + r.width * CGFloat(i) / CGFloat(nx)
            duc(CGRect(x: x - lo, y: r.minY - lo, width: lo * 2, height: lo * 2))
            duc(CGRect(x: x - lo, y: r.maxY - lo, width: lo * 2, height: lo * 2))
        }
        for j in 1..<ny {
            let y = r.minY + r.height * CGFloat(j) / CGFloat(ny)
            duc(CGRect(x: r.minX - lo, y: y - lo, width: lo * 2, height: lo * 2))
            duc(CGRect(x: r.maxX - lo, y: y - lo, width: lo * 2, height: lo * 2))
        }
        return Path(r).subtracting(p)
    }
}

/// Dấu bưu điện: vòng tròn đôi + ba vạch sóng chạy ngang sang phải.
struct DauBuuDien: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        let d = min(r.width, r.height) * 0.62
        let o = CGRect(x: r.minX, y: r.midY - d / 2, width: d, height: d)
        p.addPath(Circle().path(in: o))
        p.addPath(Circle().path(in: o.insetBy(dx: d * 0.12, dy: d * 0.12)))
        let x0 = o.maxX - d * 0.08, x1 = r.maxX
        for k in -1...1 {
            let y = r.midY + CGFloat(k) * d * 0.22
            p.move(to: CGPoint(x: x0, y: y))
            let n = 3
            let w = (x1 - x0) / CGFloat(n)
            for i in 0..<n {
                let a = x0 + w * CGFloat(i)
                p.addQuadCurve(to: CGPoint(x: a + w, y: y),
                               control: CGPoint(x: a + w / 2, y: y + (i % 2 == 0 ? -1 : 1) * d * 0.09))
            }
        }
        return p
    }
}

/// Một con tem của dạng bài.
/// `nhan`: mã dạng (C5.3), `goc`: số nhỏ ở góc như mệnh giá (tỉ lệ đúng %), `trongTam`: dạng trọng tâm thi có viền đậm.
struct TemView: View {
    let nhan: String
    var goc: String? = nil
    let muc: MucTem
    let mau: Color
    var trongTam = false
    /// Đặt true khi tem vừa được đóng dấu để chạy hiệu ứng.
    var vuaDong = false

    @State private var dau: CGFloat = 1

    var body: some View {
        ZStack {
            switch muc {
            case .trong, .yeu:
                oCho
            case .dang, .vung:
                tem
            }
        }
        .frame(width: 66, height: 80)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(nhan), \(moTa)")
    }

    private var moTa: String {
        switch muc {
        case .trong: "chưa làm"
        case .yeu: "còn yếu"
        case .dang: "đang lên"
        case .vung: "vững"
        }
    }

    /// Ô chờ dán tem: viền đứt, mã dạng mờ.
    private var oCho: some View {
        RoundedRectangle(cornerRadius: 4, style: .continuous)
            .strokeBorder(muc == .yeu ? Palette.sai.opacity(0.55) : Ink.faint,
                          style: StrokeStyle(lineWidth: trongTam ? 1.8 : 1.2, dash: [4, 3]))
            .overlay {
                VStack(spacing: 2) {
                    Text(nhan).font(.on(size: 13, weight: .bold, design: .rounded))
                    if let goc { Text(goc).font(.on(size: 10, weight: .semibold, design: .rounded)).monospacedDigit() }
                }
                .foregroundStyle(muc == .yeu ? Palette.sai.opacity(0.8) : Ink.tertiary)
            }
            .padding(3)
    }

    private var tem: some View {
        let dam = muc == .vung
        return ZStack {
            // Giấy tem: chữ nhật trừ đi các lỗ đục.
            TemShape()
                .fill(Palette.card)
                .shadow(color: .black.opacity(0.10), radius: 0.5, y: 0.5)
            // Khung in bên trong.
            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(mau.opacity(dam ? 1 : 0.16))
                .padding(6)
            VStack(alignment: .leading, spacing: 0) {
                if let goc {
                    Text(goc)
                        .font(.on(size: 10, weight: .heavy, design: .rounded))
                        .monospacedDigit()
                }
                Spacer(minLength: 0)
                Text(nhan)
                    .font(.on(size: 14, weight: .heavy, design: .rounded))
                    .minimumScaleFactor(0.7)
                    .lineLimit(1)
            }
            .foregroundStyle(dam ? Palette.onAccent : mau)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .padding(10)
            if dam {
                DauBuuDien()
                    .stroke(Palette.sai.opacity(0.85),
                            style: StrokeStyle(lineWidth: 1.6, lineCap: .round))
                    .frame(width: 58, height: 34)
                    .rotationEffect(.degrees(ThemeState.shared.laVuon ? 0 : -14))
                    .offset(x: 12, y: -14)
                    .scaleEffect(dau)
                    .opacity(dau > 1.3 ? 0 : 1)
                    .blendMode(.multiply)
            }
        }
        .overlay {
            if trongTam {
                TemShape().stroke(Palette.ink.opacity(0.35), lineWidth: 0.8)
            }
        }
        .onAppear { if vuaDong { dong() } }
        .onChange(of: vuaDong) { _, v in if v { dong() } }
    }

    /// Dấu từ trên đập xuống, nảy nhẹ, rung một nhát khi chạm giấy.
    private func dong() {
        guard muc == .vung else { return }
        dau = 1.8
        withAnimation(.spring(response: 0.32, dampingFraction: 0.55).delay(0.15)) { dau = 1 }
        Task {
            try? await Task.sleep(for: .milliseconds(260))
            Haptics.dong()
        }
    }
}

extension Haptics {
    /// Cú đóng dấu: một nhát mạnh, gọn.
    static func dong() { if enabled { UIImpactFeedbackGenerator(style: .rigid).impactOccurred(intensity: 1) } }
}

#Preview {
    HStack(spacing: 14) {
        TemView(nhan: "C5.3", goc: "–", muc: .trong, mau: .purple, trongTam: true)
        TemView(nhan: "C4.1", goc: "40", muc: .yeu, mau: .purple)
        TemView(nhan: "C9.2", goc: "70", muc: .dang, mau: .purple)
        TemView(nhan: "C10.1", goc: "92", muc: .vung, mau: .purple, trongTam: true, vuaDong: true)
    }
    .padding(30)
    .background(Color(white: 0.95))
}
