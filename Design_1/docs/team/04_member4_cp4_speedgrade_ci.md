# Member 4: Checkpoint 4 (speed grade) and integration lead

**Slide:** 8:00–10:00. Answer the instructor's question "when would just buying a faster FPGA have worked?", then close the talk.
**Your files:** `cp4/`, `scripts/flow.tcl`, `scripts/reports.tcl`, `scripts/cfg.tcl`, `scripts/vm.sh`, `sim/`.
**Rules:** [00_TEAM_RULES.md](00_TEAM_RULES.md). You also own the merge order and the final freeze.

## Goal (two jobs)
1. **CP4 experiment:** implement the **unpipelined** v1 filter alone (out-of-context, no pins) on the `-1` (ZedBoard) and `-3` speed grades over a sweep of clock periods. Find the period P\* where `-1` fails but `-3` passes, and show that 200 MHz (5 ns) fails on **both**. Conclusion: a faster chip only helps when the shortfall is within the speed-grade margin; ours at 200 MHz was not, so pipelining was required.
2. **Integration:** keep the scripts working for everyone, merge in order (Member 1 → 2 → 3 → 4), and re-run the whole chain from a clean clone before the presentation.

## Steps: CP4
1. Read `scripts/cfg.tcl` (the `cp4` case). It uses `rtl/v1/fir8.v` only, the `ExplorePostRoutePhysOpt` strategy, and `create_clock` on the `clk` port.
2. Run both grades at 5 ns first:

   ```bash
   ./scripts/vm.sh run cp4 1 5.0
   ```

   ```bash
   ./scripts/vm.sh run cp4 3 5.0
   ```

3. From the two 5 ns results, estimate each grade's minimum period (period − WNS). Then sweep both grades around and between those values, e.g. in 0.5 ns steps. Run **at most two jobs at once**: VM 1's network dropped when three ran together.
4. Pull everything and build the table (`cp4/g<grade>_p<period>/metrics.csv`):

   ```bash
   ./scripts/vm.sh pull
   ```

5. Fill `DATA.cp4` in `docs/STA_Dashboard.html` and the CP4 section of `docs/REPORT.md`.

## Steps: integration
- **Branch protection:** turn it on for `main` on GitHub, requiring one review.
- **Review every PR against 00_TEAM_RULES.md:** frozen names, `metrics.csv` committed, no `.dcp` or `.bit` in git.
- **After each merge, run the simulation check and check that the run's committed numbers match the report:**

  ```bash
  bash sim/run_sim.sh   # on the VM: Vivado xsim, pipelined v2 must equal v1 delayed 3 cycles
  ```

- **Final freeze:** from a clean clone, run `cp1 Default`, `cp2a`, `cp2b`, `cp3`. Any difference from the committed numbers must be explained (Vivado is deterministic for the same inputs and version). Then tag the release `v1.0-presentation` and attach `top.bit` and `top.ltx` to it.

## Numbers you must produce
| Grade | Period (ns) | WNS (ns) | Logic (ns) | Net (ns) | Levels |
|---|---|---|---|---|---|
| -1 | 5.0 | −4.985 | 5.985 | 3.978 | 16 |
| -3 | 5.0 | −2.353 | 4.360 | 3.016 | 15 |
| -3 | 7.0 | −0.256 | 4.076 | 3.204 | 14 |
| -3 | 7.5 | **+0.058** (‑3 limit) | 3.920 | 3.507 | 14 |
| -1 | 8.5 = P\* | **−1.449** (fails) | 5.635 | 4.292 | 15 |
| -3 | 8.5 = P\* | **+0.679** (passes) | 4.175 | 3.669 | 14 |
| -1 | 9.0 | −1.271 | 5.895 | 4.401 | 15 |
| -1 | 9.5 | −0.524 | 5.683 | 4.319 | 15 |
| -1 | 10.0 | −0.167 | 5.653 | 4.492 | 15 |
| -1 | 10.5 | **+0.019** (‑1 limit) | 5.877 | 4.582 | 15 |

Reference values from `cp4/g<grade>_p<period>/metrics.csv` (all runs: ExplorePostRoutePhysOpt, OOC). The 10 runs took about 5 minutes each on VM 1, two at a time.

## Can you explain it? (answer without notes)
1. What is a speed grade, and why is `-3` faster on the same package and pinout?
2. Why run CP4 out-of-context and only on the filter, not on the whole board design?
3. Why does the 5 ns result fail on both grades? Read the logic delay alone.
4. In what kind of situation would upgrading the FPGA be the right engineering answer?
5. What does `sim/run_sim.sh` check, and what can it **not** check? (No timing: STA needs Vivado and the real part.)

## Done when
The sweep table is complete with P\* found, the dashboard and report CP4 sections are filled, `sim/run_sim.sh` passes, the clean-clone re-run matches, and the release is tagged.
