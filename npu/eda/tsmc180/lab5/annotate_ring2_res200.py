"""Add RES200 recognition for the PAD series resistors of the frozen ring2 GDS."""

import argparse
import hashlib
import struct
from pathlib import Path

INPUT_SHA256 = "12e7ad6479ffdf704fe50c3aa45ebb514b575c66e9d7f931612ba82ef3036244"
TOP = "mynpu_asic_top_postDummy"
# GDS database units are 0.5 nm. The four vertices match RPDUMMY at R89.
BODY = [(113140, 154390), (116180, 154390), (116180, 159070), (113140, 159070)]
# GDS instance origins and orientation matrices for the nine PDDW0204CDG cells.
PADS = [
    (920000, 0, "N"), (3200000, 0, "N"), (3320000, 3900000, "S"),
    (3900000, 920000, "W"), (0, 1820000, "E"), (0, 2020000, "E"),
    (0, 2220000, "E"), (0, 2420000, "E"), (0, 3320000, "E"),
]
ROTATION = {"N": (1, 0), "W": (0, 1), "S": (-1, 0), "E": (0, -1)}


def record(tag, payload=b""):
    return struct.pack(">HH", len(payload) + 4, tag) + payload


def marker(ox, oy, orientation):
    cosine, sine = ROTATION[orientation]
    coords = bytearray()
    for x, y in BODY + BODY[:1]:
        coords.extend(struct.pack(">ii", ox + cosine*x - sine*y, oy + sine*x + cosine*y))
    return b"".join((
        record(0x0800),                         # BOUNDARY
        record(0x0D02, struct.pack(">H", 255)), # LAYER
        record(0x0E02, struct.pack(">H", 9)),   # DATATYPE
        record(0x1003, coords),                 # XY
        record(0x1100),                         # ENDEL
    ))


def annotate(source, destination):
    data = source.read_bytes()
    if hashlib.sha256(data).hexdigest() != INPUT_SHA256:
        raise ValueError("PAD positions are verified only for the frozen ring2 post-dummy GDS")
    name = TOP.encode("ascii")
    strname = record(0x0606, name + bytes(len(name) % 2))
    end = data.index(strname) + len(strname)
    while data[end+2:end+4] != b"\x07\x00":  # ENDSTR
        size = struct.unpack_from(">H", data, end)[0]
        if size < 4:
            raise ValueError("Invalid GDS record length")
        end += size
    with destination.open("xb") as out:
        out.write(data[:end])
        for pad in PADS:
            out.write(marker(*pad))
        out.write(data[end:])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("source", type=Path)
    parser.add_argument("destination", type=Path)
    args = parser.parse_args()
    annotate(args.source, args.destination)
