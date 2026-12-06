import AppKit

func runEscapeChecks() {
    let suite = "SunaraeTests.Escape.\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suite)!
    defer { defaults.removePersistentDomain(forName: suite) }
    let settings = InputSettings(defaults: defaults)
    expect(String(settings.switchToEnglishOnEscape), "false", "Escape defaults to off")
    defaults.set(true, forKey: "switchToABCOnEscape")
    expect(String(settings.switchToEnglishOnEscape), "true", "existing Escape preference survives upgrade")

    for enabled in [false, true] {
        settings.switchToEnglishOnEscape = enabled
        for (code, flags) in [(UInt16(53), NSEvent.ModifierFlags()), (UInt16(33), .control)] {
            let client = ViewClient(), session = InputSession(settings: settings)
            type("rkk", session: session, client: client)
            let writes = client.insertCount
            expect(String(session.input(keyCode: code, modifiers: flags, client: client)), "false", "editor receives original exit key")
            session.commit(to: client)
            expect(String(client.insertCount - writes), "1", "exit and late commit finish once")
            expect(String(client.view.hasMarkedText()), "false", "exit ends marked text")
            type("sk", session: session, client: client)
            expect(client.view.string, enabled ? "까sk" : "까나", "next keys use selected language")
        }
    }

    settings.switchToEnglishOnEscape = true
    for (exitKey, flags) in [(UInt16(53), NSEvent.ModifierFlags()), (UInt16(33), .control)] {
        let session = InputSession(settings: settings), field = ViewClient()
        var editorKeys: [UInt16] = []
        type("r", session: session, client: field)
        field.beforeMark = {
            if !session.input(keyCode: exitKey, modifiers: flags, client: field) { editorKeys.append(exitKey) }
            if !session.input(keyCode: 7, modifiers: [], characters: "x", client: field) { editorKeys.append(7) }
        }
        type("k", session: session, client: field)
        expect(String(describing: editorKeys), String(describing: [exitKey, 7]), "editor receives the exit then its x command once")
        expect(field.view.string, "가", "command x does not become inserted text")
    }

    do {
        let choice = InputLanguageChoice()
        let a = InputSession(settings: settings, language: choice), b = InputSession(settings: settings, language: choice)
        let first = ViewClient(), second = ViewClient()
        first.beforeMark = {
            expect(String(b.input(keyCode: 53, modifiers: [], client: second)), "false", "Esc reaches the other editor")
            expect(String(a.input(keyCode: 7, modifiers: [], characters: "x", client: first)), "false",
                   "Esc in another session also preserves original English commands")
        }
        type("r", session: a, client: first)
        expect(first.view.string, "ㄱ", "a shared Escape switch finishes only pending Korean")
    }

    let bits: [NSEvent.ModifierFlags] = [.shift, .control, .option, .command, .capsLock]
    for code: UInt16 in [53, 33] {
        for mask in 0..<32 {
            var flags: NSEvent.ModifierFlags = []
            for (bit, flag) in bits.enumerated() where mask & (1 << bit) != 0 { flags.insert(flag) }
            let expected = (code == 53 && mask & 15 == 0) || (code == 33 && mask & 15 == 2)
            let session = InputSession(settings: settings)
            expect(String(session.input(keyCode: code, modifiers: flags, client: ViewClient())), "false", "app receives shortcut")
            expect(String(session.language.current == .english), String(expected), "exact exit shortcut \(code) \(mask)")
        }
    }
}
