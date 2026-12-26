#!/usr/bin/env python3
"""Property PDF report bundled with the flyover. Stdlib-only minimal PDF
writer (text + clickable link annotations) — no reportlab/fpdf needed.
Source-grounded: every data point carries its source URL. No owner mailing.
"""
import argparse, json
from pathlib import Path

def esc(s): return str(s).replace("\\", "\\\\").replace("(", "\\(").replace(")", "\\)")

def build_pdf(pages, out):
    """pages: list of (lines, links) ; lines=[(x,y,size,text)], links=[(x,y,w,url)]"""
    objs, offsets = [], []
    def add(body): objs.append(body if isinstance(body, bytes) else body.encode()); return len(objs)
    font = add("<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>")
    font_b = add("<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica-Bold >>")
    page_ids = []
    for lines, links in pages:
        stream = []
        for x, y, size, bold, text in lines:
            stream.append(f"BT /{'FB' if bold else 'F'} {size} Tf {x} {y} Td ({esc(text)}) Tj ET")
        content = add(f"<< /Length {len(chr(10).join(stream))} >>\nstream\n" +
                      "\n".join(stream) + "\nendstream")
        annots = ""
        if links:
            ids = []
            for x, y, w, url in links:
                ids.append(add(f"<< /Type /Annot /Subtype /Link /Rect [{x} {y-2} {x+w} {y+11}] "
                               f"/Border [0 0 0] /A << /S /URI /URI ({esc(url)}) >> >>"))
            annots = " /Annots [" + " ".join(f"{i} 0 R" for i in ids) + "]"
        page_ids.append(add(f"<< /Type /Page /Parent PAGES 0 R /MediaBox [0 0 612 792] "
                            f"/Resources << /Font << /F {font} 0 R /FB {font_b} 0 R >> >> "
                            f"/Contents {content} 0 R{annots} >>"))
    pages_id = add("<< /Type /Pages /Kids [" +
                   " ".join(f"{i} 0 R" for i in page_ids) + f"] /Count {len(page_ids)} >>")
    objs = [o.replace(b"PAGES", str(pages_id).encode()) for o in objs]
    catalog = add(f"<< /Type /Catalog /Pages {pages_id} 0 R >>")
    buf = bytearray(b"%PDF-1.4\n")
    for i, body in enumerate(objs, 1):
        offsets.append(len(buf)); buf += f"{i} 0 obj\n".encode() + body + b"\nendobj\n"
    xref = len(buf)
    buf += f"xref\n0 {len(objs)+1}\n0000000000 65535 f \n".encode()
    for o in offsets: buf += f"{o:010d} 00000 n \n".encode()
    buf += (f"trailer\n<< /Size {len(objs)+1} /Root {catalog} 0 R >>\n"
            f"startxref\n{xref}\n%%EOF\n").encode()
    Path(out).write_bytes(bytes(buf))

def main():
    ap = argparse.ArgumentParser(); ap.add_argument("--scene", required=True)
    ap.add_argument("--comps", help="JSON list of {address, detail, url}")
    ap.add_argument("--contacts", help="JSON {section: [{name, phone, url, note}]}")
    ap.add_argument("--out", default=None); a = ap.parse_args()
    scene = Path(a.scene)
    d = json.loads((scene / "scene_clean.json").read_text())
    p = d.get("parcel", {}); lines, links = [], []
    y = [740]
    def line(text, size=11, bold=False, dy=17):
        lines.append((54, y[0], size, bold, text[:105])); y[0] -= dy
    def link(label, url):
        lines.append((54, y[0], 9, False, label[:105]))
        links.append((54, y[0], 500, url)); y[0] -= 14
    line("Property Report — Helicopter Parcel Viewer Skill", 16, True, 26)
    line(f"Parcel {p.get('apn','')} — {p.get('county','')} County, NC", 13, True, 24)
    for label, value in d.get("summary", []):
        line(f"{label}: {value}")
    line("")
    line("Access / frontage", 12, True)
    ft = p.get("frontage_ft", 0)
    line(f"Mapped road frontage {ft} ft." + (" ACCESS FLAG: no mapped frontage — "
         "possible landlocked parcel; legal access/easement must be verified "
         "by deed/title search before any reliance." if ft < 1 else
         " Screening only; legal access requires deed/title verification."), dy=30)
    line("Flood / wetlands / terrain", 12, True)
    line(f"Flood: {p.get('flood','Unknown')} (FEMA NFHL, screening)")
    line(f"Wetland polygons in view: {len(d.get('wetlands',[]))} (USFWS NWI, screening, not delineation)")
    line(f"Elevation {p.get('z_min',0):.0f}-{p.get('z_max',0):.0f} m (USGS 3DEP sample), "
         f"vertical exaggeration {d.get('ve',2)}x in viewer", dy=30)
    if a.comps:
        line("Sold comps (address + source)", 12, True)
        for c in json.loads(Path(a.comps).read_text()):
            line(f"{c['address']} — {c.get('detail','')}", 10, dy=14)
            link(c["url"], c["url"])
        y[0] -= 10
    if a.contacts:
        contacts = json.loads(Path(a.contacts).read_text())
        for section, items in contacts.items():
            line(section, 12, True)
            for c in items:
                line(f"{c['name']} — {c.get('phone','Unknown')}" +
                     (f" ({c['note']})" if c.get("note") else ""), 10, dy=14)
                if c.get("url"): link(c["url"], c["url"])
            y[0] -= 8
    line("Unknowns", 12, True)
    for u in ["Legal access / recorded easement", "Zoning confirmation with county planning",
              "Water/sewer availability and tap fees", "Septic suitability",
              "Wetland delineation", "Tax / lien / probate status"]:
        line(f"- {u}: Unknown unless separately verified with source")
    y[0] -= 8
    line("Sources (clickable)", 12, True)
    for label, url in d.get("sources", []):
        link(f"{label}: {url}", url)
    y[0] -= 8
    line("Public GIS/DEM/imagery visualization — not a survey, not a legal", 9)
    line("replica, not proof of buildability, utilities, or zoning.", 9)
    out = a.out or str(scene / "property-report.pdf")
    build_pdf([(lines, links)], out); print("wrote", out)

if __name__ == "__main__":
    main()
