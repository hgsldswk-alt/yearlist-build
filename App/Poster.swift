import UIKit
import YearCore

struct PrintOptions: Equatable {
    var perPage = 20
    var photos = true
    var notes = false
    var headline = ""
}

struct PrintPage: Identifiable {
    let url: URL
    let start: String
    let end: String
    var id: URL { url }
    var numbers: String { start + " – " + end }
}

enum Poster {
    private static let width: CGFloat = 1080
    private static let top: CGFloat = 300
    private static let bottom: CGFloat = 124
    private static let segment: CGFloat = 78
    private static let gutter: CGFloat = 58
    private static let headingX: CGFloat = 206
    private static let ink = UIColor(red: 0.07, green: 0.21, blue: 0.18, alpha: 1)
    private static let red = UIColor(red: 0.64, green: 0.21, blue: 0.09, alpha: 1)
    private static let quiet = UIColor(red: 0.27, green: 0.36, blue: 0.32, alpha: 1)
    private static let paper = UIColor(red: 0.985, green: 0.978, blue: 0.947, alpha: 1)
    private static let shade = UIColor(red: 0.874, green: 0.916, blue: 0.871, alpha: 1)
    private static let rule = UIColor(red: 0.81, green: 0.84, blue: 0.79, alpha: 1)
    private static let bodyFont = UIFont.systemFont(ofSize: 37, weight: .semibold)
    private static let noteFont = UIFont.systemFont(ofSize: 30)
    private static let mono = UIFont.monospacedDigitSystemFont(ofSize: 28, weight: .medium)
    private static let drawing: NSStringDrawingOptions = [.usesLineFragmentOrigin, .usesFontLeading]

    private struct Row {
        let value: Numbered
        let groupHeader: Bool
        let headline: String
        let note: String
        let textWidth: CGFloat
        let titleHeight: CGFloat
        let height: CGFloat
    }

    private struct Layout {
        var rows: [Row] = []
        var height = top + bottom
    }

    private static func measure(_ text: String, width: CGFloat, font: UIFont) -> CGFloat {
        let limit = CGSize(width: width, height: .greatestFiniteMagnitude)
        let rect = (text as NSString).boundingRect(with: limit, options: drawing,
                                                    attributes: [.font: font], context: nil)
        return ceil(rect.height) + 5
    }

    private static func paginate(_ records: [Numbered], options: PrintOptions, years: Bool) -> [Layout] {
        var pages: [Layout] = []
        var page = Layout()
        for value in records {
            let item = value.item
            let photo = options.photos && item.photo != nil
            let compact = options.perPage == 100
            let available = width - gutter - headingX - (photo ? (compact ? 120 : 150) : 0)
            let text = item.label(language)
            let note = [years ? String(item.year) : "", options.notes ? item.note : ""]
                .filter { !$0.isEmpty }.joined(separator: "   ·   ")
            let titleHeight = measure(text, width: available, font: bodyFont)
            let noteHeight = note.isEmpty ? 0 : measure(note, width: available, font: noteFont) + 8
            let minimum: CGFloat = photo ? (compact ? 122 : 166) : 100
            let height = max(minimum, titleHeight + noteHeight + 48)
            var header = page.rows.last?.value.item.group != item.group
            if !page.rows.isEmpty && (page.rows.count >= options.perPage ||
                page.height + height + (header ? segment : 0) > 14000) {
                pages.append(page)
                page = Layout()
                header = true
            }
            page.rows.append(Row(value: value, groupHeader: header, headline: text, note: note,
                                 textWidth: available, titleHeight: titleHeight, height: height))
            page.height += height + (header ? segment : 0)
        }
        if !page.rows.isEmpty { pages.append(page) }
        return pages
    }

    static func export(book: Book, disk: Disk, options: PrintOptions) throws -> [PrintPage] {
        let numbered = book.numbered
        let pages = paginate(numbered, options: options, years: book.included.count > 1)
        guard !pages.isEmpty else { throw BookError.invalid }
        let dir = try Disk.outputFolder()
        var files: [PrintPage] = []
        for (index, page) in pages.enumerated() {
            try Task.checkCancellation()
            try autoreleasepool {
                guard let first = page.rows.first, let last = page.rows.last,
                      page.height <= 16000 else { throw BookError.tooLarge }
                let format = UIGraphicsImageRendererFormat()
                format.scale = 1
                format.opaque = true
                format.preferredRange = .standard
                let renderer = UIGraphicsImageRenderer(size: CGSize(width: width, height: page.height), format: format)
                var missing = false
                let jpeg = renderer.jpegData(withCompressionQuality: 0.94) { context in
                    let cg = context.cgContext
                    rect(cg, paper, 0, 0, width, page.height)
                    rect(cg, ink, 0, 0, width, 268)
                    rect(cg, red, gutter, 0, 52, 21)
                    let yearList = book.included.sorted()
                    let years = yearList.count <= 4 ? book.rangeLabel :
                        L("共 \(yearList.count) 年", "\(yearList.count) years", "\(yearList.count) 年分")
                    line(years, gutter, 48, width - 320, mono, shade)
                    let folio = String(format: "%02d / %02d", index + 1, pages.count)
                    line(folio, width - 282, 48, 224, mono, shade, right: true)
                    let title = options.headline.trimmingCharacters(in: .whitespacesAndNewlines)
                    let headline = title.isEmpty ? L("我做过的事", "Things I did", "やったこと") : title
                    let display = UIFont.systemFont(ofSize: 65, weight: .bold)
                    let face = display.fontDescriptor.withDesign(.serif) ?? display.fontDescriptor
                    line(headline, gutter, 107, width - gutter * 2, UIFont(descriptor: face, size: 65), paper)
                    let total = numbered.count
                    let caption = L("\(total) 件经历", "\(total) memories", "\(total) 件の記録")
                    line(caption + "    /    № " + first.value.serial + " – " + last.value.serial,
                         gutter, 206, width - 2 * gutter, mono, shade)
                    var y = top
                    for row in page.rows {
                        let item = row.value.item
                        if row.groupHeader {
                            rect(cg, shade, gutter, y + 4, width - 2 * gutter, 68)
                            rect(cg, red, gutter, y + 4, 7, 68)
                            line(book.name(item.group, language), gutter + 24, y + 18, width - 2 * gutter - 48,
                                 .systemFont(ofSize: 33, weight: .bold), ink)
                            y += segment
                        }
                        line(row.value.serial, gutter + 5, y + 26, 122,
                             .monospacedDigitSystemFont(ofSize: 34, weight: .semibold), red)
                        draw(row.headline, headingX, y + 24, row.textWidth, row.titleHeight, bodyFont, ink)
                        if !row.note.isEmpty {
                            draw(row.note, headingX, y + 32 + row.titleHeight, row.textWidth,
                                 row.height - row.titleHeight - 32, noteFont, quiet)
                        }
                        if options.photos, let id = item.photo {
                            if let picture = disk.image(id, pixels: 360) {
                                let side: CGFloat = options.perPage == 100 ? 92 : 120
                                let frame = CGRect(x: width - gutter - side, y: y + (row.height - side) / 2,
                                                   width: side, height: side)
                                crop(picture, to: frame, context: cg)
                            } else { missing = true }
                        }
                        y += row.height
                        rect(cg, rule, gutter, y - 1, width - 2 * gutter, 1)
                    }
                    line("YEARLIST", gutter, y + 42, 260, mono, quiet)
                    line(folio, width - 300, y + 42, 242, mono, quiet, right: true)
                }
                guard !missing else { throw BookError.missingMedia }
                let url = dir.appendingPathComponent(String(format: "YearList-%03d.jpg", index + 1))
                try jpeg.write(to: url, options: [.atomic, .completeFileProtection])
                files.append(PrintPage(url: url, start: first.value.serial, end: last.value.serial))
            }
        }
        return files
    }

    private static func rect(_ cg: CGContext, _ color: UIColor, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat) {
        cg.setFillColor(color.cgColor)
        cg.fill(CGRect(x: x, y: y, width: w, height: h))
    }

    private static func draw(_ text: String, _ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat,
                             _ font: UIFont, _ color: UIColor) {
        (text as NSString).draw(with: CGRect(x: x, y: y, width: w, height: h), options: drawing,
                               attributes: [.font: font, .foregroundColor: color], context: nil)
    }

    private static func line(_ text: String, _ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ font: UIFont,
                             _ color: UIColor, right: Bool = false) {
        let natural = (text as NSString).size(withAttributes: [.font: font]).width
        let fitted = font.withSize(font.pointSize * min(1, width / max(natural, 1)))
        let length = (text as NSString).size(withAttributes: [.font: fitted]).width
        (text as NSString).draw(at: CGPoint(x: right ? x + width - length : x, y: y),
                                withAttributes: [.font: fitted, .foregroundColor: color])
    }

    private static func crop(_ image: UIImage, to frame: CGRect, context: CGContext) {
        context.saveGState()
        UIBezierPath(roundedRect: frame, cornerRadius: 18).addClip()
        let scale = max(frame.width / image.size.width, frame.height / image.size.height)
        let w = image.size.width * scale, h = image.size.height * scale
        image.draw(in: CGRect(x: frame.midX - w / 2, y: frame.midY - h / 2, width: w, height: h))
        context.restoreGState()
    }
}
