import EvidenceIndex
import Foundation
import Testing

@Test func readsTagAndSections() throws {
    let url = try makeDocx(
        body: paragraph("Econ", style: "H1") + paragraph("Impacts", style: "H3")
            + paragraph("Causes war", style: "H4") + paragraph("Because history."))
    let cards = try DocxReader.cards(in: url)
    #expect(cards.count == 1)
    #expect(cards[0].tag == "Causes war")
    #expect(cards[0].sections == ["Econ", "Impacts"])
    #expect(cards[0].plainText == "Because history.")
    #expect(cards[0].fileName == "file")
}

@Test func newSectionClearsDeeperOnes() throws {
    let body = [("A", "H1"), ("B", "H3"), ("C", "H1"), ("T", "H4")].map { paragraph($0.0, style: $0.1) }
    #expect(try DocxReader.cards(in: makeDocx(body: body.joined())).map(\.sections) == [["C"]])
}

@Test func longTagBecomesText() throws {
    let url = try makeDocx(body: paragraph(words(61), style: "H4") + paragraph(words(60), style: "H4"))
    let cards = try DocxReader.cards(in: url)
    #expect(cards.map(\.tag) == ["", words(60)])
    #expect(cards[0].plainText == words(61))
}

@Test func noHeadings() throws {
    let cards = try DocxReader.cards(in: makeDocx(body: paragraph("One") + paragraph("Two")))
    #expect(cards.map(\.tag) == [""])
    #expect(cards[0].paragraphs.count == 2)
}

@Test func directFormatting() throws {
    let run = """
        <w:p><w:r><w:rPr><w:b/><w:u w:val="single"/><w:highlight w:val="cyan"/><w:sz w:val="24"/></w:rPr>\
        <w:t>read</w:t></w:r><w:r><w:rPr><w:shd w:val="clear" w:fill="FF93C9"/></w:rPr><w:t>shaded</w:t></w:r></w:p>
        """
    let runs = try #require(DocxReader.cards(in: makeDocx(body: run)).first?.paragraphs.first)
    #expect(runs[0] == CardRun(text: "read", bold: true, underline: true, highlight: "cyan", pointSize: 12))
    #expect(runs[1].highlight == "FF93C9")
}

private let layeredStyles = """
    <w:style w:type="paragraph" w:default="1" w:styleId="Normal"><w:name w:val="Normal"/>\
    <w:rPr><w:sz w:val="16"/></w:rPr></w:style>
    <w:style w:type="character" w:styleId="Base"><w:name w:val="Base"/><w:rPr><w:b/><w:u w:val="single"/></w:rPr></w:style>
    <w:style w:type="character" w:styleId="Cut"><w:name w:val="Cut"/><w:basedOn w:val="Base"/>\
    <w:rPr><w:sz w:val="22"/></w:rPr></w:style>
    """

@Test func styleFormatting() throws {
    let body = "<w:p><w:r><w:rPr><w:rStyle w:val=\"Cut\"/></w:rPr><w:t>a</w:t></w:r><w:r><w:t>b</w:t></w:r></w:p>"
    let runs = try DocxReader.cards(in: makeDocx(body: body, styles: layeredStyles))[0].paragraphs[0]
    #expect(runs[0] == CardRun(text: "a", bold: true, underline: true, highlight: nil, pointSize: 11))
    #expect(runs[1] == CardRun(text: "b", bold: false, underline: false, highlight: nil, pointSize: 8))
}

@Test func offValues() throws {
    let body = """
        <w:p><w:r><w:rPr><w:rStyle w:val="Cut"/><w:b w:val="0"/><w:u w:val="none"/>\
        <w:highlight w:val="none"/></w:rPr><w:t>a</w:t></w:r></w:p>
        """
    let run = try DocxReader.cards(in: makeDocx(body: body, styles: layeredStyles))[0].paragraphs[0][0]
    #expect(!run.bold && !run.underline && run.highlight == nil)
}

@Test func ignoresHiddenDuplicatesAndTrackedDeletions() throws {
    let body = """
        <w:p><w:r><mc:AlternateContent><mc:Choice><w:t>once</w:t></mc:Choice>\
        <mc:Fallback><w:t>twice</w:t></mc:Fallback></mc:AlternateContent></w:r>\
        <w:del><w:r><w:delText>gone</w:delText></w:r></w:del>\
        <w:r><w:rPr><w:b/><w:rPrChange><w:rPr><w:b w:val="0"/></w:rPr></w:rPrChange></w:rPr><w:t>bold</w:t></w:r></w:p>
        """
    let card = try DocxReader.cards(in: makeDocx(body: body))[0]
    #expect(card.plainText == "oncebold")
    #expect(card.paragraphs[0].last?.bold == true)
}

@Test func circularStylesDoNotHang() throws {
    let styles = """
        <w:style w:type="character" w:styleId="A"><w:basedOn w:val="B"/><w:rPr><w:b/></w:rPr></w:style>
        <w:style w:type="character" w:styleId="B"><w:basedOn w:val="A"/></w:style>
        """
    let body = "<w:p><w:r><w:rPr><w:rStyle w:val=\"B\"/></w:rPr><w:t>a</w:t></w:r></w:p>"
    #expect(try DocxReader.cards(in: makeDocx(body: body, styles: styles))[0].paragraphs[0][0].bold)
}

@Test func damagedFiles() throws {
    let random = try temporaryFolder().appendingPathComponent("random.docx")
    try Data((0..<500).map { UInt8($0 % 251) }).write(to: random)
    #expect(throws: DocxError.notAWordFile) { try DocxReader.cards(in: random) }
    #expect(throws: DocxError.notAWordFile) { try DocxReader.cards(in: makeZip(["other.xml": "<a/>"])) }
    #expect(throws: DocxError.damaged) {
        try DocxReader.cards(in: makeZip(["word/document.xml": "<w:document><w:body><w:p>"]))
    }
}
