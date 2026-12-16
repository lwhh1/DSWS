import zipfile, io, re, os
p=r"C:\Users\Administrator\Desktop\11\XYDS\analysis\export_templates.tpz"
z=zipfile.ZipFile(p)
names=[n for n in z.namelist()]
print(len(names))
ios=[n for n in names if 'ios' in n.lower()]
print(ios[:40])
for n in ios:
    data=z.read(n)
    if n.endswith('.zip'):
        z2=zipfile.ZipFile(io.BytesIO(data))
        for m in z2.namelist():
            b=z2.read(m)
            for needle in [b'returnKeyType', b'UIReturnKeyDone', b'UIReturnKeyDefault', b'KeyboardInputView']:
                if needle in b:
                    print(n, m, needle, b.count(needle))
    else:
        for needle in [b'returnKeyType', b'UIReturnKeyDone', b'UIReturnKeyDefault']:
            if needle in data:
                print(n, needle, data.count(needle))
