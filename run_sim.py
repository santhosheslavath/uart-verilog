#!/usr/bin/env python3
import argparse
import subprocess
import sys
import time
from pathlib import Path


def run_cmd(cmd: list[str], cwd: Path) -> subprocess.CompletedProcess:
    return subprocess.run(
        cmd,
        cwd=cwd,
        text=True,
        capture_output=True,
    )


def run_single_case(
    repo_root: Path,
    vvp_out: Path,
    clks_per_bit: int | None,
    quiet: bool = False,
) -> tuple[bool, float, str]:
    start = time.perf_counter()

    compile_cmd = [
        "iverilog",
        "-g2012",
        "-o",
        str(vvp_out),
        "rtl/uart_tx.v",
        "rtl/uart_rx.v",
        "tb/uart_tb.v",
    ]
    if clks_per_bit is not None:
        compile_cmd.extend(["-P", f"uart_tb.CLKS_PER_BIT={clks_per_bit}"])

    if not quiet:
        label = f"CLKS_PER_BIT={clks_per_bit}" if clks_per_bit is not None else "default CLKS_PER_BIT"
        print(f"[INFO] Compiling Verilog sources ({label})...")

    comp = run_cmd(compile_cmd, repo_root)
    if comp.returncode != 0:
        elapsed = time.perf_counter() - start
        msg = (comp.stderr or comp.stdout or "iverilog compile error").strip()
        return False, elapsed, msg

    if not quiet:
        print("[INFO] Running vvp simulation...")

    sim = run_cmd(["vvp", str(vvp_out)], repo_root)
    elapsed = time.perf_counter() - start
    output = sim.stdout or ""
    stderr = sim.stderr or ""

    if not quiet and output.strip():
        print(output.strip())
    if stderr.strip():
        print(stderr.strip(), file=sys.stderr)

    passed = (
        sim.returncode == 0
        and "RESULT: PASS" in output
        and "RESULT: FAIL" not in output
    )
    summary = "PASS" if passed else f"FAIL (rc={sim.returncode})"
    return passed, elapsed, summary


def print_sweep_table(results: list[tuple[int, bool, float, str]]) -> None:
    print("\n=== UART Multi-Baud Sweep Summary ===")
    print(f"{'CLKS_PER_BIT':<14} {'Status':<10} {'Time (s)':<10} {'Details'}")
    print("-" * 56)
    for cpb, passed, elapsed, details in results:
        status = "PASS" if passed else "FAIL"
        print(f"{cpb:<14} {status:<10} {elapsed:<10.3f} {details}")
    print("-" * 56)


def main() -> int:
    parser = argparse.ArgumentParser(
        description="Run Icarus Verilog UART simulation and report PASS/FAIL."
    )
    parser.add_argument(
        "--clks-per-bit",
        type=int,
        default=None,
        help="Run a single simulation with a custom CLKS_PER_BIT value (via iverilog -P)",
    )
    parser.add_argument(
        "--sweep",
        nargs="+",
        type=int,
        default=None,
        help="Run multiple CLKS_PER_BIT values in sequence, e.g. --sweep 4 8 16 64",
    )
    parser.add_argument(
        "--wave",
        action="store_true",
        help="Open GTKWave after a passing run (single-run mode)",
    )
    args = parser.parse_args()

    repo_root = Path(__file__).resolve().parent
    sim_dir = repo_root / "sim"
    sim_dir.mkdir(parents=True, exist_ok=True)

    vvp_out = sim_dir / "uart_sim.vvp"
    vcd_out = sim_dir / "uart.vcd"
    gtkw_cfg = sim_dir / "uart.gtkw"

    if args.sweep:
        sweep_results: list[tuple[int, bool, float, str]] = []
        for cpb in args.sweep:
            ok, elapsed, detail = run_single_case(
                repo_root=repo_root,
                vvp_out=vvp_out,
                clks_per_bit=cpb,
                quiet=True,
            )
            sweep_results.append((cpb, ok, elapsed, detail))

        print_sweep_table(sweep_results)
        all_passed = all(item[1] for item in sweep_results)
        print("OVERALL SWEEP STATUS: PASS" if all_passed else "OVERALL SWEEP STATUS: FAIL")
        return 0 if all_passed else 1

    ok, _, detail = run_single_case(
        repo_root=repo_root,
        vvp_out=vvp_out,
        clks_per_bit=args.clks_per_bit,
        quiet=False,
    )

    if ok:
        print("SIMULATION STATUS: PASS")
        if args.wave and vcd_out.exists():
            wave_cmd = ["gtkwave", str(vcd_out)]
            if gtkw_cfg.exists():
                wave_cmd.append(str(gtkw_cfg))
            subprocess.Popen(
                wave_cmd,
                cwd=repo_root,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                start_new_session=True,
            )
        return 0

    print(f"SIMULATION STATUS: FAIL ({detail})")
    return 1


if __name__ == "__main__":
    sys.exit(main())