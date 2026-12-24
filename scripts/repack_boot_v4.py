#!/usr/bin/env python3
"""Minimal Android boot image v4 repacker preserving original header & ramdisk."""
import argparse
import struct
from pathlib import Path

BOOT_MAGIC = b"ANDROID!"
PAGE_SIZE = 4096


def align(n: int, p: int = PAGE_SIZE) -> int:
    return ((n + p - 1) // p) * p


def main() -> int:
    ap = argparse.ArgumentParser()
    ap.add_argument("--orig-boot", required=True, type=Path)
    ap.add_argument("--kernel", required=True, type=Path)
    ap.add_argument("--ramdisk", type=Path, help="Optional replacement ramdisk")
    ap.add_argument("--out", required=True, type=Path)
    ap.add_argument("--pad-size", type=int, default=0, help="Pad output to exact partition size (e.g. 67108864)")
    args = ap.parse_args()

    orig = args.orig_boot.read_bytes()
    if orig[:8] != BOOT_MAGIC:
        raise ValueError("Not an ANDROID! boot image")
    hv = struct.unpack_from("<I", orig, 40)[0]
    if hv != 4:
        raise ValueError(f"Expected boot header v4, got v{hv}")

    orig_ksize, orig_rsize, os_ver, hsz = struct.unpack_from("<IIII", orig, 8)
    koff = PAGE_SIZE
    roff = koff + align(orig_ksize)
    ramdisk = args.ramdisk.read_bytes() if args.ramdisk else orig[roff:roff + orig_rsize]
    kernel = args.kernel.read_bytes()

    if kernel[56:60] != b"ARMd":
        raise ValueError("Kernel file does not look like an uncompressed ARM64 Image (missing ARMd magic)")

    header = bytearray(orig[:PAGE_SIZE])
    struct.pack_into("<I", header, 8, len(kernel))
    struct.pack_into("<I", header, 12, len(ramdisk))
    struct.pack_into("<I", header, 1580, 0)  # clear boot_signature_size

    out = bytearray()
    out += header
    out += kernel
    out += b"\x00" * (align(len(kernel)) - len(kernel))
    out += ramdisk
    out += b"\x00" * (align(len(ramdisk)) - len(ramdisk))

    target_size = args.pad_size or len(orig)
    if len(out) > target_size:
        raise ValueError(f"Repacked image ({len(out)} bytes) exceeds target partition size ({target_size} bytes)")
    out += b"\x00" * (target_size - len(out))

    args.out.write_bytes(out)
    print(f"Wrote {args.out} ({len(out)} bytes): kernel={len(kernel)}B, ramdisk={len(ramdisk)}B")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
