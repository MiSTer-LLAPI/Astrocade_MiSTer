#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Guide conditions use Main's existing repeated H/h hide semantics.

Reference: MiSTer-devel/Main_MiSTer 5aed6c86986fb84eb2087ac7958750b94d952c8c,
menu.cpp, both loops that consume H/h before the page prefix.
"""
import re

NAMES = ["USB selected", "No LLAPI report", "Bally ID42", "Other LLAPI"]


def visible(entry, mask):
    hidden = False
    while entry[0] in "Hh":
        flag = bool(mask & (1 << int(entry[1])))
        hidden |= flag if entry[0] == "H" else not flag
        entry = entry[2:]
    return None if hidden else entry


def check(root):
    source = (root / "Astrocade.sv").read_text()
    entries = re.findall(r'"((?:[Hh][1-4]){2}P2-,P[12]: [^";]+;)"', source)
    assert len(entries) == 8
    for left in range(4):
        for right in range(4):
            expected = [f"P2-,P1: {NAMES[left]};", f"P2-,P2: {NAMES[right]};"]
            for native_mask in (0, 1, 0xFFE0, 0xFFE1):
                mask = native_mask | (left << 1) | (right << 3)
                shown = [result for entry in entries if (result := visible(entry, mask))]
                assert shown == expected, (left, right, mask, shown)
    for port, bits in ((1, "21:20"), (2, "23:22")):
        assert f"P1O[{bits}],P{port} Input,Bally LLAPI,Analog raw LLAPI,Digital raw LLAPI,USB;" in source
    assert "LLAPI 1.2 - Default On" in source
    assert "Sampled before OSD opened:" in source
    return "PASS Guide:16paired states/Bally42/Other/no-report/USB; native crop mask preserved; default-on manual selections"
