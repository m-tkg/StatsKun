import AppKit

enum MetricsIconRenderer {
    static func render(cpu: Double, gpu: Double?, mem: Double, size: CGFloat = 18) -> NSImage {
        let font = NSFont.monospacedSystemFont(ofSize: size * CGFloat(0.42), weight: .semibold)
        let lines = [
            String(format: "C: %.0f%%", cpu),
            gpu.map { String(format: "G: %.0f%%", $0) } ?? "G: --%",
            String(format: "M: %.0f%%", mem)
        ]

        let lineHeight = ceil(font.ascender) + ceil(-font.descender)
        var width: CGFloat = 24
        for line in lines {
            let lineWidth = (line as NSString).size(withAttributes: [.font: font]).width
            width = max(width, ceil(lineWidth))
        }
        let height = CGFloat(lines.count) * lineHeight

        let image = NSImage(size: NSSize(width: width, height: height))
        image.lockFocus()

        for (index, line) in lines.enumerated() {
            let y = height - lineHeight * CGFloat(index + 1)
            let rect = CGRect(x: 0, y: y, width: width, height: lineHeight)
            line.draw(in: rect, withAttributes: [.font: font, .foregroundColor: NSColor.black])
        }

        image.unlockFocus()
        image.isTemplate = false
        return image
    }
}
