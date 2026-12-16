import os
root = r"C:\Users\Administrator\Desktop\11\XYDS\analysis"
needles = [b"returnKeyType", b"UIReturnKeyDone", b"UIReturnKeyDefault", b"KEYBOARD_TYPE_DONE", b"virtual_keyboard_type", b"keep_editing_on_text_submit"]
hits = {}
for dp, dn, fn in os.walk(root):
    for f in fn:
        p = os.path.join(dp, f)
        try:
            if os.path.getsize(p) > 400*1024*1024: continue
            data = open(p, "rb").read()
        except Exception:
            continue
        for n in needles:
            if n in data:
                hits.setdefault(n.decode(), []).append((os.path.relpath(p, root), data.count(n)))
for k, v in hits.items():
    print(k, len(v))
    for a, c in v[:15]:
        print("   ", c, a)
