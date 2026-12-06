import Carbon
import Foundation

enum InputSource {
    static let abcID = "com.apple.keylayout.ABC"
    static let sunaraeID = "local.inputmethod.Sunarae"

    static func currentIdentifier() -> String? {
        guard let current = TISCopyCurrentKeyboardInputSource()?.takeRetainedValue(),
              let pointer = TISGetInputSourceProperty(current, kTISPropertyInputSourceID) else { return nil }
        let identifier = Unmanaged<CFString>.fromOpaque(pointer).takeUnretainedValue() as String
        return identifier.isEmpty ? nil : identifier
    }

    // Only an explicit hotkey from another source asks macOS to select Sunarae.
    static func handleShortcut(from identifier: String?, language: InputLanguageChoice,
                               secureInput: () -> Bool, selectSunarae: () -> Bool) -> Bool {
        guard let identifier else { return false }
        if identifier == sunaraeID {
            language.toggle()
            return true
        }
        guard !secureInput() else { return true }
        let previous = language.current
        language.select(.korean)
        guard selectSunarae() else {
            language.select(previous)
            return false
        }
        return true
    }

    static func selectSunarae() -> Bool {
        let filter = [kTISPropertyInputSourceID as String: sunaraeID] as CFDictionary
        guard let result = TISCreateInputSourceList(filter, false),
              let sources = result.takeRetainedValue() as? [TISInputSource],
              let source = sources.first else { return false }
        return TISSelectInputSource(source) == noErr
    }
}
