#!/usr/bin/env python3
"""Make the stock Godot 4.7.2 iOS virtual keyboard show a blue "Done/完成" action key.

Why this exists:
  Godot 4.7.2 exposes LineEdit.virtual_keyboard_type with only 8 values
  (DEFAULT/MULTILINE/NUMBER/NUMBER_DECIMAL/PHONE/EMAIL_ADDRESS/PASSWORD/URL).
  There is no KEYBOARD_TYPE_DONE; DisplayServerAppleEmbedded::virtual_keyboard_show()
  only sets keyboardType/textContentType and never sets returnKeyType, so a
  single-line LineEdit shows the grey "return/换行" key on iOS.
  This script patches the exported Xcode project's app.swift (before xcodebuild)
  to install a runtime hook that sets returnKeyType = UIReturnKeyDone on the
  Godot keyboard view whenever the keyboard is about to show (and upgrades the
  bare number pad to numbersAndPunctuation so it also gets a Done key).

Usage: python3 ci/ios_done_key_patch.py <path/to/exported/app.swift>
Idempotent: does nothing if the marker is already present.
"""
import sys
import io

MARKER = "DSWSKeyboardDonePatch"

SWIFT_PATCH = (
    "\n\n// MARK: - DSWS: iOS virtual keyboard shows a blue Done (\"\\u5b8c\\u6210\") action key\n"
    "enum DSWSKeyboardDonePatch {\n"
    "\tprivate static var installed = false\n"
    "\n"
    "\tstatic func install() {\n"
    "\t\tif installed { return }\n"
    "\t\tinstalled = true\n"
    "\t\t_ = NotificationCenter.default.addObserver(forName: UIResponder.keyboardWillShowNotification, object: nil, queue: .main) { _ in\n"
    "\t\t\tlet rawController: GDTViewController? = GDTAppDelegateService.viewController\n"
    "\t\t\tguard let controller = rawController else { return }\n"
    "\t\t\tlet keyboardView: UIView = controller.keyboardView\n"
    "\t\t\tlet traits: NSObject = keyboardView\n"
    "\t\t\tif traits.responds(to: NSSelectorFromString(\"setReturnKeyType:\")) {\n"
    "\t\t\t\tif let currentType = traits.value(forKey: \"keyboardType\") as? Int, currentType == UIKeyboardType.numberPad.rawValue {\n"
    "\t\t\t\t\ttraits.setValue(UIKeyboardType.numbersAndPunctuation.rawValue, forKey: \"keyboardType\")\n"
    "\t\t\t\t}\n"
    "\t\t\t\ttraits.setValue(UIReturnKeyType.done.rawValue, forKey: \"returnKeyType\")\n"
    "\t\t\t\tkeyboardView.reloadInputViews()\n"
    "\t\t\t}\n"
    "\t\t}\n"
    "\t}\n"
    "}\n"
)

ANCHOR = "@UIApplicationDelegateAdaptor(GDTApplicationDelegate.self) var appDelegate\n"


def main():
    if len(sys.argv) != 2:
        print("usage: ios_done_key_patch.py <app.swift>")
        return 2
    path = sys.argv[1]
    with io.open(path, "r", encoding="utf-8") as f:
        text = f.read()
    if MARKER in text:
        print("DSWS patched app.swift already includes the Done-key hook: %s" % path)
        return 0
    if ANCHOR not in text:
        print("ERROR: anchor not found in %s" % path)
        return 1
    text = text.replace(ANCHOR, ANCHOR + "\tinit() {\n\t\tDSWSKeyboardDonePatch.install()\n\t}\n", 1)
    text = text + SWIFT_PATCH
    with io.open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print("DSWS patched app.swift for Done key: %s" % path)
    return 0


if __name__ == "__main__":
    sys.exit(main())