<p align="center"><img src="logo.svg" alt="Helicopter Parcel Viewer Skill" width="420"></p>

## Helicopter Parcel Viewer Skill

The reusable skill lives in [`skill/`](skill/) — it reproduces this flyover for any North Carolina parcel from an address, parcel/APN number, or GPS coordinates: orbit aerial, Fly-in and Land, eye-level walk mode (Shift to sprint), Take Off, D-pad/WASD flight with the nose turning into the direction of travel, layer toggles, web export, and a source-linked property PDF report with utility, septic authority, and septic servicer contacts.

- Start with [`skill/SKILL.md`](skill/SKILL.md) for the workflow.
- NC parcels only. Public GIS visualization, not a survey.
- Live demos (both installable PWAs — fly offline after first load):
  - Coastal NC flyover: https://jbarlek3-web.github.io/helicopter-parcel-viewer-skill/
  - Johnston County flyover: https://jbarlek3-web.github.io/helicopter-parcel-viewer-skill/johnston-161400-07-4875/
  - Landing page: https://jbarlek3-web.github.io/helicopter-parcel-viewer-skill/landing/

# Coastal NC Abandoned Subdivision: Helicopter Parcel Viewer

Interactive 3D review of a representative unbuilt lot in an unincorporated Brunswick County, NC subdivision. The exact location is withheld for privacy.

- Orbit and zoom around the raised terrain slab in Helicopter view.
- Use **Fly-in and Land** to descend to the parcel and walk it at eye level.
- Use **Take Off (Helicopter)** to return to the aerial view.
- An EC135 helicopter model flies the approach and stays parked on the helipad in Walk Mode.
- Helicopter sound effects (hover loop, landing, and takeoff) can be turned on with the **Sound** toggle.

Zoning basis: Brunswick County Unified Development Ordinance, R-7500 district, Table 4-1 (front 25 ft, side 5 ft, rear 9 ft, maximum height 40 ft). Source: https://www.brunswickcountync.gov/DocumentCenter/View/5460

This is a 3D review visualization, not a survey. Utility availability at the lot is unverified.
