import Foundation
import ZIPFoundation

public enum DocxError: Error, Equatable {
    case notAWordFile, damaged, tooLarge
}

/// Reads cards from a Word file, using headings as debate files do:
/// levels 1 to 3 are sections, and level 4 and below are tags.
public enum DocxReader {
    private static let firstTagLevel = 4
    /// Some files style whole paragraphs as tags. Those are card text.
    private static let longestTagInWords = 60
    private static let largestPartInBytes: UInt64 = 100_000_000

    public static func cards(in url: URL) throws -> [Card] {
        let archive: Archive
        do {
            archive = try Archive(url: url, accessMode: .read)
        } catch {
            throw DocxError.notAWordFile
        }
        guard let document = try contents(of: "word/document.xml", in: archive) else {
            throw DocxError.notAWordFile
        }
        let styles = try contents(of: "word/styles.xml", in: archive).map(WordStyles.init(xml:))
        let reader = DocumentParser(styles: styles ?? WordStyles())
        let parser = XMLParser(data: document)
        parser.delegate = reader
        guard parser.parse() else { throw DocxError.damaged }
        return cards(from: reader.paragraphs, filePath: url.path)
    }

    private static func contents(of path: String, in archive: Archive) throws -> Data? {
        guard let entry = archive[path] else { return nil }
        guard entry.uncompressedSize <= largestPartInBytes else { throw DocxError.tooLarge }
        var data = Data(capacity: Int(entry.uncompressedSize))
        do {
            _ = try archive.extract(entry) { data.append($0) }
        } catch {
            throw DocxError.damaged
        }
        return data
    }

    private struct Draft {
        var tag: String
        var sections: [String]
        var paragraphs: [[CardRun]]
    }

    private static func cards(from paragraphs: [WordParagraph], filePath: String) -> [Card] {
        var drafts: [Draft] = []
        var sections: [Int: String] = [:]
        var isInCard = false
        func start(tag: String, _ paragraphs: [[CardRun]]) {
            let path = sections.sorted { $0.key < $1.key }.map(\.value)
            drafts.append(Draft(tag: tag, sections: path, paragraphs: paragraphs))
            isInCard = true
        }

        for paragraph in paragraphs {
            let words = paragraph.text.split(whereSeparator: \.isWhitespace)
            guard !words.isEmpty else { continue }
            if let level = paragraph.headingLevel {
                let title = words.joined(separator: " ")
                if words.count > longestTagInWords {
                    start(tag: "", [paragraph.runs])
                } else if level >= firstTagLevel {
                    start(tag: title, [])
                } else {
                    sections = sections.filter { $0.key < level }
                    sections[level] = title
                    isInCard = false
                }
            } else if isInCard {
                drafts[drafts.count - 1].paragraphs.append(paragraph.runs)
            } else {
                start(tag: "", [paragraph.runs])
            }
        }
        return drafts.enumerated().map { position, draft in
            Card(
                id: "\(filePath)#\(position)", tag: draft.tag, sections: draft.sections,
                filePath: filePath, paragraphs: draft.paragraphs)
        }
    }
}
