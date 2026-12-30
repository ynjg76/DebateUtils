import Foundation
import ZIPFoundation

let defaultStyles = """
    <w:style w:type="paragraph" w:styleId="H1"><w:name w:val="heading 1"/></w:style>
    <w:style w:type="paragraph" w:styleId="H3"><w:name w:val="Heading 3"/></w:style>
    <w:style w:type="paragraph" w:styleId="H4"><w:name w:val="heading 4"/></w:style>
    """

func temporaryFolder() throws -> URL {
    let url = FileManager.default.temporaryDirectory
        .appendingPathComponent("DebateUtilsTests-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

/// Writes a small Word file. `body` and `styles` are WordprocessingML.
@discardableResult
func makeDocx(
    body: String, styles: String = defaultStyles, named name: String = "file", in folder: URL? = nil
) throws -> URL {
    let namespaces = """
        xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" \
        xmlns:mc="http://schemas.openxmlformats.org/markup-compatibility/2006"
        """
    return try makeZip(
        [
            "word/document.xml": "<w:document \(namespaces)><w:body>\(body)</w:body></w:document>",
            "word/styles.xml": "<w:styles \(namespaces)>\(styles)</w:styles>",
        ], named: name, in: folder)
}

@discardableResult
func makeZip(_ entries: [String: String], named name: String = "file", in folder: URL? = nil) throws -> URL {
    let url = try (folder ?? temporaryFolder()).appendingPathComponent("\(name).docx")
    try? FileManager.default.removeItem(at: url)
    let archive = try Archive(url: url, accessMode: .create)
    for (path, text) in entries {
        let data = Data(text.utf8)
        try archive.addEntry(with: path, type: .file, uncompressedSize: Int64(data.count)) {
            data.subdata(in: Int($0)..<Int($0) + $1)
        }
    }
    return url
}

func paragraph(_ text: String, style: String? = nil) -> String {
    let properties = style.map { "<w:pPr><w:pStyle w:val=\"\($0)\"/></w:pPr>" } ?? ""
    return "<w:p>\(properties)<w:r><w:t xml:space=\"preserve\">\(text)</w:t></w:r></w:p>"
}

func words(_ count: Int) -> String {
    (1...count).map { "w\($0)" }.joined(separator: " ")
}
