"""Static checks that catch the mistakes the simulator cannot: files the TOC lists but the repo lacks,
textures the code points at but assets/Media.zip does not have, an emote without an icon."""
import re
import sys
import zipfile

errors = []


def err(msg):
    errors.append(msg)


toc = open("Aurelia.toc", encoding="utf-8").read()
meta = dict(re.findall(r"^##\s*([^:]+):\s*(.*)$", toc, re.M))
files = [l.strip().replace("\\", "/") for l in toc.splitlines() if l.strip() and not l.startswith("#")]
import os
for f in files + ["Bindings.xml", "README.md", "CHANGELOG.md", "LICENSE", "assets/Media.zip"]:
    if not os.path.isfile(f):
        err("missing file: " + f)
ver = meta.get("Version", "")
if not re.match(r"^\d+\.\d+(\.\d+)?(-[A-Za-z0-9.]+)?$", ver):
    err("bad ## Version: %r" % ver)
if not re.search(r"^## +" + re.escape(ver) + r"\b", open("CHANGELOG.md", encoding="utf-8").read(), re.M):
    err("CHANGELOG.md has no '## %s' section (it becomes the CurseForge changelog)" % ver)
for n in re.split(r"\s*,\s*", meta.get("Interface", "")):
    if not n.isdigit():
        err("bad ## Interface: entry %r" % n)

if os.path.isfile("assets/Media.zip"):
    with zipfile.ZipFile("assets/Media.zip") as z:
        if z.testzip():
            err("assets/Media.zip is damaged")
        names = {n.replace("\\", "/") for n in z.namelist()}
    data = open("Data.lua", encoding="utf-8").read()
    keys = re.findall(r'\{key="([a-z0-9_]+)",\s*label="[^"]*",\s*cat=', data)
    if len(keys) != len(set(keys)):
        err("duplicate emote key in Data.lua")
    if len(keys) != 258:
        err("Data.lua lists %d emotes, expected 258" % len(keys))
    for k in keys:
        if "Media/Emotes/%s.tga" % k not in names:
            err("no icon for emote '%s' (Media/Emotes/%s.tga)" % (k, k))
    # every literal texture path in the code must exist
    for f in files:
        if not os.path.isfile(f):
            continue
        src = open(f, encoding="utf-8").read()
        for m in re.finditer(r'ns\.MEDIA\s*\.\.\s*"([A-Za-z0-9_]+)\.tga"', src):
            p = "Media/%s.tga" % m.group(1)
            if p not in names:
                err("%s points at %s, which Media.zip does not have" % (f, p))
    icon = meta.get("IconTexture", "").replace("\\", "/")
    m = re.search(r"AddOns/Aurelia/(Media/.+)$", icon)
    if m and m.group(1) not in names:
        err("## IconTexture points at %s, which Media.zip does not have" % m.group(1))

# key bindings: every action in Bindings.xml needs a label and a handler
xml = open("Bindings.xml", encoding="utf-8").read()
core = open("Core.lua", encoding="utf-8").read()
for act in re.findall(r'<Binding name="([A-Z_]+)"', xml):
    if "BINDING_NAME_" + act not in core:
        err("binding %s has no BINDING_NAME_ label in Core.lua" % act)
for fn in set(re.findall(r"\b([A-Za-z]+_Binding)\(", xml)):
    if "function " + fn not in core:
        err("Bindings.xml calls %s but Core.lua does not define it" % fn)
if errors:
    print("\n".join("::error::" + e for e in errors))
    sys.exit(1)
print("static checks ok: %d emotes, version %s" % (len(keys) if os.path.isfile("assets/Media.zip") else 0, ver))
