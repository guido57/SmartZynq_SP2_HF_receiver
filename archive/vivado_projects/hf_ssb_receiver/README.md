# HF SSB receiver

Complete receiver project containing the multichannel DDC, shared FIR,
USB/LSB demodulation, audio Xillybus stream, ADC simulator, and external ADC
input path.

Open `vivado-essentials/vivado_system/vivado_system.bd` to inspect the design.


## Edit the Vivado block design

Use the generated receiver project for interactive Vivado work.  From the
repository root, start Vivado with the block design already open:

```bash
source /tools/AMDDesignTools2026.1/2026.1/Vivado/settings64.sh
vivado -source vivado/projects/hf_ssb_receiver/open_block_design.tcl
```

The design canvas is `vivado_system.bd`.  After changing the canvas, use
**Validate Design**, then **Save Block Design**.  Vivado keeps those working
changes in:

```
vivado/projects/hf_ssb_receiver/project/verilog/vivado/
```

Build the modified design with:

```tcl
source /home/guido/Github/SmartZynq_SP2_HF_receiver/vivado/projects/hf_ssb_receiver/build.tcl
```

from the Vivado Tcl console, or close Vivado and run:

```bash
vivado -mode batch -source vivado/projects/hf_ssb_receiver/build.tcl
```

The resulting bitstream path is printed by the build script.

The `project/` directory is generated and ignored by Git.  Do not run
`create_project.tcl` after making manual changes: it recreates that directory
and discards them.  When an edit is ready to preserve as source code, export
the open block diagram in Vivado's Tcl console:

```tcl
write_bd_tcl -force /home/guido/Github/SmartZynq_SP2_HF_receiver/vivado/projects/hf_ssb_receiver/manual_vivado_system.tcl
```

Keep the exported Tcl file under version control, then incorporate the
intended changes into `scripts/create_ssb_block_design.tcl` before recreating
the project.

### Managed VGA FIFO dependency

The project-owned IP `ip/xillyvga_managed` replaces the vendor's VGA package
with a compatible local version, `xillybus:xillybus:xillyvga:1.1`. It carries
the vendor logic netlist and the FIFO XCI together. The FIFO instance is
exposed in RTL so Vivado discovers and synthesizes it normally; all other
vendor netlist logic and connections are mechanically preserved and checked
by `scripts/ip/expose_vga_fifo.py`.

To migrate the currently open saved diagram without recreating the project:

```tcl
source /home/guido/Github/SmartZynq_SP2_HF_receiver/scripts/use_managed_vga_ip.tcl
```

This backs up the canvas, preserves the VGA ports and address assignments,
removes the standalone FIFO XCI, and generates the managed package's output
products. It does not launch synthesis. Rerun synthesis before implementation.
New projects and `build.tcl` apply the same configuration automatically.

`scripts/check_vga_fifo.tcl` checks automatic FIFO resolution and applies the
Gray-pointer skew constraints before optimization. It never inserts an IP
checkpoint. The former `link_vga_fifo.tcl` entry point delegates to this check.

Validation in a temporary receiver project passed full synthesis and design
linking with no unresolved black boxes and without warnings `Project 1-486`
or `Vivado 12-5469`. Both FIFO pointer skew constraints resolved (read:
15.385 ns, write: 10.000 ns). Place/route and hardware display operation have
not been tested for this package change.

### Inspect the demodulator hierarchy

`DDC_receiver/SSB_demodulator` expands into a forward signal path:

```
Post_gain_clip -> Shared_SSB_demod -> Audio_gain_clip
```

- `Post_gain_clip` (`rtl/bd/post_gain_clip_bd.sv`) applies post-DDC I/Q gain,
  saturates to signed 24-bit samples, and reports post-DDC clipping.
- `Shared_SSB_demod` (`rtl/ddc/shared_ssb_demod.sv`) performs the Hilbert
  demodulation, configured for one channel.
- `Audio_gain_clip` (`rtl/bd/audio_gain_clip_bd.sv`) selects USB/LSB, divides
  by four, applies audio gain, and saturates once to PCM16 with audio clipping.

For an existing open diagram, preserve its GUI edits and replace the old
module-reference cell or combined gain/clipping hierarchy by sourcing this script in Vivado's Tcl console:

```tcl
source /home/guido/Github/SmartZynq_SP2_HF_receiver/scripts/hierarchize_ssb_demod.tcl
```

The script backs up the current canvas as Tcl under `/tmp`, retains the
hierarchy's external connections, validates and saves the diagram, and does
not run synthesis. Expand `SSB_demodulator` to see its internal blocks.
`rtl/bd/ssb_demod_bd.sv` remains the equivalent standalone RTL wrapper used
by receiver simulations. New designs use `scripts/ssb_demod_hierarchy.tcl`
to create the same hierarchy.

### View audio-stream waveforms

The regression script closes XSim after checking the result.  To inspect the
same test graphically, launch the waveform version from the repository root:

```bash
vivado -source scripts/open_ssb_audio_stream_sim.tcl
```

It leaves XSim open after a passing run and adds the PCM input, gain setting,
PCM output, bytes, clipping, FIFO state, and `test_passed` to the Wave window.
