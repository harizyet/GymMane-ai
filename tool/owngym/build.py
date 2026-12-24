#!/usr/bin/env python3
"""Builds the OwnGym layer from a local archive (never from the network).

  build.py ARCHIVE_DIR GYMMANE_CATALOGUE_JSON OUT_SERVED_DIR

ARCHIVE_DIR holds exercises.json, SHA256.json and files/ (see tool/owngym/README.md).
GYMMANE_CATALOGUE_JSON is the built-in catalogue export (tool/export_catalogue_test.dart).

Decisions: an exercise present in both libraries with the same id, name and equipment is `approved`
(GymMane keeps its own information; OwnGym supplies the demonstration). An exercise only OwnGym has is
`imported`: OwnGym's information and demonstration are kept as they are. An exercise only GymMane has
keeps GymMane's information and drawing (`no_demo`). Writes crosswalk.json, the served tree with
manifest.json, and lib/fork/owngym_extras.dart."""
import datetime, json, os, shutil, sys

arc, cat_path, served = sys.argv[1:4]
here = os.path.dirname(os.path.abspath(__file__))
repo = os.path.abspath(os.path.join(here, "..", ".."))
og = {e["id"]: e for e in json.load(open(f"{arc}/exercises.json"))["exercises"]}
gm = {e["id"]: e for e in json.load(open(cat_path))["exercises"] if not e["id"].startswith("og-")}
sha = json.load(open(f"{arc}/SHA256.json"))
norm = lambda s: "".join(c for c in s.lower() if c.isalnum())
EQ = {"Bodyweight": "bodyweight", "Dumbbell": "dumbbell", "Barbell": "barbell", "Machine": "machine", "Cable": "cable",
      "Band": "band", "Kettlebell": "kettlebell", "Rings": "rings", "Weighted": "weighted", "Other": "other"}
EQ_BACK = {v: k for k, v in EQ.items()}
MUSCLE = {"abdomen": "abdomen", "abs": "abdomen", "back": "back", "lats": "back", "mid_back": "back", "biceps": "biceps",
          "calves": "calves", "chest": "chest", "forearm": "forearm", "forearms": "forearm", "glutes": "glutes",
          "hamstrings": "hamstrings", "lower_back": "lowerback", "obliques": "obliques", "quads": "quads",
          "shoulders": "shoulders", "front_delts": "shoulders", "rear_delts": "shoulders", "side_delts": "shoulders",
          "traps": "trapezius", "trapezius": "trapezius", "triceps": "triceps"}
TAX = "OwnGym muscle group differs from GymMane's primary muscle; reviewed by name, same movement; GymMane classification kept"
today = datetime.date.today().isoformat()


def files_for(i, e):
    f = {}
    for g in ("female", "male"):
        for k in ("anim", "poster"):
            p = f"web/{k}/{g}/{i}.webp"
            f[p] = sha[p]
    for p in e["media"].get("pictures", []):
        f[p] = sha[p]
    return f


def manifest_item(i, e, f):
    m = {"a": {g: f[f"web/anim/{g}/{i}.webp"][:10] for g in ("female", "male")},
         "p": {g: f[f"web/poster/{g}/{i}.webp"][:10] for g in ("female", "male")}}
    pics = e["media"].get("pictures", [])
    if pics:
        m["pic"] = f[pics[0]][:10]
    return m


# OwnGym-only ids whose normalised name, equipment and muscle group equal a GymMane exercise under a
# different id are the same movement: their demonstration is attached to the GymMane id (reviewed).
alias = {}
for i, o in og.items():
    if i in gm:
        continue
    for gid, g in gm.items():
        if (norm(g["name"]) == norm(o["name"]) and EQ.get(g["equipment"], "") == o["equipment"]
                and (g["primary"] == o["group"] or (g["primary"] == "lowerback" and o["group"] == "lower_back"))):
            alias[i] = gid
print("aliases", alias)
alias_of = {v: k for k, v in alias.items()}
rows, man, extras = [], {}, []
for i in sorted(set(og) | set(gm)):
    if i in alias:
        continue  # represented under its GymMane id below
    o, g = og.get(i), gm.get(i)
    if g and i in alias_of:
        o = og[alias_of[i]]
    r = {"owngym_id": o["id"] if o else None, "gymmane_id": i if g else None, "name": (g or o)["name"],
         "licence": "CC BY 4.0" if o else None, "attribution": "OwnGym exercise library" if o else None,
         "source": "https://owngym-assets.pages.dev/"}
    if o and g:
        same_eq = EQ.get(g["equipment"], g["equipment"].lower()) == o["equipment"]
        ok = norm(o["name"]) == norm(g["name"]) and same_eq
        same_id = o["id"] == i
        mus = g["primary"] == o["group"] or (g["primary"] == "lowerback" and o["group"] == "lower_back")
        r["decision"] = "approved" if ok else "rejected"
        if not same_id:
            r["decision"] = "approved_alias" if ok else "rejected"
            r["note"] = "Same movement under a different id; the OwnGym demonstration is attached to the GymMane id"
        r["checks"] = {"same_id": same_id, "same_name": norm(o["name"]) == norm(g["name"]),
                       "same_equipment": same_eq, "muscle_group_matches": mus}
        if ok and not mus:
            r["note"] = TAX
        if ok:
            r["files"] = files_for(o["id"], o)
            man[i] = manifest_item(o["id"], o, r["files"])
            if not same_id:
                man[i]["s"] = o["id"]  # file name differs from the GymMane id
    elif o:
        r["decision"] = "imported"
        r["note"] = "OwnGym only: OwnGym's information and demonstration are kept as they are"
        r["files"] = files_for(i, o)
        man[i] = manifest_item(i, o, r["files"])
        extras.append(o)
    else:
        r["decision"] = "no_demo"
        r["note"] = "GymMane only: keeps GymMane's information and illustration"
    rows.append(r)

json.dump({"generated": today, "source": "https://owngym-assets.pages.dev/", "licence": "CC BY 4.0",
           "attribution": "OwnGym exercise library", "entries": rows},
          open(f"{here}/crosswalk.json", "w"), indent=1)

shutil.rmtree(served, ignore_errors=True)
n = 0
for r in rows:
    for p in r.get("files", {}):
        os.makedirs(os.path.join(served, os.path.dirname(p)), exist_ok=True)
        shutil.copy2(f"{arc}/files/{p}", os.path.join(served, p))
        n += 1
json.dump({"v": 1, "attribution": "OwnGym exercise library, CC BY 4.0", "generated": today, "items": man},
          open(f"{served}/manifest.json", "w"), separators=(",", ":"))
open(f"{served}/ATTRIBUTION.txt", "w").write(
    "Exercise demonstrations: OwnGym exercise library (https://owngym-assets.pages.dev/), licensed CC BY 4.0 "
    "(https://creativecommons.org/licenses/by/4.0/).\nFiles are unmodified copies of the web animation, poster and "
    "picture WebP files for the exercises listed in manifest.json. Changes: none to the files; selection only.\n")


def q(s):
    return "'" + s.replace("\\", "\\\\").replace("'", "\\'").replace("$", "\\$") + "'"


def lst(xs):
    return "[" + ", ".join(q(x) for x in xs) + "]"


out = ["// GENERATED by tool/owngym/build.py from the OwnGym exercise library (CC BY 4.0). Do not edit.",
       "// Exercises only OwnGym has, kept with OwnGym's own information. The art field is empty: their",
       "// demonstration comes from the OwnGym layer.",
       "import '../catalog/exercise_catalog.dart';", "import '../models/exercise.dart';", "",
       "const List<Exercise> kOwnGymExtras = ["]
for e in extras:
    prim = MUSCLE[e["group"]]
    sec = []
    for s in e["secondary"]:
        m = MUSCLE.get(s)
        if m and m != prim and m not in sec:
            sec.append(m)
    out += ["  Exercise(", f"    id: {q(e['id'])},", f"    name: {q(e['name'])},", f"    primary: {q(prim)},",
            f"    secondary: {lst(sec)},", f"    equipment: {q(EQ_BACK.get(e['equipment'], 'Other'))},",
            f"    difficulty: {q(e['level'].capitalize())},", "    art: '',", f"    steps: {lst(e['steps'])},",
            f"    aliases: {lst(e['aliases'])}," if e["aliases"] else "", f"    kind: {q(e['kind'])},", "  ),"]
out += ["];", "", "/// Everything built in: GymMane's catalogue plus the OwnGym-only additions.",
        "final List<Exercise> kBuiltInExercises = [...kExercises, ...kOwnGymExtras];", ""]
open(f"{repo}/lib/fork/owngym_extras.dart", "w").write("\n".join(l for l in out if l != "" or True))
print("approved", sum(r["decision"].startswith("approved") for r in rows), "imported", len(extras),
      "no_demo", sum(r["decision"] == "no_demo" for r in rows), "files", n)
