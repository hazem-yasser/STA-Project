# Member 1: Checkpoint 1, architecture and baseline failure

**Slide:** 0:00–2:30. Introduce the design and its clock, then show that it fails and that Vivado strategies alone can't fix it.
**Your files:** `rtl/v1/*`, `rtl/common/*`, `xdc/board.xdc`, `xdc/cp1.xdc`, `cp1/`.
**Rules:** [00_TEAM_RULES.md](00_TEAM_RULES.md).

## Goal
Deliver RTL v1: the full design with problems 1 to 6 built in on purpose. Constrain it with **only** the board clock and pins, and prove it fails with three implementation strategies.

## Steps
1. Read `rtl/common/sig_gen.v`, `rtl/v1/fir8.v`, `rtl/common/level_meter.v`, `rtl/v1/led_bar.v`, `rtl/v1/clk_rst.v` and `rtl/v1/top.v`. Draw the block diagram yourself once.
2. Check the pins in `xdc/board.xdc` against the ZedBoard board file (Vivado `data/boards/board_files/zed/1.3/part0_pins.xml`).
3. Run the simulation check (on the VM):

   ```bash
   bash sim/run_sim.sh   # on the VM: Vivado xsim, pipelined v2 must equal v1 delayed 3 cycles
   ```

4. Push the sources to VM 1:

   ```bash
   ./scripts/vm.sh push
   ```

5. Run the three strategies, one after another:

   ```bash
   ./scripts/vm.sh run cp1 Default
   ```

   ```bash
   ./scripts/vm.sh run cp1 Explore
   ```

   ```bash
   ./scripts/vm.sh run cp1 ExplorePostRoutePhysOpt
   ```

6. Pull the results:

   ```bash
   ./scripts/vm.sh pull
   ```

7. Fill your section of `docs/REPORT.md` and take the CP1 screenshots listed in `docs/screenshots/README.md`.

## Numbers you must reproduce (reference, `cp1/*/metrics.csv`)

| Run | WNS (ns) | TNS (ns) | Failing endpoints | WHS (ns) | No-clock pins | Unconstrained endpoints | Critical path |
|---|---|---|---|---|---|---|---|
| Default | −4.896 | −146.524 | 45 | +0.164 | 8 | 16 | 9.912 ns (logic 5.186 / net 4.726, 14 levels) |
| Explore | −4.737 | −145.105 | 45 | +0.164 | 8 | 16 | 9.673 ns (logic 5.762 / net 3.911, 15 levels) |
| ExplorePostRoutePhysOpt | −4.568 | −143.109 | 45 | +0.008 | 8 | 16 | 9.546 ns (logic 5.274 / net 4.272, 13 levels) |

- The 45 failing endpoints are the 13 filter output bits plus 32 level-meter bits.
- The filter's **logic delay alone is above 5 ns** in every strategy, so no placement or routing can fix it.

## If you choose to rebuild (choice B)
- Keep the module, port and instance names in the rules file. `sim/run_sim.sh` uses v1 `fir8` as the reference, so keep its latency at 2.
- Your WNS must still be clearly negative on the filter path. `check_timing` must still show the counter clock as `no_clock`. The meter path must still fail at 5 ns, so Member 2 has something to fix.

## Your slide must show
- The block diagram, with the clock (100 → 200 MHz MMCM) and the six problem markers.
- The `check_timing` output: 8 no-clock pins, 6 inputs with no input delay, 8 outputs with no output delay.
- The strategy table above: the best strategy gains only about 0.33 ns against a 4.9 ns deficit.
- The critical path split: about half logic, half routing, 13–15 levels.

## Can you explain it? (answer without notes)
1. Why does the board's 100 MHz go through an MMCM instead of being used directly?
2. Why must the test signal produce a new sample on every cycle? (Hint: what would that allow the leader to ask about the filter?)
3. What does `no_clock` mean, and why is a failure that isn't timed worse than a red one?
4. What do the three strategies change (opt, place, phys_opt, route directives), and why can't they fix this path?
5. What is the difference between WNS and TNS? What do the 45 failing endpoints count?

## Done when
The three `metrics.csv` files are committed, your report section and screenshots are in, and you have rehearsed your slide in under 2.5 minutes.
