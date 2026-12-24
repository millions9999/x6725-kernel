#!/usr/bin/env python3
"""Compare MODVERSIONS symbol CRCs between baseline and custom Module.symvers."""
import sys
from pathlib import Path


def load_symvers(path: Path) -> dict[str, tuple[str, str, str]]:
    syms = {}
    for raw in path.read_text(encoding="utf-8", errors="replace").splitlines():
        parts = raw.split("\t")
        if len(parts) < 4:
            continue
        crc, name, mod, export_type = parts[0], parts[1], parts[2], parts[3]
        syms[name] = (crc, mod, export_type)
    return syms


def load_abi_list(path: Path | None) -> set[str] | None:
    if not path or not path.exists():
        return None
    out = set()
    for raw in path.read_text(encoding="utf-8", errors="replace").splitlines():
        s = raw.strip()
        if s and not s.startswith("#") and not s.startswith("["):
            out.add(s)
    return out


def main() -> int:
    if len(sys.argv) < 3:
        print(f"Usage: {sys.argv[0]} BASELINE_SYMVERS CUSTOM_SYMVERS [ABI_SYMBOLLIST_RAW]")
        return 2
    base = load_symvers(Path(sys.argv[1]))
    cust = load_symvers(Path(sys.argv[2]))
    abi = load_abi_list(Path(sys.argv[3])) if len(sys.argv) > 3 else None

    changed_all, removed_all, added_all = [], [], []
    changed_abi, removed_abi = [], []

    for sym, (bcrc, bmod, _) in base.items():
        if sym not in cust:
            removed_all.append(sym)
            if abi and sym in abi:
                removed_abi.append(sym)
        elif cust[sym][0] != bcrc:
            changed_all.append((sym, bcrc, cust[sym][0], bmod))
            if abi and sym in abi:
                changed_abi.append((sym, bcrc, cust[sym][0], bmod))

    for sym in cust:
        if sym not in base:
            added_all.append(sym)

    print(f"Baseline symbols : {len(base)}")
    print(f"Custom symbols   : {len(cust)}")
    print(f"Added symbols    : {len(added_all)}")
    print(f"Removed (ALL)    : {len(removed_all)}")
    print(f"Changed CRC (ALL): {len(changed_all)}")
    if abi is not None:
        print(f"ABI list size    : {len(abi)}")
        print(f"Removed (ABI)    : {len(removed_abi)}")
        print(f"Changed CRC (ABI): {len(changed_abi)}")

    if changed_abi:
        print("\n--- CHANGED ABI SYMBOLS (first 100) ---")
        for sym, bcrc, ccrc, bmod in sorted(changed_abi)[:100]:
            print(f"  {sym}: {bcrc} -> {ccrc} ({bmod})")
    if removed_abi:
        print("\n--- REMOVED ABI SYMBOLS (first 100) ---")
        for sym in sorted(removed_abi)[:100]:
            print(f"  {sym}")
    if abi is None and changed_all:
        print("\n--- CHANGED SYMBOLS (first 100) ---")
        for sym, bcrc, ccrc, bmod in sorted(changed_all)[:100]:
            print(f"  {sym}: {bcrc} -> {ccrc} ({bmod})")

    return 1 if (changed_abi or removed_abi) else 0


if __name__ == "__main__":
    raise SystemExit(main())
