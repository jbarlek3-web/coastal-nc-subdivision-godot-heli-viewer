#!/usr/bin/env python3
"""Copy the proven Godot template + scene data into a runnable project."""
import argparse, shutil, sys
from pathlib import Path
ap = argparse.ArgumentParser(); ap.add_argument("--scene", required=True)
ap.add_argument("--out", required=True); a = ap.parse_args()
tpl = Path(__file__).resolve().parent.parent / "template"
scene = Path(a.scene); out = Path(a.out)
for req in ("scene_clean.json", "ortho.jpg"):
    if not (scene / req).exists(): sys.exit(f"missing {scene/req}")
if out.exists(): shutil.rmtree(out)
shutil.copytree(tpl, out); (out / "data").mkdir(exist_ok=True)
shutil.copy(scene / "scene_clean.json", out / "data/scene_clean.json")
shutil.copy(scene / "ortho.jpg", out / "data/ortho.jpg")
print("project ready:", out)
print("export: GODOT=/path/to/godot scripts/export_web.sh", out)
