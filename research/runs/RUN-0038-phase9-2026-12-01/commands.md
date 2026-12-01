# RUN-0038 — Commands

```bash
# Floorplan
PHYS_TAG=fp1 openroad -no_init -no_splash -exit -threads 8 physical/01_floorplan.tcl

# Placement
PHYS_TAG=fp1 openroad -no_init -no_splash -exit -threads 8 physical/02_place.tcl

# Report placed
PHYS_TAG=fp1 openroad -no_init -no_splash -exit -threads 8 physical/99_report_placed.tcl

# Global route (pre-repair placed DB, 5 iterations)
PHYS_TAG=fp1 IN_ODB=.../physical/fp1/placed.odb openroad ... physical/03_route_prereq.tcl

# Geometry analysis
python3 audit/geom_analysis.py
```