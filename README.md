# STA Project (ITI Intake 47, FPGA): ZedBoard static timing analysis

Two designs, each taken from a failing baseline to a timing-clean build, step by step, with every number taken from Vivado 2019.1 reports.

| Folder | Design | Start here |
|---|---|---|
| [`Design_1/`](Design_1/) | first STA design (with its CI workflow) | [`Design_1/README.md`](Design_1/README.md) |
| [`Design_2/`](Design_2/) | single-cycle RISC-V (RV32I subset), no CI | [`Design_2/README.md`](Design_2/README.md), [`Design_2/docs/REPORT.md`](Design_2/docs/REPORT.md) |
| [`docs/`](docs/) | shared plan, report PDF, study guide | [`docs/STA_Project_Report.pdf`](docs/STA_Project_Report.pdf) |

Vivado checkpoints, bitstreams and ILA probe files are not in git (see `.gitignore`); `scripts/cfg.tcl` in each design regenerates them.
