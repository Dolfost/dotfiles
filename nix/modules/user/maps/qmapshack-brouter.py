"""Pin QMapShack's local BRouter setup in its (mutable) QMapShack.conf.

usage: qmapshack-brouter.py CONF PROFILES KEY=VALUE...

Rewrites only the given brouter keys and the local profile list inside the
[Route] section; everything else in the file is left as QMapShack wrote it.
"""
import os
import sys

conf, profiles, *pairs = sys.argv[1:]

managed = {}
for pair in pairs:
    key, value = pair.split("=", 1)
    managed["brouter\\" + key] = value
names = profiles.split(",")
managed["brouter\\local\\size"] = str(len(names))
for i, name in enumerate(names, 1):
    managed[f"brouter\\local\\{i}\\profile"] = name

try:
    with open(conf) as f:
        old = f.read().splitlines()
except FileNotFoundError:
    old = []

if "[Route]" not in old:
    old += ["[Route]"]

new = []
section = None
for line in old:
    if line.startswith("["):
        section = line
        new.append(line)
        if section == "[Route]":
            new += [f"{k}={v}" for k, v in managed.items()]
        continue
    key = line.split("=", 1)[0]
    if section == "[Route]" and (key in managed or key.startswith("brouter\\local\\")):
        continue
    new.append(line)

# Compare order-insensitively: QMapShack sorts the keys when it saves.
if sorted(new) != sorted(old):
    os.makedirs(os.path.dirname(conf), exist_ok=True)
    tmp = conf + ".tmp"
    with open(tmp, "w") as f:
        f.write("\n".join(new) + "\n")
    os.replace(tmp, conf)
    print(f"pinned BRouter settings in {conf}")
