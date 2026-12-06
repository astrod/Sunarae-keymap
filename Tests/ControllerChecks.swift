import AppKit
import InputMethodKit

private final class ControllerField: NSObject, IMKTextInput {
    let view = NSTextView(frame: NSRect(x: 0, y: 0, width: 300, height: 50))
    var beforeMark: (() -> Void)?
    var beforeInsert: (() -> Void)?
    func insertText(_ s: Any!, replacementRange range: NSRange) {
        let callback = beforeInsert; beforeInsert = nil; callback?()
        view.insertText(s!, replacementRange: range)
    }
    func setMarkedText(_ s: Any!, selectionRange sel: NSRange, replacementRange range: NSRange) {
        let callback = beforeMark; beforeMark = nil; callback?()
        view.setMarkedText(s!, selectedRange: sel, replacementRange: range)
    }
    func markedRange() -> NSRange { view.markedRange() }
    func selectedRange() -> NSRange { fatalError() }
    func attributedSubstring(from r: NSRange) -> NSAttributedString! { fatalError() }
    func length() -> Int { fatalError() }
    func characterIndex(for p: NSPoint, tracking m: IMKLocationToOffsetMappingMode, inMarkedRange b: UnsafeMutablePointer<ObjCBool>!) -> Int { fatalError() }
    func attributes(forCharacterIndex i: Int, lineHeightRectangle r: UnsafeMutablePointer<NSRect>!) -> [AnyHashable: Any]! { fatalError() }
    func validAttributesForMarkedText() -> [Any]! { [] }
    func overrideKeyboard(withKeyboardNamed s: String!) { precondition(s == InputSource.abcID) }
    func selectMode(_ id: String!) { fatalError("Unexpected system mode selection") }
    func supportsUnicode() -> Bool { true }
    func bundleIdentifier() -> String! { "local.sunarae.menucheck" }
    func windowLevel() -> CGWindowLevel { 0 }
    func supportsProperty(_ tag: TSMDocumentPropertyTag) -> Bool { false }
    func uniqueClientIdentifierString() -> String! { nil }
    func string(from r: NSRange, actualRange a: NSRangePointer!) -> String! { fatalError() }
    func firstRect(forCharacterRange r: NSRange, actualRange a: NSRangePointer!) -> NSRect { .zero }
}

// Exercise the controller's NSEvent.characters path and the shared hotkey/menu choice.
func checkControllerOrdering(server: IMKServer) {
    for switchDuringMark in [true, false] {
        let field = ControllerField()
        let controller = InputController(server: server, delegate: nil, client: nil)!
        controller.selectKorean(nil)
        func key(_ code: UInt16, _ characters: String, flags: NSEvent.ModifierFlags = []) -> Bool {
            let event = NSEvent.keyEvent(with: .keyDown, location: .zero, modifierFlags: flags,
                                         timestamp: 1, windowNumber: 0, context: nil,
                                         characters: characters, charactersIgnoringModifiers: characters,
                                         isARepeat: false, keyCode: code)!
            return controller.handle(event, client: field)
        }
        func typeEnglish() {
            precondition(key(7, "X", flags: .shift))
        }
        precondition(key(15, "r"))
        if switchDuringMark {
            field.beforeMark = {
                precondition(InputSource.handleShortcut(from: InputSource.sunaraeID, language: .shared,
                                                        secureInput: { fatalError() }, selectSunarae: { fatalError() }))
                typeEnglish()
            }
            precondition(key(40, "k"))
        } else {
            field.beforeInsert = typeEnglish
            controller.doCommand(by: controller.menu()!.items[1].action, command: [:])
        }
        precondition(field.view.string == (switchDuringMark ? "가X" : "ㄱX"))
        precondition(!field.view.hasMarkedText() && !key(7, "x"))
    }
    print("IMK event ordering passed for shortcut and menu switches")
}
