import AppKit

/// Composes only the client's marked text. Committed document text belongs to
/// the app: this session never reads or replaces a document range.
final class InputSession {
    private let composer = Composer()
    private var composingClient: TextClient?
    private var markedRangeReported = false
    private var processing = false
    private enum Pending {
        case koreanKey(UInt16, NSEvent.ModifierFlags, TextClient)
        case englishText(String, TextClient)
        case finishCurrent(ObjectIdentifier?)
        case finishClient(TextClient)
    }
    private var pending: ArraySlice<Pending> = []
    private var activeTextField: ObjectIdentifier?
    private var rawEventFields: Set<ObjectIdentifier> = []
    private let settings: InputSettings
    let language: InputLanguageChoice

    init(settings: InputSettings = .shared, language: InputLanguageChoice = InputLanguageChoice()) {
        self.settings = settings
        self.language = language
        language.register(self)
    }

    var markedText: String { composer.preedit }

    private func reset() {
        composer.reset()
        composingClient = nil
        markedRangeReported = false
    }

    private func validateComposition(in client: TextClient) {
        if composingClient?.identity != client.identity || (markedRangeReported && !client.hasMarkedText) {
            // The client changed or the app ended/cancelled its marked text.
            // Do not recreate the old syllable in a new input field.
            reset()
        }
    }

    private func update(committed: String = "", in client: TextClient) {
        let preedit = composer.preedit
        composingClient = client
        if !committed.isEmpty { client.insert(committed) }
        // An empty mark removes the final jamo during Backspace. It addresses
        // the existing marked text, never an explicit document range.
        let value = NSAttributedString(string: preedit, attributes: [
            .underlineStyle: 0, .backgroundColor: NSColor.clear
        ])
        client.mark(value)
        markedRangeReported = !preedit.isEmpty && client.hasMarkedText
        if preedit.isEmpty { composingClient = nil }
    }

    private func finish(to client: TextClient, requireMarkedRange: Bool = false) {
        guard composingClient?.identity == client.identity else { return }
        if (requireMarkedRange || markedRangeReported) && !client.hasMarkedText {
            reset()
            return
        }
        let text = composer.flush()
        if !text.isEmpty { client.insert(text) }
        reset()
    }

    func commit(to client: TextClient) {
        guard !processing else { return }
        processing = true
        defer { finishProcessing() }
        finish(to: client)
    }

    // A deactivation or explicit switch can arrive inside setMarkedText.
    // Finish after any Korean keys already accepted by this session.
    func endEditing(in client: TextClient) {
        if processing {
            rawEventFields.insert(client.identity)
            pending.append(.finishClient(client))
        } else {
            commit(to: client)
        }
    }

    func queueLanguageChange(currentField: ObjectIdentifier?) {
        rawEventFields.removeAll(keepingCapacity: true)
        if processing || composingClient != nil { pending.append(.finishCurrent(currentField)) }
    }

    func drainIfIdle() {
        guard !pending.isEmpty, !processing else { return }
        processing = true
        finishProcessing()
    }

    private func finishProcessing() {
        activeTextField = nil
        while let work = pending.popFirst() {
            switch work {
            case let .koreanKey(code, flags, client):
                activeTextField = client.identity
                let handled = processKoreanKey(keyCode: code, modifiers: flags, client: client)
                if !handled, code == 49 { client.insert(" ") }
            case let .englishText(text, client):
                activeTextField = client.identity
                client.insert(text)
            case let .finishCurrent(currentField):
                if let client = composingClient {
                    let fieldChanged = currentField != nil && currentField != client.identity
                    finish(to: client, requireMarkedRange: fieldChanged)
                }
            case let .finishClient(client):
                finish(to: client)
            }
            activeTextField = nil
        }
        pending.removeAll(keepingCapacity: true)
        rawEventFields.removeAll(keepingCapacity: true)
        processing = false
    }

    private func hasPendingText(in field: ObjectIdentifier) -> Bool {
        if composingClient?.identity == field || activeTextField == field { return true }
        return pending.contains { work in
            switch work {
            case let .koreanKey(_, _, client), let .englishText(_, client):
                return client.identity == field
            case .finishCurrent, .finishClient:
                return false
            }
        }
    }

    func input(keyCode: UInt16, modifiers: NSEvent.ModifierFlags,
               characters: @autoclosure () -> String? = nil, client: TextClient) -> Bool {
        drainIfIdle()
        if KeyMap.isEscapeShortcut(keyCode: keyCode, modifiers: modifiers),
           language.current == .english || settings.switchToEnglishOnEscape {
            language.select(.english, from: (self, client.identity))
            return false
        }
        if language.current == .english {
            let field = client.identity
            guard processing, language.ordersEnglishText, !rawEventFields.contains(field),
                  hasPendingText(in: field) else { return false }
            // Only hold printable text behind an unfinished write to this field.
            // Give the editor its original command/dead key and all keys after it.
            guard modifiers.intersection(.deviceIndependentFlagsMask).subtracting([.shift, .capsLock]).isEmpty,
                  let text = characters(), text.utf8.count == 1,
                  let byte = text.utf8.first, (32...126).contains(byte) else {
                rawEventFields.insert(field)
                return false
            }
            pending.append(.englishText(text, client))
            return true
        }
        let plainKey = modifiers.intersection([.command, .control, .option]).isEmpty
        let letter = plainKey && KeyMap.ascii(keyCode: keyCode, shifted: modifiers.contains(.shift))?.isASCIIHangulKey == true
        if processing {
            let space = keyCode == 49 && modifiers.intersection(.deviceIndependentFlagsMask).subtracting(.capsLock).isEmpty
            guard letter || space else { return false }
            pending.append(.koreanKey(keyCode, modifiers, client))
            return true
        }
        processing = true
        if letter { activeTextField = client.identity }
        defer { finishProcessing() }
        return processKoreanKey(keyCode: keyCode, modifiers: modifiers, client: client)
    }

    private func processKoreanKey(keyCode: UInt16, modifiers: NSEvent.ModifierFlags, client: TextClient) -> Bool {
        if let previous = composingClient, previous.identity != client.identity {
            // An old field may already have committed or cancelled its own mark.
            // Only write back when that field still reports a live mark.
            finish(to: previous, requireMarkedRange: true)
        }
        if !modifiers.intersection([.command, .control, .option]).isEmpty {
            finish(to: client)
            return false
        }
        if keyCode == 51 {
            validateComposition(in: client)
            guard composer.backspace() else { return false }
            update(in: client)
            return true
        }
        guard let key = KeyMap.ascii(keyCode: keyCode, shifted: modifiers.contains(.shift)), key.isASCIIHangulKey else {
            // Commit once, then leave Enter, Space, Tab, punctuation and
            // navigation to the app. Never insert or synthesize an Enter.
            finish(to: client)
            return false
        }
        validateComposition(in: client)
        let result = composer.input(key)
        update(committed: result.committed, in: client)
        return result.handled
    }
}
