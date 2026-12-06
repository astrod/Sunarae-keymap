import AppKit

func runLanguageChecks() {
    let language = InputLanguageChoice()
    let first = ViewClient(), second = ViewClient()
    let a = InputSession(language: language), b = InputSession(language: language)

    for _ in 0..<100 {
        type("rkk", session: a, client: first)
        language.toggle()
        type("rkk", session: a, client: first)
        language.toggle()
    }
    expect(first.view.string, String(repeating: "까rkk", count: 100), "100 switches in each direction")

    type("rk", session: a, client: first)
    type("sk", session: b, client: second)
    let aWrites = first.insertCount, bWrites = second.insertCount
    language.toggle()
    expect(String(first.insertCount - aWrites), "1", "finish first field once")
    expect(String(second.insertCount - bWrites), "1", "finish second field once")
    a.endEditing(in: first)
    type("rkk", session: b, client: second)
    expect(second.view.string, "나rkk", "second app uses shared English")
    language.toggle()
    type("rkk", session: b, client: second)
    a.endEditing(in: first)
    expect(second.view.string, "나rkk까", "late deactivation from old client preserves new Korean")
    expect(b.markedText, "까", "late callback touches only original composition")
    b.endEditing(in: second)

    let client = ViewClient(), session = InputSession(language: language)
    type("r", session: session, client: client)
    client.beforeMark = {
        type("k", session: session, client: client) // accepted before switching
        language.toggle()
        let keys: [(UInt16, NSEvent.ModifierFlags)] = [(8, .command), (14, .option), (53, []), (33, .control), (15, [])]
        for (code, flags) in keys {
            expect(String(session.input(keyCode: code, modifiers: flags, characters: "r", client: client)), "false",
                   "a shortcut and subsequent English keys reach the editor")
        }
        language.toggle()
        type("sk", session: session, client: client)
    }
    type("k", session: session, client: client)
    expect(client.view.string, "까나", "queued Korean keys stay on their side of the switch")
    expect(session.markedText, "나", "new syllable remains marked after the older commit")

    client.beforeMark = { session.endEditing(in: client) }
    type("s", session: session, client: client)
    expect(client.view.string, "까난", "deactivation inside a mark finishes its own field")
    expect(session.markedText, "", "no composition after nested deactivation")

    // Model an editor that immediately applies a key the input method passes back.
    // Checking only the return value would miss the change in text order.
    do {
        let field = ViewClient(), handoff = InputSession()
        type("r", session: handoff, client: field)
        field.beforeMark = {
            handoff.language.select(.english)
            type("x", session: handoff, client: field)
        }
        type("k", session: handoff, client: field)
        expect(field.view.string, "가x", "an English key follows the Korean mark in flight")
    }
    do {
        let field = ViewClient(), handoff = InputSession()
        type("r", session: handoff, client: field)
        field.beforeInsert = { type("x", session: handoff, client: field) }
        handoff.language.select(.english)
        expect(field.view.string, "ㄱx", "an English key follows the Korean commit in flight")
    }

    do {
        let field = ViewClient(), handoff = InputSession()
        type("r", session: handoff, client: field)
        field.beforeInsert = {
            handoff.language.select(.english)
            for (flags, text): (NSEvent.ModifierFlags, String) in [(.shift, "!"), (.capsLock, "Q"), ([], " ")] {
                expect(String(handoff.input(keyCode: 7, modifiers: flags, characters: text, client: field)),
                       "true", "preserve the event's characters across a switch during commit")
            }
            handoff.language.select(.korean)
            type("sk", session: handoff, client: field)
        }
        handoff.commit(to: field)
        expect(field.view.string, "ㄱ!Q 나", "printable keys precede the next Korean syllable")
    }
    for (code, flags, text): (UInt16, NSEvent.ModifierFlags, String?) in [
        (53, [], "\u{1b}"), (33, .control, "["), (8, .command, "c"), (14, .option, "e"),
        (14, [], ""), (14, [], nil), (14, [], "é"), (7, [], "ab"), (123, .function, "\u{f702}")
    ] {
        let field = ViewClient(), handoff = InputSession()
        field.beforeMark = {
            handoff.language.toggle()
            expect(String(handoff.input(keyCode: code, modifiers: flags, characters: text, client: field)), "false",
                   "deliver the original command, dead key or non-ASCII event")
            expect(String(handoff.input(keyCode: 7, modifiers: [], characters: "x", client: field)), "false",
                   "after an app-owned key the editor still receives a printable command")
        }
        type("r", session: handoff, client: field)
        expect(field.view.string, "ㄱ", "no text insertion for app-owned keys")
    }
    do {
        let first = ViewClient(), second = ViewClient(), handoff = InputSession()
        first.beforeMark = {
            handoff.language.toggle()
            expect(String(handoff.input(keyCode: 7, modifiers: [], characters: "x", client: second)), "false",
                   "another field owns its original event")
            type("x", session: handoff, client: first)
        }
        type("r", session: handoff, client: first)
        expect(first.view.string, "ㄱx", "a key in an unrelated field leaves the first field in order")
        expect(String(handoff.input(keyCode: 7, modifiers: [], characters: "x", client: first)), "false",
               "an ordinary English key after commit remains an editor event")
    }

    do {
        let first = ViewClient(), second = ViewClient(), handoff = InputSession()
        type("r", session: handoff, client: first)
        first.beforeMark = {
            type("s", session: handoff, client: second)
            handoff.language.toggle()
            type("x", session: handoff, client: first)
            type("y", session: handoff, client: second)
        }
        type("k", session: handoff, client: first)
        expect(first.view.string, "가x", "the in-flight field retains order alongside a queued field")
        expect(second.view.string, "ㄴy", "the queued field retains its own order")
    }
    do {
        let a = InputSession(), b = InputSession(language: a.language)
        let first = ViewClient(), second = ViewClient()
        first.beforeMark = {
            a.language.toggle()
            expect(String(b.input(keyCode: 53, modifiers: [], client: second)), "false", "Caps then Esc in another session")
            expect(String(a.input(keyCode: 7, modifiers: [], characters: "x", client: first)), "false",
                   "the editor receives its original command after Esc in either session")
        }
        type("r", session: a, client: first)
    }
    do {
        let field = ViewClient(), handoff = InputSession()
        type("r", session: handoff, client: field)
        field.beforeInsert = {
            type("x", session: handoff, client: field)
            field.beforeInsert = { type("y", session: handoff, client: field) }
        }
        handoff.language.toggle()
        expect(field.view.string, "ㄱxy", "typing during a deferred English insertion keeps its order")
    }

    language.select(.english)
    let ordinary = ViewClient(), next = InputSession(language: language)
    type("rkk", session: next, client: ordinary)
    expect(ordinary.view.string, "rkk", "new controller inherits last English choice")
    expect(String(ordinary.markCount), "0", "English passes through without marking")
    language.select(.korean)
    let afterReturn = InputSession(language: language)
    type("rkk", session: afterReturn, client: ordinary)
    expect(ordinary.view.string, "rkk까", "first keys delivered to a new controller use Korean")
}
