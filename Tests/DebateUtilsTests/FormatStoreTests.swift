import DebateFormats
import Foundation
import Testing

@testable import DebateUtils

@Test func leagueFormatRoundTrips() throws {
    let directory = FileManager.default.temporaryDirectory.appendingPathComponent("Formats-\(UUID().uuidString)")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    let store = FormatStore(directory: directory)
    #expect(try store.all().isEmpty)
    let format = DebateFormat.standard(.policy).settingPrep(300)
    try store.save(format, league: "State")
    try store.save(.standard(.publicForum), league: "Circuit")
    #expect(try FormatStore(directory: directory).all()["State"] == format)
    #expect(try store.all().count == 2)
}

@Test(arguments: [("4", 240), ("4:30", 270), ("0:45", 45), (" 2:05 ", 125)])
func readsTimes(text: String, seconds: Int) { #expect(FormatEditor.seconds(from: text) == seconds) }

@Test(arguments: ["", "abc", "4:75", "-1", "0", "1:2:3", "999"])
func rejectsBadTimes(text: String) { #expect(FormatEditor.seconds(from: text) == nil) }
