import AppKit

// A client with no editable document API. The same marked path serves terminals
// and text editors, including clients that cannot report their marked range.
private final class BufferClient: TextClient {
    let reportsRange: Bool
    init(reportsRange: Bool) { self.reportsRange = reportsRange }
    var committed = ""
    var preedit = ""
    var markedRange: NSRange {
        reportsRange ? NSRange(location: 0, length: preedit.utf16.count) : NSRange(location: NSNotFound, length: 0)
    }
    func insert(_ text: String) { committed += text; preedit = "" }
    func mark(_ text: NSAttributedString) { preedit = text.string }
}

func runCompatibilityChecks() {
    let suite = "Sunarae.HandoffTests." + UUID().uuidString
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let settings = InputSettings(defaults: defaults)
    settings.switchToEnglishOnEscape = true
    for nextKey: UInt16 in [15, 53] {
        let old = BufferClient(reportsRange: false), next = BufferClient(reportsRange: false)
        let session = InputSession(settings: settings)
        type("rk", session: session, client: old)
        old.preedit = "" // The old field cancelled its mark without a deactivation callback.
        _ = session.input(keyCode: nextKey, modifiers: [], client: next)
        expect(old.committed, "", "a key in another field cannot restore cancelled text at the old caret")
    }
    for reportsRange in [true, false] {
        for (keys, expected) in [("tjfrul", "설계"), ("tjfrP", "설계"),
                                 ("rkk rkr rhk dul", "까 각 과 예"), ("rjffh", "걸로")] {
            let client = BufferClient(reportsRange: reportsRange), session = InputSession()
            type(keys, session: session, client: client)
            expect(client.committed + client.preedit, expected, "marked client range=\(reportsRange): \(keys)")
            expect(String(session.input(keyCode: 36, modifiers: [], client: client)), "false", "terminal retains Return")
            expect(client.committed, expected, "commit before Return")
            expect(client.preedit, "", "clear marked text")
            session.commit(to: client)
            expect(client.committed, expected, "never commit twice")
        }
    }
}
