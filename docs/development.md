# Design and verification notes

The receiver front end is a 64 MS/s NCO mixer and CIC followed by a 255-tap shared FIR. Its measured combined -3 dB width is about 6.7 kHz. The USB/LSB stage uses a 127-tap Hilbert filter and provides approximately 68–71 dB fixed-point image suppression around a 1 kHz test tone.

The maintained design is `hf_ssb_receiver_16ch_pan`: sixteen independently
tuned DDC frontends feed two shared FIR banks and two shared SSB demodulator
banks. It includes tagged audio, snapshot capture and a 256 kHz panadapter.
See its [project guide](../vivado/projects/hf_ssb_receiver_16ch_pan/README.md)
for the clean-checkout build and previously recorded timing/resource results.
Earlier single-channel and eight-channel projects are archived; their results
do not establish the performance of the current design or PS decoder software.

Run the PC tests without hardware:

```bash
python3 -m unittest discover -s tests -p 'test_*.py' -v
```

With Vivado 2026.1 on PATH, run the multichannel behavioral checks from the
repository root (the vector generators require Python 3 and NumPy):

```bash
vivado -mode batch -source scripts/run_ssb_8ch_sim.tcl
vivado -mode batch -source scripts/run_dual_fir_sim.tcl
vivado -mode batch -source scripts/run_dual_ssb_demod_sim.tcl
```

The eight-channel checks exercise each bank's pipeline, control, stream,
frontends, registers and gains; the dual-bank checks cover the sixteen-channel
shared FIR and demodulator composition. These simulations do not validate the
proprietary VGA logic or replace implementation timing and board checks.

Relevant simulations are in `sim/`, including `tb_ft8_ps_tones.sv` and `tb_ft8_ps_upload.sv`. Filter and SSB coefficient generators are in `scripts/`. Historical resource estimates and intermediate DDC work are preserved in `archive/docs/`.

## Test ownership

[tests/](../tests/README.md) contains the mocked PC-side SD deployment tests.
Receiver controls, monitor, audio capture and JTAG lifecycle tests live in
[sz_hf_rx/tests](https://github.com/guido57/sz_hf_rx/tree/main/tests).
RTL simulation stays here; real-board PL–PS checks are documented in the
[software validation guide](https://github.com/guido57/sz_hf_rx/blob/main/docs/hardware_validation.md).
