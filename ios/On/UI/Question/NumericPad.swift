import SwiftUI

/// Bàn phím số cho câu trả lời ngắn: 0–9, dấu phẩy, dấu trừ, phân số "/", xóa lùi. Vẽ trong trang, không bật bàn phím hệ thống.
/// `text` dùng "-" ASCII và "," như học sinh gõ; `Grader.chamTLN` hiểu cả hai.
struct NumericPad: View {
    @Binding var text: String
    var onChange: (() -> Void)?

    private static let maxLength = 14

    var body: some View {
        Grid(horizontalSpacing: 8, verticalSpacing: 8) {
            GridRow {
                digit("7"); digit("8"); digit("9")
                action("delete.left", label: "Xóa lùi") { backspace() }
            }
            GridRow {
                digit("4"); digit("5"); digit("6")
                symbol("−", label: "Đổi dấu") { toggleMinus() }
            }
            GridRow {
                digit("1"); digit("2"); digit("3")
                symbol(",", label: "Dấu phẩy") { comma() }
            }
            GridRow {
                digit("0").gridCellColumns(2)
                symbol("/", label: "Phân số") { slash() }
                action("xmark.circle", label: "Xóa hết") { clear() }
            }
        }
    }

    // MARK: Phím

    private func key<Content: View>(_ label: String, _ act: @escaping () -> Void, @ViewBuilder content: () -> Content) -> some View {
        Button {
            act()
            Haptics.select()
            onChange?()
        } label: {
            content()
                .frame(maxWidth: .infinity)
                .frame(height: 46)
                .background(Palette.card, in: RoundedRectangle(cornerRadius: Radius.m, style: .continuous))
                .overlay(RoundedRectangle(cornerRadius: Radius.m, style: .continuous).stroke(Palette.rule, lineWidth: Stroke.hairline))
        }
        .buttonStyle(PressScaleStyle(scale: 0.94))
        .accessibilityLabel(label)
    }

    private func digit(_ d: String) -> some View {
        key(d, { append(d) }) {
            Text(d).font(.system(size: 21, weight: .regular).monospacedDigit()).foregroundStyle(Palette.ink)
        }
    }

    private func symbol(_ s: String, label: String, _ act: @escaping () -> Void) -> some View {
        key(label, act) {
            Text(s).font(.system(size: 21, weight: .regular)).foregroundStyle(Palette.accent)
        }
    }

    private func action(_ symbolName: String, label: String, _ act: @escaping () -> Void) -> some View {
        key(label, act) {
            Image(systemName: symbolName).font(.system(size: 18, weight: .regular)).foregroundStyle(Ink.secondary)
        }
    }

    // MARK: Soạn số

    private func append(_ d: String) {
        guard text.count < Self.maxLength else { return }
        text += d
    }

    private func backspace() {
        if !text.isEmpty { text.removeLast() }
    }

    private func clear() { text = "" }

    private func toggleMinus() {
        if text.hasPrefix("-") { text.removeFirst() } else { text = "-" + text }
    }

    private func comma() {
        guard text.count < Self.maxLength, !text.contains("/") else { return }
        let phan = text.hasPrefix("-") ? String(text.dropFirst()) : text
        guard !phan.contains(",") else { return }
        text += phan.isEmpty ? "0," : ","
    }

    private func slash() {
        guard text.count < Self.maxLength, !text.contains("/"), let last = text.last, last.isNumber else { return }
        text += "/"
    }
}
