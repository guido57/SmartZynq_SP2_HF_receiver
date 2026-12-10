# Sixteen-channel panadapter project

This is the maintained sixteen-channel receiver project. It has sixteen
independently tuned DDC frontends, two shared FIR banks, two shared SSB
demodulator banks, tagged audio, snapshot capture and a 256 kHz panadapter.

## Create, open, and build

The Tcl recipe is designed to generate this project from a clean checkout
without an existing eight-channel Vivado workspace. It uses the bundled
Xillinux platform and maintained RTL to construct the base design, whose
snapshot-capture hierarchy already contains the panadapter, then expands the
receiver hierarchy to sixteen channels. It does not open or copy an archived
eight-channel project workspace.

From the repository root, run:

```bash
vivado -mode batch -source vivado/projects/hf_ssb_receiver_16ch_pan/create_project.tcl
```

This creates `vivado/projects/hf_ssb_receiver_16ch_pan/project/` and validates
the Block Design without synthesis. To inspect it in the GUI, source
`vivado/projects/hf_ssb_receiver_16ch_pan/open_block_design.tcl` from Vivado's
Tcl console. To synthesize, implement, check timing, and write the bitstream:

```bash
vivado -mode batch -source vivado/projects/hf_ssb_receiver_16ch_pan/build.tcl
```

The build writes the timing report under `build/` and reports the bitstream
path. It stops with an error if setup or hold slack is negative. The generated
workspace is ignored by Git; move it aside before running `create_project.tcl`
again, since that script deliberately refuses to overwrite an existing one.

The clean-workspace flow has been exercised with licensed Vivado through
bitstream generation. The tested run met timing (setup WNS 0.240 ns, hold WHS
0.020 ns) and used 69.22% of slice LUTs, 47.39% of slice registers, 41.07% of
block RAM tiles, and 18.18% of DSPs. The generated validation bitstream was kept
in a temporary workspace; the create script itself only validates and saves the
Block Design.

## Source organization

The implementation is split across reviewable files rather than stored as one
project dump: receiver and DSP modules are under `rtl/`, timing and pin
constraints under `constraints/`, packaged VGA IP under `ip/`, and the
hierarchy/update recipes under `scripts/`. This project's `project/` folder is
a generated Vivado workspace and is ignored by Git. The 16-channel hierarchy
is assembled by `scripts/ssb_16ch_hierarchy.tcl`; the open/update entry point
is `scripts/update_hf_ssb_receiver_16ch_pan.tcl`.

The standalone creation entry point is
`vivado/projects/hf_ssb_receiver_16ch_pan/create_project.tcl`; lower-level
hierarchy assembly remains in `scripts/ssb_16ch_hierarchy.tcl`, with receiver
conversion in `scripts/update_hf_ssb_receiver_16ch_pan.tcl`.

## Use on the PS

The matching Linux application is in the companion
[`sz_hf_rx`](https://github.com/guido57/sz_hf_rx) repository. On Xillinux, with
this bitstream loaded and the software checked out at `/root/sz_hf_rx`, start
the browser interface with:

```bash
cd /root/sz_hf_rx
python3 -u scripts/receiver_web_16ch.py --host 0.0.0.0 --port 8080
```

Open `http://BOARD_IP:8080` from another computer. The web application starts
`receiver_backend_16ch.py`, which uses `/dev/xillybus_mem_8` for receiver
configuration, `/dev/xillybus_read_32` for snapshots and
`/dev/xillybus_read_8` for tagged audio. It provides spectrum, waterfall,
listening, FT8 and WSPR controls. To run it at boot, use the
`sz-hf-rx-web-16ch.service` instructions in the PS repository README.

The PS scripts are separate Linux software; Vivado does not run them. Keep the
FPGA interface and PS repository revisions compatible when updating either
side.
