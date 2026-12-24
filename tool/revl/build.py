"""Build the served REVL demonstration tree from the owner's illustration set (the zip's manifest.json + frames/).
usage: python3 tool/revl/build.py <source dir> <output dir>
Writes <out>/revl/manifest.json and copies the frames. Same host and auth as the OwnGym files (owngym/revl/...)."""
import hashlib, json, pathlib, shutil, sys
src, out = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]) / "revl"
m = json.loads((src / "manifest.json").read_text())
(out / "frames").mkdir(parents=True, exist_ok=True)
items = {}
for e in m["exercises"]:
    frames = []
    for f in e["frames"]:
        data = (src / f).read_bytes()
        shutil.copyfile(src / f, out / f)
        frames.append({"p": f, "v": hashlib.sha256(data).hexdigest()[:10]})
    items[e["id"]] = {"f": frames, "ph": e.get("phases", []), "n": e.get("note", ""), "art": e.get("art", "")}
(out / "manifest.json").write_text(json.dumps({"v": 1, "source": m.get("source", ""), "items": items}, separators=(",", ":")))
print(len(items), "exercises,", sum(len(i["f"]) for i in items.values()), "frames")
