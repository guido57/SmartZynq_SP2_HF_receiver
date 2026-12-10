# SmartZynq SP2 multichannel FT8, WSPR and SSB receiver

## Overview

**SmartZynq SP2 is now a multichannel HF receiver and FT8/WSPR decoding
system, with SSB audio listening.** The FPGA provides sixteen independently
tuned receive channels, while the companion Linux software handles decoding
and the browser interface.

The intended simultaneous operating configuration is **up to 10 FT8 channels,
4 WSPR channels, and one SSB audio channel**. The FT8 and WSPR counts are
provisional pending confirmation of the software limits and sustained decoding
performance on the board; sixteen FPGA channels alone do not establish the
simultaneous decoder capacity.

- This repository contains the programmable-logic designs for an HF receiver on the HelloFPGA SmartZynq SP2 V1.3B.
It retains the vendor Xillinux platform, including HDMI, Ethernet, SSH and Xillybus.
- The supported designs cover a vendor-compatible board test, ADC capture, and the sixteen-channel HF receiver.
- The ready-to-run SD image combines the tested PL boot files with the receiver software for an immediate demonstration.
- The companion [sz_hf_rx](https://github.com/guido57/sz_hf_rx) repository provides the ARM Cortex-A9 decoding software, receiver web interface and Linux utilities.


## Hardware

The receiver uses two readily available boards: 
- a HelloFPGA **SmartZynq SP2** for FPGA DSP, Linux control plane, HDMI display and Ethernet connection
- and an **AD9248-65** dual 14-bit ADC board, which is the acquisition front end

The FPGA generates the 64 MHz sampling clock and receives the ADC's parallel CMOS data through J6. The maintained receiver creates sixteen independently tuned receive channels from the same sampled RF or IF input, with shared filtering and SSB demodulation, tagged audio, snapshots and a panadapter.

![Receiver signal path](docs/images/block-diagram.png)

Notes:
- The current receiver uses ADC channel A only; its B channel remains available for later work.
- The ADC board is not a complete HF front end by itself, it optionally needs: a suitable input protection, gain or attenuation and anti-alias filtering.

![SmartZynq SP2 and AD9248 acquisition board](docs/images/the_two_boards.jpg)

The individual boards and their assembly are documented here: https://hackaday.io/project/206722-hf-receiver-on-adc-and-fpga.

## Ready-to-run receiver SD image

The best way to start is to test the ready SD image. It's not only a demo, but it's also the starting point for understanding how the whole thing works and for further implementations.

[Download boot-tested v3 (2026-11-08)](https://github.com/guido57/SmartZynq_SP2_HF_receiver/releases/tag/sd-image-v3-2026-11-08), verify its SHA-256 checksum, and flash the `.img.gz` to a spare SD card as described in the [first-use guide](https://github.com/guido57/sz_hf_rx/blob/main/docs/sd_image.md). Insert the card in the SmartZynq and power it on; HDMI/LXDE, SSH and VNC start automatically.

Find the board IP address from the router or the HDMI desktop. Connect with either `ssh root@BOARD_IP` (password `root`) or a VNC client to `BOARD_IP:5900` (password `root`). The image includes the receiver software and a desktop launcher named **SmartZynq FT8 Demo**.

For the simple internal FT8 demonstration:

- log in via ssh and run:

```bash
sz-hf-rx
```

or log in via VNC and dbl-click on "SmartZynq FT8 Demo".
You'll see something like this:

![ReadyToRun-sd-result](docs/images/ReadyToRun-sd-result.png)


It configures the FPGA's internal FT8 source, uploads the test frame, aligns it to a 15-second FT8 slot, captures the stream, and runs the decoder. The expected message is `G0XYZ K1ABC FN43`. 

Just in case you want to build or customize an image, for operating details see:
- [image composition guide](docs/sd-image.md)  
- [software first-use guide](https://github.com/guido57/sz_hf_rx/blob/main/docs/sd_image.md) 

## Vivado projects

| Vivado Project | Purpose and PS-side software |
| :--- | :--- |
| [`board_test`](vivado/projects/board_test/) | Vendor Xillinux/Xillybus board smoke test; includes PS-side checks. |
| [`adc_simulator`](vivado/projects/adc_simulator/) | Simulated/external ADC capture; use the PS `adc_monitor.py` utility. |
| [`hf_ssb_receiver_16ch_pan`](vivado/projects/hf_ssb_receiver_16ch_pan/) | Sixteen-channel receiver; use the PS `receiver_web_16ch.py` application and backend. |

These are the three maintained Vivado projects. Their PS-side utilities are in
the companion [`sz_hf_rx`](https://github.com/guido57/sz_hf_rx) repository;
each project README gives the matching command. Generated Vivado workspaces
live below each project's `project/` directory and are ignored by Git.

## Build from a clean checkout

Use Linux with AMD Vivado **2026.1**, device support and a suitable license for
**xc7z020clg484-1**. Source your installation's `settings64.sh` so `vivado` is
on `PATH`. Python 3 is needed by the vector generators and deployment tools;
the DSP vector generators also require NumPy (`python3 -m pip install numpy`).
The vendor Xillinux platform, proprietary EDIF cores, managed VGA IP, RTL,
filter coefficients and constraints are bundled in this repository. Preserve
the vendor notices; no local Vivado workspace is needed to create the design.

```bash
git clone https://github.com/guido57/SmartZynq_SP2_HF_receiver.git
cd SmartZynq_SP2_HF_receiver
vivado -mode batch -source vivado/projects/hf_ssb_receiver_16ch_pan/create_project.tcl
vivado -mode batch -source vivado/projects/hf_ssb_receiver_16ch_pan/build.tcl
```

See the [receiver project guide](vivado/projects/hf_ssb_receiver_16ch_pan/README.md)
for generated paths, timing checks and Linux application startup, and
[deployment](docs/deployment.md) before programming the board. The older SD
image above demonstrates the earlier FT8 design; it does not install the new
sixteen-channel receiver. Build and deploy that bitstream and use the matching
software from the companion repository for the current receiver.

## Documentation

- [PS–PL interface specification](docs/ps_pl_interface.md)
- [Documentation ownership and test records](docs/documentation-map.md)
- [PS software and receiver operation](https://github.com/guido57/sz_hf_rx/blob/main/README.md)
- [Build, SD deployment and JTAG programming](docs/deployment.md)
- [Design and verification notes](docs/development.md)
- [JTAG reconfiguration lifecycle](docs/jtag-reconfiguration.md)
- [Project map](vivado/projects/README.md)

Earlier project variants are retained under [`archive/vivado_projects/`](archive/vivado_projects/) for reference. They are not build instructions for the three maintained projects above.
