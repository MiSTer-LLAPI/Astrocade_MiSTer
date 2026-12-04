#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Functional proof for Astrocade LLAPI1.2; no Quartus or hardware claims."""
import argparse
import datetime
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

from extract_native_routes import CANONICAL, LLAPI_REFERENCE, UPSTREAM, extract
from test_guide_menu import check as check_guide_menu


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path)
    parser.add_argument("--iverilog", default=os.environ.get("IVERILOG", "iverilog"))
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[2]
    sys.path.insert(0, str(root / "llapi"))
    from build_helpers.functional import source_paths
    output = (args.output or Path(tempfile.mkdtemp(prefix="astrocade-llapi-"))).resolve()
    if output.exists() and any(output.iterdir()):
        raise SystemExit("Use a new empty report directory; never mix different source results")
    output.mkdir(parents=True, exist_ok=True)
    compiler = shutil.which(args.iverilog)
    if not compiler:
        raise SystemExit("iverilog not found; supply --iverilog or IVERILOG")
    runtime = str(Path(compiler).with_name("vvp"))
    results = []
    summary = {
        "accepted_for_functional_review": False,
        "upstream_reference": UPSTREAM, "llapi_reference": LLAPI_REFERENCE,
        "checked_at": datetime.datetime.now(datetime.timezone.utc).isoformat(),
        "driver_version": "1.2", "compiler": compiler, "runtime": runtime,
        "llapi_default_on": True, "osd_banner": "LLAPI 1.2 - Default On",
        "tests": results, "quartus_compiled": False, "rbf_generated": False,
        "timing_accepted": False, "physical_cdc_verified": False,
        "hardware_tested": False, "stable_accepted": False,
        "publication": "not_performed",
    }

    def run(name, command):
        result = subprocess.run(command, cwd=root, text=True, capture_output=True)
        (output / (name + ".log")).write_text(result.stdout + result.stderr)
        if result.returncode:
            raise RuntimeError(f"{name} failed: {result.stdout}{result.stderr}")
        return result.stdout.strip()

    def passed(name, log):
        if "PASS " not in log:
            raise RuntimeError(f"{name} did not reach its non-vacuous PASS checkpoint")
        results.append({"case": name, "passed": True, "result": log.splitlines()[0]})
        print(log.splitlines()[0], flush=True)

    try:
        generated = output / "astrocade_native_routes.sv"
        summary["native_source_guards"] = extract(root, generated)
        passed("source_contracts", "PASS canonical1.2, entire native top restored byte-exact, native keyboard/input/clock/ROM/video/audio/HPS/QIPs/SDCs, default-on menu and sole USER mux")
        passed("guide_menu", check_guide_menu(root))
        rtl = ["llapi/rtl/llapi_protocol.sv", "llapi/rtl/llapi_controller_port.sv",
               "rtl/llapi_snapshot_cdc.sv", "rtl/astrocade_llapi_profile.sv", "rtl/astrocade_llapi_bridge.sv"]
        cases = [("profiles", "tb_profiles", []), ("native_routes", "tb_native_routes", [])]
        cases += [(f"mailbox_{width}_{half}", "tb_snapshot_cdc",
                   [f"-Ptb_snapshot_cdc.WIDTH={width}", f"-Ptb_snapshot_cdc.DEST_HALF={half}"])
                  for width, half in ((1, 7), (30, 7), (30, 35))]
        cases += [(f"serial_bridge_{half}", "tb_serial_bridge", [f"-Ptb_serial_bridge.CORE_HALF_PS={half}"])
                  for half in (35000, 11003)]
        cases += [(f"llapi12_port_ack{ack}", "tb_llapi12_port", [f"-Ptb_llapi12_port.EXTENDED_ACK={ack}"])
                  for ack in (0, 1)]
        for name, top, parameters in cases:
            executable = output / (name + ".vvp")
            sources = rtl + [f"llapi/tests/{top}.sv"]
            if top in ("tb_serial_bridge", "tb_llapi12_port"):
                sources += ["llapi/tests/llapi_test_peer.sv"]
            if top in ("tb_serial_bridge", "tb_native_routes"):
                sources += [str(generated), str(output / "bally_input_fixture.sv")]
            run(name + "_compile", [compiler, "-g2012", "-s", top, *parameters,
                                    "-o", str(executable), *sources])
            passed(name, run(name, [runtime, str(executable)]))
        passed("cdc_inventory", run("cdc_inventory", ["tclsh", "llapi/tests/test_cdc_constraints.tcl", "rtl/llapi_cdc.sdc", "files.qip"]))
        summary["sources_sha256"] = {path: hashlib.sha256((root / path).read_bytes()).hexdigest()
                                     for path in sorted(source_paths(root))}
        summary["accepted_for_functional_review"] = True
    except Exception as exc:
        summary["failure"] = str(exc)
        raise SystemExit(str(exc)) from exc
    finally:
        (output / "VALIDATION.json").write_text(json.dumps(summary, indent=2) + "\n")
    print(f"PASS {len(results)} checks/suites; reports: {output}")


if __name__ == "__main__":
    main()
