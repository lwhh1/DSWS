import re, os
root = r"C:\Users\Administrator\Desktop\项目\小程序\XYDS\DSWS-完整开发包\DSWS-完整开发包\01_源代码"
root2 = r"C:\Users\Administrator\Desktop\11\XYDS\build\dsxy"
for R in (root, root2):
    print("=== ", R)
    total_new = 0
    for dp, dn, fn in os.walk(R):
        if ".godot" in dp: continue
        for f in fn:
            if not (f.endswith(".gd") or f.endswith(".tscn")): continue
            p = os.path.join(dp, f)
            t = open(p, encoding="utf-8", errors="ignore").read()
            if "TextEdit" in t or "CodeEdit" in t:
                print("  TEXTEDIT FOUND:", os.path.relpath(p, R))
            n = len(re.findall(r"LineEdit\s*\.\s*new\s*\(", t))
            if n:
                total_new += n
                has_type = len(re.findall(r"virtual_keyboard_type", t))
                has_en = len(re.findall(r"virtual_keyboard_enabled\s*=\s*true", t))
                has_sub = len(re.findall(r"text_submitted", t))
                has_hide = len(re.findall(r"virtual_keyboard_hide", t))
                print("  %-45s new=%d type=%d enabled=%d submitted=%d hide=%d" % (os.path.relpath(p, R), n, has_type, has_en, has_sub, has_hide))
    print("  total LineEdit.new() =", total_new)
