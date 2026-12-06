# Sunarae 0.9.0 (37)

## Language switching

Sunarae keeps one language choice across apps. Its Caps Lock shortcut changes that choice in the running input method. Each field owns its marked Hangul. Ongeul also switches internally and passes ordinary English keys to the editor. Sunarae keeps the same input source icon in both languages and shows the choice in the input menu. [Ongeul key routing](https://github.com/hiking90/ongeul/blob/f1576faf8b9101f0331413a943779d0f714967b4/OngeulApp/Sources/HandleKeyDownRouter.swift#L49-L67) · [Ongeul mode choice](https://github.com/hiking90/ongeul/blob/f1576faf8b9101f0331413a943779d0f714967b4/OngeulApp/Sources/InputStateCoordinator.swift#L96-L190)

## Editor checks

A native text view can deliver the next key while handling a Korean mark or commit. The original trial let the editor insert the English letter first. The regression tests exercise both points with the production session and with key events delivered to the input controller.

| Case | Result |
| --- | --- |
| Finish updating 가, switch to English and immediately type x in the same field | 가x |
| Switch to English while ㄱ is marked and type x during its final insertion | ㄱx |
| A and B both have pending Korean text when the user switches | A receives 가x and B receives ㄴy |
| A field with no pending text receives a printable key | The editor receives its original key |
| Escape or Control-[ selects English, then x arrives | The editor receives both keys once |

On a shortcut or menu switch, Sunarae can insert a printable ASCII character after the preceding text in the same field. If the app binds that bare key to a command, it can receive a character during this overlap. Command shortcuts, dead keys and Vim exit keys keep their original events. A terminal fixture sent the session’s output to Vim and Neovim. Both left Insert mode and executed the following x for Escape and Control-[.

## Physical checks on build 36

With Caps Lock mapped to F18, the tester reported immediate Korean/English switching in Chrome without window flashing, the same choice after moving to Ghostty, and working Escape and Control-[ in Vim. Chrome returned to ordinary text in English after a password field. Pressing the configured switch in an ordinary field lets the user choose Korean again. The frequency of overlapping editor calls in Chrome or Ghostty remains unknown. Build 37’s ordering checks used controlled editor callbacks.
