#!/usr/bin/env python3
"""Erzeugt das 3D-Körpermodell für die Regenerationsansicht (BodyModel.bin).

Das Modell ist komplett prozedural: Der Körper ist ein Signed-Distance-Feld aus
Ellipsoiden und Kegeln, die weich verschmolzen werden. Jeder Muskelgruppe gehören
eigene Formen; Marching Cubes macht daraus ein Dreiecksnetz, und jede Fläche erhält
die Muskelgruppe, deren Form ihr am nächsten liegt. So gibt es keine Fremd-Assets
und keine Lizenzfragen.

Aufruf (aus dem Repo-Wurzelordner):
    pip install numpy scipy scikit-image fast-simplification
    python3 tools/body-model/generate_body.py

Ausgabe: Packages/GravityKit/Sources/DesignSystem/Resources/BodyModel.bin
Format (Little Endian), gelesen von BodyModel.swift:
    "GBM2" | UInt32 Teilezahl | je Teil (Haut oder eine Muskelgruppe):
      UInt8 Namenslänge, Name (UTF-8), UInt32 Vertexzahl, UInt32 Indexzahl,
      Float32 xyz je Vertex, Int8 Normale xyz je Vertex, UInt16 Indizes (Dreiecke)
Koordinaten in Metern, y nach oben, z nach vorne, Füße bei y = 0.
"""
from __future__ import annotations

import math
import struct
import sys
from pathlib import Path

import numpy as np
from skimage.measure import marching_cubes

ROOT = Path(__file__).resolve().parents[2]
OUTPUT = ROOT / "Packages/GravityKit/Sources/DesignSystem/Resources/BodyModel.bin"
VOXEL = 0.0045
TARGET_FACES = 60000
SKIN = "skin"


# MARK: - Formen

def rotation(rx: float = 0, ry: float = 0, rz: float = 0) -> np.ndarray:
    """Drehung in Grad, Reihenfolge z · y · x."""
    ax, ay, az = (math.radians(v) for v in (rx, ry, rz))
    mx = np.array([[1, 0, 0], [0, math.cos(ax), -math.sin(ax)], [0, math.sin(ax), math.cos(ax)]])
    my = np.array([[math.cos(ay), 0, math.sin(ay)], [0, 1, 0], [-math.sin(ay), 0, math.cos(ay)]])
    mz = np.array([[math.cos(az), -math.sin(az), 0], [math.sin(az), math.cos(az), 0], [0, 0, 1]])
    return mz @ my @ mx


class Ellipsoid:
    def __init__(self, center, radii, rot=(0, 0, 0)):
        self.c = np.array(center, float)
        self.r = np.array(radii, float)
        self.m = rotation(*rot).T  # Welt → lokal

    def bounds(self):
        e = self.r.max()
        return self.c - e, self.c + e

    def scaled(self, f):
        e = Ellipsoid(self.c, self.r * f)
        e.m = self.m
        return e

    def mirrored(self):
        e = Ellipsoid((-self.c[0], *self.c[1:]), self.r)
        flip = np.diag([-1.0, 1, 1])
        e.m = flip @ self.m @ flip
        return e

    def sdf(self, p):
        q = (p - self.c) @ self.m.T
        k0 = np.linalg.norm(q / self.r, axis=-1)
        k1 = np.linalg.norm(q / (self.r * self.r), axis=-1)
        return k0 * (k0 - 1.0) / np.maximum(k1, 1e-9)


class Cone:
    """Kapsel mit linear wechselndem Radius."""

    def __init__(self, a, b, ra, rb):
        self.a, self.b = np.array(a, float), np.array(b, float)
        self.ra, self.rb = ra, rb

    def bounds(self):
        r = max(self.ra, self.rb)
        return np.minimum(self.a, self.b) - r, np.maximum(self.a, self.b) + r

    def scaled(self, f):
        return Cone(self.a, self.b, self.ra * f, self.rb * f)

    def mirrored(self):
        return Cone((-self.a[0], *self.a[1:]), (-self.b[0], *self.b[1:]), self.ra, self.rb)

    def sdf(self, p):
        ab = self.b - self.a
        t = np.clip(((p - self.a) @ ab) / (ab @ ab), 0, 1)
        closest = self.a + t[..., None] * ab
        return np.linalg.norm(p - closest, axis=-1) - (self.ra + (self.rb - self.ra) * t)


# MARK: - Körper

def body_parts():
    """(Gruppe, Form, Glättung) für die linke Körperhälfte (x > 0) und die Mitte."""
    center = [  # liegen auf der Mittellinie, werden nicht gespiegelt
        (SKIN, Ellipsoid((0, 1.690, 0.005), (0.072, 0.104, 0.088)), 0.03),   # Schädel
        (SKIN, Ellipsoid((0, 1.618, 0.028), (0.056, 0.052, 0.062)), 0.04),   # Kiefer
        (SKIN, Cone((0, 1.47, -0.012), (0, 1.60, 0.0), 0.056, 0.050), 0.04),  # Hals
        (SKIN, Ellipsoid((0, 1.305, -0.012), (0.140, 0.175, 0.092)), 0.06),  # Brustkorb
        (SKIN, Ellipsoid((0, 1.110, -0.004), (0.124, 0.140, 0.082)), 0.07),  # Bauch
        (SKIN, Ellipsoid((0, 0.940, -0.012), (0.145, 0.100, 0.092)), 0.06),  # Becken
    ]
    side = [
        # Rumpf und Gliedmaßen (Haut)
        (SKIN, Cone((0.02, 1.440, -0.02), (0.190, 1.430, -0.010), 0.050, 0.046), 0.05),  # Schultergürtel
        (SKIN, Cone((0.212, 1.405, -0.005), (0.266, 1.130, 0.000), 0.040, 0.033), 0.03),  # Oberarm
        (SKIN, Cone((0.266, 1.130, 0.000), (0.322, 0.885, 0.030), 0.032, 0.023), 0.02),   # Unterarm
        (SKIN, Ellipsoid((0.338, 0.815, 0.040), (0.019, 0.056, 0.038), (0, 10, 12)), 0.025),  # Hand
        (SKIN, Ellipsoid((0.348, 0.770, 0.055), (0.012, 0.030, 0.012), (20, 0, 8)), 0.012),  # Daumen
        (SKIN, Cone((0.088, 0.900, 0.000), (0.110, 0.500, 0.012), 0.072, 0.046), 0.04),   # Oberschenkel
        (SKIN, Cone((0.110, 0.500, 0.012), (0.118, 0.085, -0.010), 0.045, 0.029), 0.03),  # Unterschenkel
        (SKIN, Ellipsoid((0.124, 0.040, 0.035), (0.039, 0.033, 0.108)), 0.03),            # Fuß

        # Brust: großer Brustmuskel, zur Schulter hin auslaufend
        ("chest", Ellipsoid((0.070, 1.325, 0.064), (0.080, 0.064, 0.040), (0, 0, -14)), 0.010),
        ("chest", Cone((0.085, 1.350, 0.068), (0.168, 1.392, 0.034), 0.036, 0.022), 0.012),
        # Schultern: drei Köpfe des Deltamuskels
        ("frontDelts", Ellipsoid((0.196, 1.395, 0.032), (0.036, 0.064, 0.034), (0, 0, 16)), 0.008),
        ("sideDelts", Ellipsoid((0.228, 1.385, 0.000), (0.034, 0.070, 0.040), (0, 0, 20)), 0.008),
        ("rearDelts", Ellipsoid((0.196, 1.395, -0.036), (0.036, 0.062, 0.034), (0, 0, 16)), 0.008),
        # Rücken
        ("upperBack", Cone((0.012, 1.545, -0.022), (0.150, 1.450, -0.040), 0.032, 0.022), 0.016),  # oberer Trapez
        ("upperBack", Ellipsoid((0.050, 1.410, -0.070), (0.062, 0.090, 0.022), (0, 0, -18)), 0.014),  # mittlerer Trapez
        ("upperBack", Ellipsoid((0.024, 1.300, -0.080), (0.032, 0.090, 0.020), (0, 0, 10)), 0.014),  # unterer Trapez
        ("lats", Ellipsoid((0.110, 1.245, -0.042), (0.045, 0.130, 0.042), (0, 0, 18)), 0.012),
        ("lats", Ellipsoid((0.070, 1.190, -0.068), (0.060, 0.105, 0.024), (0, 0, 25)), 0.014),
        ("lowerBack", Ellipsoid((0.030, 1.050, -0.074), (0.026, 0.105, 0.028)), 0.010),
        # Arme
        ("biceps", Cone((0.230, 1.320, 0.024), (0.258, 1.180, 0.026), 0.032, 0.024), 0.008),
        ("triceps", Cone((0.224, 1.350, -0.024), (0.258, 1.190, -0.020), 0.034, 0.024), 0.008),
        ("triceps", Ellipsoid((0.248, 1.290, -0.012), (0.022, 0.060, 0.026), (0, 0, 10)), 0.008),
        ("forearms", Cone((0.272, 1.110, 0.010), (0.308, 0.945, 0.026), 0.036, 0.025), 0.010),
        ("forearms", Cone((0.262, 1.105, -0.006), (0.300, 0.960, 0.010), 0.030, 0.022), 0.010),
        # Rumpf vorne: Bauchmuskeln in drei Segmenten plus schräge Bauchmuskeln
        ("abs", Ellipsoid((0.027, 1.215, 0.060), (0.026, 0.044, 0.030)), 0.006),
        ("abs", Ellipsoid((0.028, 1.130, 0.064), (0.028, 0.044, 0.030)), 0.006),
        ("abs", Ellipsoid((0.028, 1.040, 0.062), (0.028, 0.052, 0.030)), 0.006),
        ("abs", Ellipsoid((0.020, 0.960, 0.055), (0.024, 0.040, 0.028)), 0.010),
        ("abs", Ellipsoid((0.098, 1.090, 0.030), (0.040, 0.100, 0.050), (0, 0, -12)), 0.012),  # schräge
        # Beine
        ("glutes", Ellipsoid((0.070, 0.885, -0.058), (0.066, 0.076, 0.036), (0, 0, -10)), 0.018),
        ("abductors", Ellipsoid((0.145, 0.920, -0.010), (0.034, 0.070, 0.050), (0, 0, -8)), 0.012),
        ("quads", Ellipsoid((0.132, 0.700, 0.012), (0.042, 0.170, 0.050), (0, 0, 4)), 0.008),  # außen
        ("quads", Ellipsoid((0.097, 0.730, 0.050), (0.040, 0.165, 0.038), (0, 0, 4)), 0.008),  # gerade
        ("quads", Ellipsoid((0.080, 0.590, 0.038), (0.036, 0.075, 0.040), (0, 0, -10)), 0.008),  # innen (Träne)
        ("quads", Ellipsoid((0.110, 0.515, 0.034), (0.042, 0.060, 0.032)), 0.012),  # Ansatz über dem Knie
        ("adductors", Ellipsoid((0.050, 0.775, 0.004), (0.032, 0.125, 0.048), (0, 0, -8)), 0.010),
        ("hamstrings", Ellipsoid((0.118, 0.700, -0.040), (0.036, 0.160, 0.040), (0, 0, 3)), 0.008),
        ("hamstrings", Ellipsoid((0.078, 0.705, -0.042), (0.034, 0.160, 0.040), (0, 0, -3)), 0.008),
        ("calves", Ellipsoid((0.128, 0.375, -0.030), (0.030, 0.095, 0.040)), 0.008),
        ("calves", Ellipsoid((0.098, 0.360, -0.030), (0.032, 0.105, 0.040)), 0.008),
        ("calves", Cone((0.108, 0.320, 0.020), (0.118, 0.110, 0.012), 0.020, 0.014), 0.010),  # Schienbeinmuskel (zählt zum Unterschenkel)
    ]
    mirrored = [(g, s.mirrored(), k) for g, s, k in side]
    return center + side + mirrored


def smin(a, b, k):
    h = np.maximum(k - np.abs(a - b), 0.0) / k
    return np.minimum(a, b) - h * h * k * 0.25


# MARK: - Netz

class Grid:
    def __init__(self):
        self.lo = np.array([-0.40, -0.02, -0.18])
        hi = np.array([0.40, 1.82, 0.20])
        self.axes = [np.arange(self.lo[i], hi[i] + VOXEL, VOXEL) for i in range(3)]
        self.shape = tuple(len(a) for a in self.axes)

    def window(self, bmin, bmax):
        return tuple(slice(*np.searchsorted(a, [bmin[i], bmax[i]])) for i, a in enumerate(self.axes))

    def points(self, window):
        return np.stack(np.meshgrid(*(a[w] for a, w in zip(self.axes, window)), indexing="ij"), axis=-1)


# Muskeln formen die Oberfläche nur dezent: Für die Form werden sie verkleinert und
# weich eingeblendet, damit sie nicht wie aufgesetzte Polster wirken. Für die Zuordnung
# der Flächen zu Muskelgruppen (region_fields) zählen die vollen Formen.
MUSCLE_RELIEF = 0.9
MUSCLE_SMOOTHING = 3.0


def surface_parts(parts):
    """Formen für die Körperoberfläche: Haut zuerst, dann die abgeflachten Muskeln."""
    skin = [p for p in parts if p[0] == SKIN]
    muscles = [(g, s.scaled(MUSCLE_RELIEF), k * MUSCLE_SMOOTHING) for g, s, k in parts if g != SKIN]
    return skin + muscles


def body_field(grid, parts):
    field = np.full(grid.shape, 1.0, dtype=np.float32)
    for _, shape, k in surface_parts(parts):
        bmin, bmax = shape.bounds()
        w = grid.window(bmin - k - 0.02, bmax + k + 0.02)
        field[w] = smin(field[w], shape.sdf(grid.points(w)).astype(np.float32), k)
    return field


def group_distance(grid, shapes):
    """Abstand zur nächsten Form der Gruppe; außerhalb des Fensters groß."""
    d = np.full(grid.shape, 1.0, dtype=np.float32)
    for shape in shapes:
        bmin, bmax = shape.bounds()
        w = grid.window(bmin - 0.03, bmax + 0.03)
        d[w] = np.minimum(d[w], shape.sdf(grid.points(w)).astype(np.float32))
    return d


LABEL_DISTANCE = 0.026
# Breite der dunklen Rille zwischen zwei Muskelgruppen (als Abstandsdifferenz).
GROOVE = 0.003


def region_fields(grid, parts):
    """Je Gruppe ein Feld, das innerhalb ihres Bereichs negativ ist.

    Ein Punkt gehört zur Muskelgruppe mit dem kleinsten Abstand, wenn dieser unter
    LABEL_DISTANCE liegt, sonst zur Haut. Die Grenzen werden in 3D geschnitten, damit
    sie auf der Oberfläche als glatte Linien erscheinen.
    """
    names = sorted({g for g, _, _ in parts if g != SKIN})
    distances = {n: group_distance(grid, [s for g, s, _ in parts if g == n]) for n in names}
    stack = np.stack([distances[n] for n in names])
    order = np.argsort(stack, axis=0)
    best = np.take_along_axis(stack, order[:1], axis=0)[0]
    second = np.take_along_axis(stack, order[1:2], axis=0)[0]
    regions = {}
    for i, n in enumerate(names):
        other = np.where(order[0] == i, second, best)
        regions[n] = np.maximum(distances[n] - LABEL_DISTANCE, distances[n] - other + GROOVE)
    # Haut ist alles, was zu keiner Muskelgruppe gehört, auch die schmalen Rillen dazwischen.
    regions[SKIN] = -np.min(np.stack(list(regions.values())), axis=0)
    return regions


def field_at(points, parts):
    f = np.full(len(points), 1.0)
    for _, shape, k in surface_parts(parts):
        f = smin(f, shape.sdf(points), k)
    return f


def gradient_normals(points, parts):
    """Normale aus dem Gradienten des gesamten Feldes (glatt über Muskelgrenzen hinweg)."""
    e = 0.0015
    n = np.stack([field_at(points + d, parts) - field_at(points - d, parts) for d in np.eye(3) * e], axis=-1)
    return n / np.linalg.norm(n, axis=-1, keepdims=True)


def main():
    import fast_simplification

    parts = body_parts()
    grid = Grid()
    body = body_field(grid, parts)
    regions = region_fields(grid, parts)

    pieces = {}
    for name, region in regions.items():
        piece = np.maximum(body, region)
        if piece.min() >= 0:
            continue
        verts, faces, _, _ = marching_cubes(piece, level=0.0, spacing=(VOXEL,) * 3)
        pieces[name] = (verts + grid.lo, faces)
    total = sum(len(f) for _, f in pieces.values())
    print(f"Marching Cubes: {total} Flächen", file=sys.stderr)

    OUTPUT.parent.mkdir(parents=True, exist_ok=True)
    with OUTPUT.open("wb") as out:
        out.write(b"GBM2")
        out.write(struct.pack("<I", len(pieces)))
        for name in [SKIN] + sorted(n for n in pieces if n != SKIN):
            verts, faces = pieces[name]
            target = max(200, int(TARGET_FACES * len(faces) / total))
            verts, faces = fast_simplification.simplify(verts.astype(np.float32), faces, 1 - target / len(faces))
            assert len(verts) < 65536
            normals = gradient_normals(verts.astype(float), parts)
            encoded = name.encode()
            out.write(struct.pack("<B", len(encoded)) + encoded)
            out.write(struct.pack("<II", len(verts), faces.size))
            out.write(verts.astype("<f4").tobytes())
            out.write(np.clip(np.round(normals * 127), -127, 127).astype(np.int8).tobytes())
            out.write(faces.astype("<u2").tobytes())
            print(f"  {name}: {len(verts)} Vertices, {len(faces)} Flächen", file=sys.stderr)
    print(f"Geschrieben: {OUTPUT.relative_to(ROOT)} ({OUTPUT.stat().st_size // 1024} KB)", file=sys.stderr)


if __name__ == "__main__":
    main()
