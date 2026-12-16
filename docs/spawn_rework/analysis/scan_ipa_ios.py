import zipfile
p=r"C:\Users\Administrator\Desktop\11\XYDS\build\ipa2\DSWS-unsigned.ipa"
z=zipfile.ZipFile(p)
big=[(i.filename,i.file_size) for i in z.infolist() if i.file_size>20*1024*1024]
print("big:", big[:5])
for name,sz in big:
    if "/DSWS" in name or name.endswith(".app/DSWS") or "Frameworks" in name:
        data=z.read(name)
        for n in [b"returnKeyType", b"UIReturnKeyDone", b"UIReturnKeyDefault", b"KEYBOARD_TYPE_DONE", b"keyboardType", b"textContentType", b"becomeFirstResponderWithString"]:
            print(name.split("/")[-1], n, data.count(n))
