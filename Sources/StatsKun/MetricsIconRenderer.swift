import AppKit

enum MetricsIconRenderer {
    static func render(cpu: Double, gpu: Double?, mem: Double, size: CGFloat = 18) -> NSImage {
        let font = NSFont.monospacedSystemFont(ofSize: size * CGFloat(0.42), weight: .semibold)
        let entries: [(text: String, color: NSColor)] = [
            (String(format: "C: %.0f%%", cpu), color(for: cpu)),
            (gpu.map { String(format: "G: %.0f%%", $0) } ?? "G: --%", color(for: gpu)),
            (String(format: "M: %.0f%%", mem), color(for: mem))
        ]

        let lineHeight = ceil(font.ascender) + ceil(-font.descender)
        var width: CGFloat = 24
        for entry in entries {
            let lineWidth = (entry.text as NSString).size(withAttributes: [.font: font]).width
            width = max(width, ceil(lineWidth))
        }
        let height = CGFloat(entries.count) * lineHeight

        // drawingHandler は描画時に呼ばれるため、labelColor などの動的カラーが
        // メニューバーの外観 (ライト / ダーク) に合わせて解決される。
        let image = NSImage(size: NSSize(width: width, height: height), flipped: false) { _ in
            for (index, entry) in entries.enumerated() {
                let y = height - lineHeight * CGFloat(index + 1)
                let rect = CGRect(x: 0, y: y, width: width, height: lineHeight)
                entry.text.draw(in: rect, withAttributes: [.font: font, .foregroundColor: entry.color])
            }
            return true
        }
        image.isTemplate = false
        return image
    }

    /// 使用率が 80% 超なら赤、20% 未満なら青、それ以外は通常色。
    /// 表示値 (整数に丸めた値) と色の判定がずれないよう、丸めた値で判定する。
    private static func color(for usage: Double?) -> NSColor {
        guard let usage = usage?.rounded() else { return .labelColor }
        if usage > 80 { return .systemRed }
        if usage < 20 { return .systemBlue }
        return .labelColor
    }
}
