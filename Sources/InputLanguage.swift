import Foundation

/// IMK controllers and the Carbon hotkey run on the input method's main thread.
enum InputLanguage { case korean, english }

final class InputLanguageChoice {
    static let shared = InputLanguageChoice()
    private(set) var current = InputLanguage.korean
    private(set) var ordersEnglishText = false
    private let sessions = NSHashTable<InputSession>.weakObjects()

    func register(_ session: InputSession) { sessions.add(session) }

    func select(_ language: InputLanguage, from field: (session: InputSession, id: ObjectIdentifier)? = nil) {
        // An editor escape ends text buffering in every session, even in English.
        if field != nil { ordersEnglishText = false }
        guard current != language else { return }
        ordersEnglishText = language == .english && field == nil
        current = language
        if language == .english {
            // Queue every field's commit before the first call back into an editor.
            let live = sessions.allObjects
            for session in live {
                session.queueLanguageChange(currentField: field?.session === session ? field?.id : nil)
            }
            for session in live { session.drainIfIdle() }
        }
    }

    func toggle() { select(current == .korean ? .english : .korean) }
}
