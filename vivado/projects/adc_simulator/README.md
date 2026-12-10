# ADC simulator / capture project

This project exercises the simulated and external ADC paths and the Xillybus
snapshot endpoint. The corresponding PS-side viewer is
`scripts/adc_monitor.py` in the companion
[`sz_hf_rx`](https://github.com/guido57/sz_hf_rx) repository.

On Xillinux, with the matching bitstream loaded and the PS repository at
`/root/sz_hf_rx`, run:

```bash
cd /root/sz_hf_rx
python3 scripts/adc_monitor.py --source simulated
```

Use the monitor's source controls to switch between the internal simulator and
the external ADC. To save one capture without opening a GUI, use
`--save /tmp/adc-capture.png --once`. The monitor uses
`/dev/xillybus_read_32` for snapshots and `/dev/xillybus_mem_8` for source
control; it reports an error if the loaded bitstream does not expose the
expected interface.

Vivado entry points in this directory create, open, and build the FPGA design.
The generated workspace is `project/` and is ignored by Git.
