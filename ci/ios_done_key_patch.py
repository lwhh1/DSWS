#!/usr/bin/env python3
"""Make the stock Godot 4.7.2 iOS virtual keyboard show a blue "Done/完成" action key.

Why this exists:
  Godot 4.7.2 exposes LineEdit.virtual_keyboard_type with only 8 values
  (DEFAULT/MULTILINE/NUMBER/NUMBER_DECIMAL/PHONE/EMAIL_ADDRESS/PASSWORD/URL).
  There is no KEYBOARD_TYPE_DONE; DisplayServerAppleEmbedded::virtual_keyboard_show()
  only sets keyboardType/textContentType and never sets returnKeyType, so a
  single-line LineEdit shows the grey "return/换行" key on iOS.

What the exported project actually contains (Godot 4.7.2 Apple Embedded):
  $GAME/build/DSWS/ has only dummy.swift (just "import Foundation") and
  dummy.cpp (plugin glue). The SwiftUI @main entry point is compiled into the
  static libgodot xcframework, so there is no app.swift in the export tree.
  We therefore patch the two editable exported source files:
    * dummy.swift: add a UIKit/ObjC-runtime hook that swizzles
      -[UITextView becomeFirstResponder] for GDTKeyboardInputView: sets
      returnKeyType = .done and upgrades numberPad/decimalPad/phonePad to
      numbersAndPunctuation (which has a Done key), before the keyboard shows.
    * dummy.cpp: add a C++ constructor that dispatch_async_f()'s the Swift
      @_cdecl installer onto the main queue once the app has launched.

Usage: python3 ci/ios_done_key_patch.py <exported-app-dir>
       (expects dummy.swift and dummy.cpp in that directory)
Idempotent: does nothing if the DSWS marker is already present.
"""
import os
import sys
import io

MARKER = "DSWSKeyboardDonePatch"

SWIFT_PATCH = r'''

// MARK: - DSWSKeyboardDonePatch: iOS virtual keyboard uses a blue "Done" (完成) action key
import UIKit
import ObjectiveC

private typealias DSWSBecomeFirstResponderFn = @convention(c) (AnyObject, Selector) -> Bool

private func dsws_configure_keyboard_text_view(_ tv: UITextView) {
	let kt = tv.keyboardType
	if kt == .numberPad || kt == .decimalPad || kt == .phonePad || kt == .asciiCapableNumberPad {
		tv.keyboardType = .numbersAndPunctuation
	}
	tv.returnKeyType = .done
	tv.enablesReturnKeyAutomatically = false
}

enum DSWSKeyboardDonePatch {
	private static var installed = false

	static func install() {
		if installed { return }
		installed = true
		let cls: AnyClass = UITextView.self
		let sel = #selector(UIResponder.becomeFirstResponder)
		guard let method = class_getInstanceMethod(cls, sel) else { return }
		let original = unsafeBitCast(method_getImplementation(method), to: DSWSBecomeFirstResponderFn.self)
		let types = method_getTypeEncoding(method)
		let block: @convention(block) (AnyObject) -> Bool = { obj in
			if let tv = obj as? UITextView {
				dsws_configure_keyboard_text_view(tv)
			}
			return original(obj, sel)
		}
		let imp = imp_implementationWithBlock(block)
		class_replaceMethod(cls, sel, imp, types)
	}
}

@_cdecl("DSWSKeyboardDonePatchInstall")
public func DSWSKeyboardDonePatchInstall(_ context: UnsafeMutableRawPointer?) {
	DSWSKeyboardDonePatch.install()
}
'''

CPP_PATCH = r'''

// MARK: - DSWSKeyboardDonePatch: schedule Swift Done-key hook after app launch
#include <dispatch/dispatch.h>
extern "C" void DSWSKeyboardDonePatchInstall(void *);
__attribute__((constructor)) static void dsws_keyboard_done_patch_ctor() {
	dispatch_async_f(dispatch_get_main_queue(), nullptr, DSWSKeyboardDonePatchInstall);
}
'''


def patch_file(path, patch, marker_line):
    with io.open(path, "r", encoding="utf-8") as f:
        text = f.read()
    if MARKER in text:
        print("DSWS Done-key hook already present in %s" % path)
        return True
    with io.open(path, "w", encoding="utf-8", newline="\n") as f:
        f.write(text + patch)
    print("DSWS patched %s (%s)" % (path, marker_line))
    return True


def main():
    if len(sys.argv) != 2:
        print("usage: ios_done_key_patch.py <exported-app-dir>")
        return 2
    app_dir = sys.argv[1]
    swift_path = os.path.join(app_dir, "dummy.swift")
    cpp_path = os.path.join(app_dir, "dummy.cpp")
    if not (os.path.isfile(swift_path) and os.path.isfile(cpp_path)):
        print("ERROR: expected dummy.swift and dummy.cpp in %s" % app_dir)
        return 1
    patch_file(swift_path, SWIFT_PATCH, "swizzle UITextView becomeFirstResponder")
    patch_file(cpp_path, CPP_PATCH, "constructor -> dispatch_async_f installer")
    return 0


if __name__ == "__main__":
    sys.exit(main())
