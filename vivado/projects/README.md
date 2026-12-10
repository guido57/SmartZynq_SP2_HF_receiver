# Maintained Vivado projects

Only these three designs are maintained as supported board projects:

| Project | FPGA design | Matching PS-side utility |
| --- | --- | --- |
| [`board_test`](board_test/) | Vendor Xillinux PS, Xillybus and board peripherals. | Basic Linux/Xillybus smoke checks documented in its README. |
| [`adc_simulator`](adc_simulator/) | Simulated or external ADC capture path. | `scripts/adc_monitor.py` in the companion `sz_hf_rx` repository. |
| [`hf_ssb_receiver_16ch_pan`](hf_ssb_receiver_16ch_pan/) | Sixteen independently tuned DDC channels, tagged audio, snapshots and panadapter. | `scripts/receiver_web_16ch.py`, which starts `receiver_backend_16ch.py`. |

The PS programs are Linux applications in the companion
[`sz_hf_rx`](https://github.com/guido57/sz_hf_rx) repository. The FPGA designs
provide the Xillybus endpoints and hardware controls those applications use;
the Python programs are not run from Vivado. Each project README contains its
board-side commands and endpoint expectations.

Generated Vivado workspaces belong in each project's `project/` directory and
are ignored by Git. Keep the design reviewable through RTL, XDC, packaged IP,
and Tcl creation/update scripts. Do not commit generated workspaces, bitstreams,
checkpoints, run reports, or simulator output.

Previous receiver variants are preserved under
[`archive/vivado_projects/`](../../archive/vivado_projects/) for reference.
