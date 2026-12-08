# Member 2: Checkpoint 2, fixing everything constraints can fix

**Slide:** 2:30–5:00. Show what describing the design correctly to Vivado achieves, and the one RTL clock fix.
**Your files:** `rtl/v1_1/*`, `xdc/cp2a.xdc`, `xdc/cp2b.xdc`, `scripts/hold_trap.tcl`, `cp2/`.
**Rules:** [00_TEAM_RULES.md](00_TEAM_RULES.md).

## Goal
- **CP2a, constraints only:** generated clock for the counter clock (problem 1), multicycle path with the hold trap (problem 3), virtual clock and LED false path (problem 6).
- **CP2b, RTL v1.1:** replace the counter clock with a clock enable (problem 1, real fix).

What remains after CP2 must be only the filter path, which constraints cannot fix.

## Steps
1. Read `xdc/cp2a.xdc` and `xdc/cp2b.xdc` (one file per checkpoint; diff them to see what CP2b drops), and the diff between `rtl/v1/led_bar.v` and `rtl/v1_1/led_bar.v`.
2. Run CP2a:

   ```bash
   ./scripts/vm.sh run cp2a
   ```

3. Run CP2b:

   ```bash
   ./scripts/vm.sh run cp2b
   ```

4. Pull the results:

   ```bash
   ./scripts/vm.sh pull
   ```

5. Open `cp2/cp2a/reports/hold_trap_setup_only.rpt` and `hold_mcp_correct.rpt` side by side. That comparison is your best slide picture.
6. Fill your section of `docs/REPORT.md` and take the CP2 screenshots.

## Numbers you must reproduce (reference)

| Run | WNS (ns) | TNS (ns) | Failing endpoints | WHS (ns) | No-clock pins | Unconstrained |
|---|---|---|---|---|---|---|
| CP1 Default (before) | −4.896 | −146.524 | 45 (13 filter + 32 meter) | +0.164 | 8 | 16 |
| CP2a | −4.924 | −53.342 | 13 | +0.093 | 0 | 0 |
| CP2b | −5.024 | −53.615 | 13 | +0.170 | 0 | 0 |

- **Meter path:** −3.521 ns at 5 ns in CP1. It meets timing with `-setup 4` (20 ns budget).
- **Hold trap:** the meter's hold slack is +0.263 ns with `-setup 4 -hold 3`. With `-setup 4` only it is **−14.803 ns** (`cp2/cp2a/hold_trap.txt`).
- **Counter clock once timed (CP2a):** clk_200 → clk_led clock path skew is 0.982 ns, setup slack +0.684 ns, hold slack only +0.157 ns.
- **Remaining 13 failing endpoints:** all `u_fir/y_out_reg`, i.e. the filter only.

WNS barely moves between CP1 and CP2 because WNS is the filter path. **TNS and endpoint count** are the numbers that show your progress.

## Your slide must show
- A table of TNS and endpoints from CP1 to CP2a to CP2b.
- The hold-trap before/after, with a waveform sketch of which edge the hold check moved to.
- The counter clock going from untimed (`slack inf`, no path group) to timed with 0.98 ns of skew.
- The honest findings:
  - `report_cdc` says "All paths are Safely Timed" but does not analyse inputs from a virtual clock, so the tool can't prove the switches are safe. That's why Member 3 adds synchronisers.
  - `v_clk -> clk_led` is still "Timed" in `clock_interaction.rpt`, because the LED-clock line comes after `set_clock_groups` in `cp2a.xdc`. Constraint order matters.

## If you choose to rebuild (choice B)
- Keep the constraints in separate files exactly as split now (CP2a reads `timing_v2 + gen_clk_led + mcp`, CP2b reads `timing_v2 + mcp`, CP3 reads `timing_v3 + mcp`), because `scripts/cfg.tcl` lists them by name.
- Constraints refer to the frozen cell names (`u_meter/x_reg_reg[*]`, `u_meter/acc_reg_reg[*]`, `u_led/div_reg_reg[1]`). Check `exceptions.rpt` for ignored constraints after every run.
- The multicycle section is repeated in Member 3's `cp3.xdc`. If you change it, change it there too, in the same PR.

## Can you explain it? (answer without notes)
1. Why is `-setup 4` legal for the meter but illegal for the filter?
2. Why does `-setup 4` move the hold check, and why does `-hold 3` move it back to the launch edge?
3. What is a virtual clock, and why are the switch inputs declared asynchronous to clk_200?
4. Why is `set_false_path -to led[*]` honest here? When would it be wrong?
5. Declaring the counter clock made it timed. Why is the clock enable still the better fix?

## Done when
Both CP2 `metrics.csv` files and the hold-trap reports are committed, `report_exceptions` shows no ignored constraints, your report section and screenshots are in, and you can hand over with "what's left needs RTL".
