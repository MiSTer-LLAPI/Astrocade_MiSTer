#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Verify the complete native source and extract the production input routes."""
import hashlib
from pathlib import Path
import re
import subprocess

UPSTREAM = "5173e5078933769095813ce8edb7fd2f574755cf"
LLAPI_REFERENCE = "1525e35196f2dfbcb25159abe736af930f2d9dd1"
CANONICAL = {
    "llapi/rtl/llapi_protocol.sv": "e25b23648bab350b452ddf95bc0c02bc0d53407a7751d3ca95de125f6c5de88a",
    "llapi/rtl/llapi_controller_port.sv": "c049811ae75104598d4872e109aef84447cbd41024aec600795968194fb48e75",
    "rtl/llapi_snapshot_cdc.sv": "8ea0b26b738940fc15382c4b032257bb2400003644f874b7f04abd80d9361c27",
    "llapi/tests/llapi_test_peer.sv": "dd01fb3c54b78aad27de09fd83f7cfb5fc7376b4eb82b10fd5522eb0b5ce6b77",
    "llapi/tests/tb_llapi12_port.sv": "38e551c7ba626255b8b1b6797834e6a1ba77f9195f83fc6b1127515854692eb3",
    "llapi/tests/tb_snapshot_cdc.sv": "f547391f5883f95b42caaf0000e8dbe13985e61d07c87cc2c96feba890656400",
}


def between(source, first, last):
    assert source.count(first) == 1, first
    begin = source.index(first)
    assert source.count(last, begin) == 1, last
    return source[begin:source.index(last, begin)]


def git_source(root, path):
    return subprocess.check_output(["git", "show", f"{UPSTREAM}:{path}"], cwd=root)


def native_paths(root):
    names = subprocess.check_output(["git", "ls-tree", "-r", "--name-only", UPSTREAM], cwd=root).decode().splitlines()
    return [name for name in names if not (name.startswith("releases/") and name.endswith(".rbf"))]


def extract(root: Path, destination: Path):
    raw = (root / "Astrocade.sv").read_bytes()
    source = raw.decode()
    original = git_source(root, "Astrocade.sv")
    upstream = original.decode()
    assert not re.search(r"^(<<<<<<<|=======|>>>>>>>)", source, re.M)
    header = between(source, "wire [6:0] llapi_user_out;", "assign {UART_RTS")
    menu = between(source, '\t"-,LLAPI 1.2 - Default On;",', '\t"-;",\n\t"F,BIN;",')
    bridge = between(source, "///////////////////////  LLAPI INPUTS", "wire       joy_swap = status[7];")
    restored = source.replace(header, "assign USER_OUT = '1;\n").replace(menu, "").replace(bridge, "")
    for new, old in {
        "assign BUTTONS   = {1'b0, llapi_osd};": "assign BUTTONS   = 0;",
        ".status_menumask({11'd0, llapi_guide_state, en216p})": ".status_menumask({en216p})",
        "joy_swap ? llapi_joystick1 : llapi_joystick0": "joy_swap ? joystick_1 : joystick_0",
        "joy_swap ? llapi_joystick0 : llapi_joystick1": "joy_swap ? joystick_0 : joystick_1",
        "joy_swap ? llapi_dial1 : llapi_dial0": "joy_swap ? pd1 : pd0",
        "joy_swap ? llapi_dial0 : llapi_dial1": "joy_swap ? pd0 : pd1",
    }.items():
        assert restored.count(new) == 1, new
        restored = restored.replace(new, old, 1)
    assert restored.encode() == original, "Native top differs outside the reviewed LLAPI input/menu substitutions"
    assert "status[21:20]" in header and "status[23:22]" in header
    assert "llapi_input_0 != 2'd3 || llapi_input_1 != 2'd3" in header
    assert "assign USER_OUT = llapi_selected ? llapi_user_out : 7'h7f;" in header
    assert len(re.findall(r"\bassign\s+USER_OUT\s*=", source)) == 1
    assert "LLAPI 1.2 - Default On" in menu and "LLAPI Active" not in menu
    for first, last in ((21, 20), (23, 22)):
        assert f"O[{first}:{last}]" in menu
    native_used = {n for hi, lo in re.findall(r"\bstatus\[(\d+)(?::(\d+))?\]", upstream)
                   for n in range(int(lo or hi), int(hi) + 1)}
    assert not native_used.intersection(range(20, 24)), native_used
    assert "Native Paddle,Left Stick X,Left Stick Y,Right Stick X,Right Stick Y" in source
    assert ".joystick_2(joyc)" in source and ".joystick_3(joyd)" in source
    assert ".reset(reset)" in bridge and ".osd_open(OSD_STATUS)" in bridge
    for path, digest in CANONICAL.items():
        assert hashlib.sha256((root / path).read_bytes()).hexdigest() == digest, path
    files = native_paths(root)
    for name in files:
        if name in {"Astrocade.sv", "files.qip"}:
            continue
        expected = git_source(root, name)
        if name == "Astrocade.qsf":
            original_edition = b'LAST_QUARTUS_VERSION "17.0.2 Standard Edition"'
            assert expected.count(original_edition) == 1
            expected = expected.replace(original_edition, b'LAST_QUARTUS_VERSION "17.0.2 Lite Edition"', 1)
            original_seed = b'set_global_assignment -name SEED 1\r\n'
            assert expected.count(original_seed) == 1
            expected = expected.replace(original_seed, b'set_global_assignment -name SEED 2\r\n', 1)
        assert (root / name).read_bytes() == expected, "Native file changed: " + name
    qip = (root / "files.qip").read_bytes()
    assert qip.startswith(git_source(root, "files.qip")), "Original QIP prefix changed"
    for name in ("llapi/rtl/llapi_protocol.sv", "llapi/rtl/llapi_controller_port.sv",
                 "rtl/llapi_snapshot_cdc.sv", "rtl/astrocade_llapi_profile.sv", "rtl/astrocade_llapi_bridge.sv"):
        assert qip.count(("SYSTEMVERILOG_FILE " + name).encode()) == 1, name
    assert qip.count(b"SDC_FILE rtl/llapi_cdc.sdc") == 1
    assert b"SYSTEMVERILOG_FILE rtl/llapi.sv" not in qip
    production_bridge = (root / "rtl/astrocade_llapi_bridge.sv").read_text()
    assert ".WIDTH(30)" in production_bridge and ".dst_clk(clk_core)" in production_bridge
    assert not re.search(r"\b(force|release)\b", production_bridge)

    # Icarus cannot elaborate the unchanged native unpacked-array initializer.
    # Translate ONLY the two identical zero initializers into equivalent initial
    # loops in the generated simulation copy; no production logic is rewritten.
    native_input = (root / "rtl/Astrocade_input.sv").read_text()
    for name in ("keyboard_matrix", "joystick_matrix"):
        old = f"reg [7:0] {name}[8] = '{{0, 0, 0, 0, 0, 0, 0, 0}};"
        assert native_input.count(old) == 1
        native_input = native_input.replace(old, f"reg [7:0] {name}[8];\ninitial for (integer i=0;i<8;i=i+1) {name}[i]=0;", 1)
    native_input = native_input.replace("module bally_input", "module bally_input_fixture", 1)
    (destination.parent / "bally_input_fixture.sv").write_text(native_input)
    routes = between(source, "///////////////////////  LLAPI INPUTS", "///////////////////////  CLOCK/RESET")
    # Quartus accepts upstream's wire declarations as procedural destinations;
    # Icarus requires variables. Change only this declaration in the fixture.
    old_paddles = "wire  [7:0] pd0,pd1,pd2,pd3;"
    assert routes.count(old_paddles) == 1
    routes = routes.replace(old_paddles, "reg   [7:0] pd0,pd1,pd2,pd3;", 1)
    pot = between(source, "wire [7:0] pot_data =", "////////////////////////////  MEMORY")
    pot = pot.replace("bally_input bally_input", "bally_input_fixture bally_input", 1)
    emitted = '''// Generated from production Astrocade.sv; do not edit.
module astrocade_native_routes (
    input wire CLK_50M, clk_sys, reset, OSD_STATUS, VBlank, en216p,
    input wire [31:0] status,
    input wire [31:0] joystick_0, joystick_1, joyc, joyd,
    input wire [15:0] joystick_la0, joystick_la1, joystick_la2, joystick_la3,
    input wire [15:0] joystick_ra0, joystick_ra1, joystick_ra2, joystick_ra3,
    input wire [7:0] pd_0, pd_1, pd_2, pd_3,
    input wire [10:0] ps2_key,
    input wire [7:0] col_select,
    input wire [3:0] pot_select,
    input wire [6:0] USER_IN,
    output wire [6:0] USER_OUT,
    output wire [1:0] BUTTONS,
    output wire [31:0] game0, game1,
    output wire [31:0] composed0, composed1,
    output wire [7:0] dial0, dial1, dial2, dial3, pot_result, row_data,
    output wire [1:0] connected_result,
    output wire [3:0] guide_result,
    output wire [15:0] menu_mask
);
'''
    emitted += header + "assign BUTTONS = {1'b0, llapi_osd};\n" + routes + pot
    emitted += '''
assign game0 = joya; assign game1 = joyb;
assign composed0 = llapi_joystick0; assign composed1 = llapi_joystick1;
assign dial0 = pda; assign dial1 = pdb; assign dial2 = pdc; assign dial3 = pdd;
assign pot_result = pot_data;
assign connected_result = llapi_connected;
assign guide_result = llapi_guide_state;
assign menu_mask = {11'd0, llapi_guide_state, en216p};
endmodule
'''
    destination.write_text(emitted)
    return {"upstream": UPSTREAM, "llapi_reference": LLAPI_REFERENCE,
            "native_top_restored_byte_exact": True,
            "native_files_compared": files,
            "canonical_files_compared": list(CANONICAL),
            "qsf_change": "Only the LAST_QUARTUS_VERSION Standard-to-Lite label and explicit fitter SEED 1 to 2 attempt",
            "simulation_only_translation": "Two zero unpacked-array initializers become equivalent initial loops; four procedural paddle wires become reg in the fixture only. Native source unchanged.",
            "generated_sha256": hashlib.sha256(emitted.encode()).hexdigest()}
