#!/usr/bin/env python3
"""
render_creatures.py (OPTIONAL dev tool, needs python3 + numpy + Pillow)

Renders the JSON written by tools/creature_dump.luau into preview sheets, so the creature art can
be reviewed without Roblox Studio. A small numpy ray caster that understands the five part shapes
CreatureKit uses (ellipsoid, block, wedge, cylinder along X, ball), Lambert + rim lighting, Neon
parts drawn emissive, transparent parts blended over the opaque image.

NOT what Studio shows: no real materials, shadows or bloom. It is for silhouettes, proportions,
colours and evolution-stage readability.

Usage (project root):
  python3 tools/render_creatures.py build/creatures.json docs/gallery
Writes one sheet per tier (6 species x 3 stages) + exiled + an index sheet.
"""
import json
import math
import sys
import os

import numpy as np
from PIL import Image, ImageDraw

TILE = 260
BG_TOP = np.array([0.10, 0.13, 0.16])
BG_BOT = np.array([0.04, 0.05, 0.07])
LIGHT = np.array([-0.45, 0.8, -0.4])
LIGHT = LIGHT / np.linalg.norm(LIGHT)


def part_matrix(p):
    c = p["cf"]
    pos = np.array(c[0:3])
    rot = np.array(c[3:12]).reshape(3, 3)  # rows: R00 R01 R02 / R10 ... (columns are local axes)
    return pos, rot


def intersect_planes(o, d, planes):
    """Convex polyhedron (list of (n, k): n.x <= k) vs rays. Returns t_near, normal index."""
    n_rays = o.shape[0]
    t0 = np.full(n_rays, -1e9)
    t1 = np.full(n_rays, 1e9)
    nidx = np.zeros(n_rays, dtype=int)
    for i, (n, k) in enumerate(planes):
        nd = d @ n
        no = o @ n
        with np.errstate(divide="ignore", invalid="ignore"):
            t = (k - no) / nd
        entering = nd < 0
        exiting = nd > 0
        parallel_out = (nd == 0) & (no > k)
        upd = entering & (t > t0)
        t0 = np.where(upd, t, t0)
        nidx = np.where(upd, i, nidx)
        t1 = np.where(exiting & (t < t1), t, t1)
        t0 = np.where(parallel_out, 1e9, t0)
    hit = (t0 <= t1) & (t0 > 1e-4)
    return np.where(hit, t0, np.inf), nidx


def intersect(part, o, d):
    """o, d: world rays (N,3). Returns t (N,), normals (N,3) in world space."""
    pos, rot = part_matrix(part)
    lo = (o - pos) @ rot  # world -> local (rot columns are local axes)
    ld = d @ rot
    hx, hy, hz = [s / 2 for s in part["size"]]
    shape = part["shape"]
    n_rays = o.shape[0]
    t = np.full(n_rays, np.inf)
    nl = np.zeros((n_rays, 3))
    if shape in ("E", "S"):
        if shape == "S":
            r = min(hx, hy, hz)
            ax = np.array([r, r, r])
        else:
            ax = np.array([hx, hy, hz])
        so = lo / ax
        sd = ld / ax
        a = np.sum(sd * sd, axis=1)
        b = 2 * np.sum(so * sd, axis=1)
        c = np.sum(so * so, axis=1) - 1
        disc = b * b - 4 * a * c
        ok = disc >= 0
        sq = np.sqrt(np.where(ok, disc, 0))
        tt = (-b - sq) / (2 * a)
        ok = ok & (tt > 1e-4)
        t = np.where(ok, tt, np.inf)
        hp = lo + ld * np.where(ok, tt, 0)[:, None]
        nl = hp / (ax * ax)
    elif shape == "C":
        r = min(hy, hz)
        a = ld[:, 1] ** 2 + ld[:, 2] ** 2
        b = 2 * (lo[:, 1] * ld[:, 1] + lo[:, 2] * ld[:, 2])
        c = lo[:, 1] ** 2 + lo[:, 2] ** 2 - r * r
        disc = b * b - 4 * a * c
        ok = (disc >= 0) & (a > 1e-12)
        sq = np.sqrt(np.where(ok, disc, 0))
        with np.errstate(divide="ignore", invalid="ignore"):
            ts = (-b - sq) / (2 * a)
        hx_side = lo[:, 0] + ld[:, 0] * ts
        side_ok = ok & (ts > 1e-4) & (np.abs(hx_side) <= hx)
        t = np.where(side_ok, ts, np.inf)
        hp = lo + ld * np.where(side_ok, ts, 0)[:, None]
        nl = np.stack([np.zeros(n_rays), hp[:, 1], hp[:, 2]], axis=1)
        # caps
        for sgn in (-1, 1):
            with np.errstate(divide="ignore", invalid="ignore"):
                tc = (sgn * hx - lo[:, 0]) / ld[:, 0]
            cp = lo + ld * np.nan_to_num(tc, posinf=0, neginf=0)[:, None]
            cap_ok = (tc > 1e-4) & (cp[:, 1] ** 2 + cp[:, 2] ** 2 <= r * r) & (tc < t)
            t = np.where(cap_ok, tc, t)
            nl = np.where(cap_ok[:, None], np.array([sgn, 0, 0]), nl)
    else:
        planes = [
            (np.array([1.0, 0, 0]), hx), (np.array([-1.0, 0, 0]), hx),
            (np.array([0, 1.0, 0]), hy), (np.array([0, -1.0, 0]), hy),
            (np.array([0, 0, 1.0]), hz), (np.array([0, 0, -1.0]), hz),
        ]
        if shape == "W":
            # solid where y/hy <= z/hz  <=>  y*hz - z*hy <= 0
            n = np.array([0, hz, -hy])
            n = n / np.linalg.norm(n)
            planes = planes[0:2] + [planes[3], planes[4]] + [(n, 0.0)]
        t, idx = intersect_planes(lo, ld, planes)
        normals = np.array([p[0] for p in planes])
        nl = normals[idx]
    nw = nl @ rot.T
    norm = np.linalg.norm(nw, axis=1, keepdims=True)
    nw = nw / np.where(norm == 0, 1, norm)
    return t, nw


def bounds(parts):
    pts = []
    for p in parts:
        pos, _ = part_matrix(p)
        r = max(p["size"]) / 2
        pts.append(pos + r)
        pts.append(pos - r)
    pts = np.array(pts)
    lo, hi = pts.min(axis=0), pts.max(axis=0)
    lo[1] = min(lo[1], 0)
    return lo, hi


def render(parts, size=TILE, frame=None):
    """frame = (lo, hi) of the LARGEST stage, so every stage uses the same camera distance and the
    evolution growth stays visible."""
    lo, hi = frame if frame else bounds(parts)
    center = (lo + hi) / 2
    radius = np.linalg.norm(hi - lo) / 2
    # camera: front-left 3/4 view (model faces -Z)
    yaw = math.radians(-32)
    view_dir = np.array([math.sin(yaw), -0.32, math.cos(yaw)])  # pointing from camera into the scene
    view_dir = view_dir / np.linalg.norm(view_dir)
    view_dir[2] = abs(view_dir[2])  # camera stands at -Z looking toward +Z
    fov = math.radians(30)
    dist = radius / math.sin(fov / 2) * 0.92
    cam = center - view_dir * dist
    fwd = view_dir
    right = np.cross(fwd, np.array([0, 1.0, 0]))
    right /= np.linalg.norm(right)
    up = np.cross(right, fwd)
    ys, xs = np.mgrid[0:size, 0:size]
    u = (xs + 0.5) / size * 2 - 1
    v = 1 - (ys + 0.5) / size * 2
    tanf = math.tan(fov / 2)
    dirs = fwd[None, None, :] + u[..., None] * tanf * -right[None, None, :] * -1 + v[..., None] * tanf * up[None, None, :]
    dirs = dirs.reshape(-1, 3)
    dirs /= np.linalg.norm(dirs, axis=1, keepdims=True)
    origins = np.broadcast_to(cam, dirs.shape).copy()

    n = dirs.shape[0]
    depth = np.full(n, np.inf)
    color = np.zeros((n, 3))
    trans_layers = []
    for p in parts:
        t, nw = intersect(p, origins, dirs)
        base = np.array(p["color"])
        glow = p["mat"] == "Neon"
        lam = np.clip(nw @ LIGHT, 0, 1)
        rim = np.clip(1 - np.abs(np.sum(nw * dirs, axis=1)), 0, 1) ** 3
        if glow:
            shaded = np.clip(base[None, :] * 1.15 + 0.08, 0, 1) * np.ones((n, 1))
        else:
            shaded = base[None, :] * (0.32 + 0.78 * lam[:, None]) + rim[:, None] * 0.18
            if p["mat"] in ("Metal", "CorrodedMetal", "Foil"):
                spec = np.clip(np.sum((LIGHT - dirs) / np.linalg.norm(LIGHT - dirs, axis=1, keepdims=True) * nw, axis=1), 0, 1) ** 24
                shaded = shaded + spec[:, None] * 0.35
        shaded = np.clip(shaded, 0, 1)
        if p["tr"] > 0.05:
            trans_layers.append((t, shaded, p["tr"]))
            continue
        closer = t < depth
        depth = np.where(closer, t, depth)
        color = np.where(closer[:, None], shaded, color)
    hit = np.isfinite(depth)
    # background gradient + ground disk shadow
    grad = (ys.reshape(-1) / size)[:, None]
    bg = BG_TOP[None, :] * (1 - grad) + BG_BOT[None, :] * grad
    img = np.where(hit[:, None], color, bg)
    for t, shaded, tr in trans_layers:
        front = np.isfinite(t) & (t < depth)
        a = (1 - tr) * 0.9
        img = np.where(front[:, None], img * (1 - a) + shaded * a, img)
    # outline: depth discontinuity for readability
    dimg = np.where(hit, depth, 1e9).reshape(size, size)
    edge = np.zeros((size, size), dtype=bool)
    edge[1:, :] |= np.abs(dimg[1:, :] - dimg[:-1, :]) > radius * 0.25
    edge[:, 1:] |= np.abs(dimg[:, 1:] - dimg[:, :-1]) > radius * 0.25
    img = img.reshape(size, size, 3)
    img[edge] = img[edge] * 0.35
    return (np.clip(img, 0, 1) * 255).astype(np.uint8)


def sheet(entries, title, out_path):
    rows = len(entries)
    label_h = 22
    w = TILE * 3
    h = rows * (TILE + label_h) + 34
    canvas = Image.new("RGB", (w, h), (14, 17, 22))
    draw = ImageDraw.Draw(canvas)
    draw.text((10, 10), title, fill=(230, 180, 60))
    for r, e in enumerate(entries):
        y0 = 34 + r * (TILE + label_h)
        frame = bounds(e["stages"][-1]["parts"])
        for s, st in enumerate(e["stages"]):
            img = Image.fromarray(render(st["parts"], frame=frame))
            canvas.paste(img, (s * TILE, y0 + label_h))
        draw.text((8, y0 + 4), f"{e['name']} ({e['id']})   stage 1 / 2 / 3", fill=(120, 220, 210))
    canvas.save(out_path)
    print("wrote", out_path)


def main():
    src = sys.argv[1] if len(sys.argv) > 1 else "build/creatures.json"
    out_dir = sys.argv[2] if len(sys.argv) > 2 else "docs/gallery"
    only = sys.argv[3] if len(sys.argv) > 3 else None
    os.makedirs(out_dir, exist_ok=True)
    data = json.load(open(src))
    species = data["species"]
    if only:
        picked = [e for e in species if e["id"] in only.split(",")]
        sheet(picked, "preview", os.path.join(out_dir, "preview.png"))
        return
    groups = [("tier1", species[0:6]), ("tier2", species[6:12]), ("tier3", species[12:18]),
              ("tier4", species[18:24]), ("exiled", species[24:28])]
    for name, entries in groups:
        sheet(entries, f"Mutant Hunters - {name} species (offline preview render)", os.path.join(out_dir, f"{name}.png"))


if __name__ == "__main__":
    main()
