#!/usr/bin/env python3
import json, os

MACRO_W = 683.1
MACRO_H = 416.54
MARGIN = 100.0
DIE_CAP_W = 7300.0
DIE_CAP_H = 5000.0
PITCH = {"met2":0.46, "met3":0.69, "met4":0.46, "met5":1.38}

def layout(cols, rows, mw, mh, cx, cy):
    px = mw + cx
    py = mh + cy
    die_w = max(2*MARGIN + cols*px, 7300.0)
    die_h = max(2*MARGIN + rows*py, 5000.0)
    band_top = MARGIN + (rows-1)*py + mh
    macro_area = cols*rows*mw*mh
    band_area = (cols*px)*(rows*py)
    coverage = 100.0*macro_area/band_area
    cell_region_h = die_h - band_top - MARGIN
    cell_region_area = die_w * max(cell_region_h,0)
    tracks_v = cx / PITCH["met2"]
    tracks_h = cy / PITCH["met3"]
    macro_pins = 9840
    v_channels = max(cols-1,1) + 2
    h_channels = max(rows-1,1) + 2
    nets_per_v = macro_pins / v_channels
    nets_per_h = macro_pins / h_channels
    pressure_v = nets_per_v / max(tracks_v,1e-9)
    pressure_h = nets_per_h / max(tracks_h,1e-9)
    return {"cols":cols,"rows":rows,"macro_w":mw,"macro_h":mh,
        "pitch_x":round(px,2),"pitch_y":round(py,2),
        "channel_x":cx,"channel_y":cy,
        "die_w":round(die_w,1),"die_h":round(die_h,1),
        "die_area":round(die_w*die_h,0),
        "band_top":round(band_top,1),
        "cell_region_h":round(cell_region_h,1),
        "cell_region_area":round(cell_region_area,0),
        "macro_coverage_pct":round(coverage,2),
        "v_channels":v_channels,"h_channels":h_channels,
        "tracks_v_per_channel":round(tracks_v,1),
        "tracks_h_per_channel":round(tracks_h,1),
        "nets_per_v_channel":round(nets_per_v,0),
        "nets_per_h_channel":round(nets_per_h,0),
        "pressure_v":round(pressure_v,2),
        "pressure_h":round(pressure_h,2),
        "fits_die_cap": (die_w<=DIE_CAP_W+1 and die_h<=DIE_CAP_H+1)}

variants = {}
variants["BASE_10x8_c20"] = layout(10,8, MACRO_W, MACRO_H, 20, 20)
for cx in (30,40,50,60):
    variants["A_cx%d_10x8"%cx] = layout(10,8, MACRO_W, MACRO_H, cx, 20)
variants["A_cx40_cy40_10x8"] = layout(10,8, MACRO_W, MACRO_H, 40, 40)
for (c,r) in [(16,5),(10,8),(8,10)]:
    variants["B_rot90_%dx%d"%(c,r)] = layout(c,r, MACRO_H, MACRO_W, 20, 20)
for (c,r) in [(8,10),(5,16)]:
    variants["C_%dx%d"%(c,r)] = layout(c,r, MACRO_W, MACRO_H, 20, 20)
variants["C_8x10_cx40"] = layout(8,10, MACRO_W, MACRO_H, 40, 20)

print(f"{'variant':22s} {'die':>13s} {'area_M':>7s} {'cov%':>6s} {'cwX':>4s} {'cwY':>4s} {'trV':>5s} {'trH':>5s} {'presV':>6s} {'presH':>6s} {'cellH':>7s} {'fit':>4s}")
for k,v in variants.items():
    print(f"{k:22s} {v['die_w']:6.0f}x{v['die_h']:<6.0f} {v['die_area']/1e6:6.2f} {v['macro_coverage_pct']:5.1f} {v['channel_x']:4.0f} {v['channel_y']:4.0f} {v['tracks_v_per_channel']:5.1f} {v['tracks_h_per_channel']:5.1f} {v['pressure_v']:6.2f} {v['pressure_h']:6.2f} {v['cell_region_h']:6.0f} {'Y' if v['fits_die_cap'] else 'N'}")

out = os.path.join(os.path.dirname(__file__), "geom_variants.json")
with open(out,"w") as f:
    json.dump(variants, f, indent=2)
print("saved", out)