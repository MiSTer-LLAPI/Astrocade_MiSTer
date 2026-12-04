# Astrocade LLAPI 1.2 build contract

This is a source candidate. No Quartus execution, generated RBF, accepted timing,
physical CDC approval or physical controller test is implied by these files.

## Pinned inputs

- Official `MiSTer-devel/Astrocade_MiSTer` master:
  `5173e5078933769095813ce8edb7fd2f574755cf`.
- Reviewed shared transport, adapter, mailbox and build-evidence implementation:
  `MiSTer-LLAPI/ColecoVision_MiSTer@1525e35196f2dfbcb25159abe736af930f2d9dd1`.
  This reference is **not an Astrocade Git ancestor**. The official upstream
  commit must be an ancestor; shared source hashes establish driver reuse.
- Compiler: **17.0.2 Build 602 Lite Edition**, actual version output required.
- Immutable image:
  `raetro/quartus@sha256:55442b161163dc7723e3d4917ce046fcb682478365fe9320756c9a4ae7d7d4ce`.
- Revision: `Astrocade` only. QPF selects Quartus17; native `sys/sys.qip` selects
  version-specific PLL QIPs and the checkout supplies `sys/pll_q17.qip` and its
  native dependencies. This conclusion is based on the source/QIP selection,
  not merely the QPF version label.
- Native machine/video PLL outputs are 14.318180/57.272720 MHz; they remain
  byte-identical to the official source. Functional CDC simulations use two
  different destination clock periods and do not assert physical timing closure.

The two explicit native QSF edits change `LAST_QUARTUS_VERSION` from
`17.0.2 Standard Edition` to `17.0.2 Lite Edition` and the fitter `SEED` from 1
to 2. All other bytes, device, temperature limits (-40..100 C), optimization settings, native timing exceptions,
PLLs and machine files remain unchanged. The scoped mailbox additions live in
`files.qip` and `rtl/llapi_cdc.sdc`; they do not disable optimization globally.

## One bounded placement retry

The preceding seed-1 source, commit
`05d77d6e6da28346de92e656177fcb7a85a62922`, produced an experimental RBF in
[run 47442271150](https://github.com/MiSTer-LLAPI/Astrocade_MiSTer/actions/runs/47442271150).
Compilation, the native STA, both SDC reads and the functional gates passed.
The separate multicorner STA measured one negative hold row: **-0.020 ns slack
and -0.020 ns TNS**, Fast 1100mV 100C, `altera_reserved_tck`. The original
path runs inside generated `sld_hub:auto_hub` JTAG instrumentation from
`irf_reg[12][4]` to `shadow_irf_reg[12][4]`; neither endpoint is LLAPI logic.

The original Fitter already used multi-corner optimization, hold optimization
for All Paths, and Standard Fit. Merely enabling the corresponding defaults
would not change that implementation. This revision tries seed 2 once to obtain
a different placement/routing result; it does not claim that the violation is
fixed. The RTL, all clocks, the SDCs and every acceptance threshold stay exact.
There is no JTAG false path, changed clock constraint, timing waiver or automated
seed sweep. The complete functional/source gates run again because the QSF hash
changed. A new original multicorner report must establish the result; if it still
fails, retain the diagnostic and the unresolved timing status.

## Execute in a clean committed checkout

```sh
python3 -B -m unittest discover -s llapi/build_helpers -p 'test_*.py' -v
python3 -B llapi/tests/run_tests.py --output llapi-reports/functional
python3 -B llapi/build_helpers/latest_upstream.py --manifest llapi/UPSTREAM.json --output llapi-reports/upstream/UPSTREAM-LATEST.json
python3 -B llapi/build_candidate.py --revision Astrocade --functional-receipt llapi-reports/functional/VALIDATION.json --output llapi-reports/build
```

Functional tools are Python3, Icarus Verilog and Tcl. The wrapper runs on the host;
Docker isolates only the pinned Quartus executables. The workflow targets
`feature/llapi12-default-on`. Publish the complete source before the workflow to
avoid compiling an incomplete upload. No write token is retained by checkout.

The live official master is checked before downloading the image and again
immediately before invoking Quartus. A changed, missing or unavailable upstream
ref rejects the build; there is no cached fallback. The functional receipt must
cover exactly the required suites and match the current hash of every active
native source and every reviewed integration/test input.

Each phase logs its start, finish and return code to CI stdout while retaining
the complete original log. Failed/timed-out containers are removed. The wrapper
retains native and separately requested multicorner STA reports, actual SDC file
statuses, synthesis-file evidence, compiler version, source/settings hashes,
generated build ID and any fresh RBF. It rejects tracked source rewrites.

All five timing categories and all four native slow/fast -40/100 C corners must
be present and nonnegative. `Critical Warning (332148): Timing requirements not
met` remains a timing rejection; only that exact message is separated from
constraint-read failures. Every actual SDC error, ignored LLAPI bound, ambiguous
register selection, other critical warning or missing evidence remains fatal.
The synthesis report must contain two real canonical LLAPI engines.

The strict CDC selector requires one exact register for each endpoint and rejects
router-created `~DUPLICATE` copies. The Tcl fixture also checks every preservation
assignment is confined to `llapi_snapshot_cdc`. Thirty consumed payload bits plus
validity and two handshake crossings per port give **66 net bounds of 8 ns**.
This does not claim full-path physical CDC acceptance; inserted mux/routing paths
and all fitted corners still require a separate audit.

Even a successful compile leaves `candidate_accepted=false`,
`stable_accepted=false`, `physical_cdc_passed=false` and hardware validation
pending. A generated RBF is archived as experimental evidence, never silently
promoted to a stable or physically accepted build. Update All publication is a
separate reviewed packaging step under `_SNAC+LLAPI Enhanced/_Experimental`.
