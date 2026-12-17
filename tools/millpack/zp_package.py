# zp_package.py zplist.json Archive.zp outdir key=name ...: unpack whole packages of a Mill installer by their object keys, without its tasks
import json, plistlib, sys, os, zlib

p = (json.load(open(sys.argv[1])) if sys.argv[1].endswith(".json") else plistlib.load(open(sys.argv[1], "rb")))[
    "YAAllObjectsPropertiesKey"
]
zp = open(sys.argv[2], "rb")
out = sys.argv[3]
for arg in sys.argv[4:]:
    key, name = arg.split("=", 1)
    root = os.path.join(out, name)
    n = 0
    for f in p[key]["FilesList"]:
        a = f["Attributes"]
        dst = os.path.join(root, f["EntryPath"]) if f["EntryPath"] else root
        t = a.get("NSFileType")
        if t == "NSFileTypeDirectory":
            os.makedirs(dst, exist_ok=True)
            continue
        if t == "NSFileTypeSymbolicLink":
            os.makedirs(os.path.dirname(dst), exist_ok=True)
            tgt = f["SymLinkData"].decode() if isinstance(f.get("SymLinkData"), bytes) else f.get("SymLinkData")
            if tgt is None:
                print("LINK?", f["EntryPath"], [k for k in f])
                continue
            if os.path.lexists(dst):
                os.remove(dst)
            os.symlink(tgt, dst)
            continue
        os.makedirs(os.path.dirname(dst), exist_ok=True)
        for fork in f.get("Forks", []):
            data = b""
            for s in fork["Segments"]:
                zp.seek(s["OffsLO"] + (s.get("OffsHI", 0) << 32))
                raw = zp.read(s["Length"])
                data += (
                    zlib.decompress(raw) if raw[-9] == 0xFF else raw[:-9]
                )  # trailer: flag (ff zlib, 00 stored), size, checksum
            path = dst if not fork["ForkName"] else dst + "/..namedfork/rsrc"
            if not fork["ForkName"]:
                open(dst, "wb").write(data)
            elif data:
                open(path, "wb").write(data)
        if not f.get("Forks"):
            open(dst, "wb").close()
        if os.path.getsize(dst) != a.get("NSFileSize", os.path.getsize(dst)):
            print("SIZE", f["EntryPath"], os.path.getsize(dst), a.get("NSFileSize"))
        os.chmod(dst, a.get("NSFilePosixPermissions", 0o644))
        n += 1
    print(name, n, "files")
