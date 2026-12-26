#!/usr/bin/env python3
"""Buyer-runnable: python3 tests/test_scene.py  (no network)"""
import json, sys
from pathlib import Path
sys.path.insert(0, str(Path(__file__).parent.parent / "scripts"))
from build_scene import Projector, frontage_ft, centroid
p = Projector(35.0, -81.0)
x, y = p.xy(-81.0, 35.001); assert abs(x) < 1 and 100 < y < 125, (x, y)
lon, lat = p.lonlat(x, y); assert abs(lat - 35.001) < 1e-6
sq = [[0,0],[100,0],[100,100],[0,100],[0,0]]
edges, ft = frontage_ft(sq, [[[-50,-5],[150,-5]]])
assert ft > 300, ft
edges, ft = frontage_ft(sq, [[[500,500],[600,500]]])
assert ft == 0 and edges == []
assert centroid(sq) == [40.0, 40.0]
print("3/3 tests passed")
