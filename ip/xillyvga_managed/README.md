# Project-managed XillyVGA package

Local fork `xillybus:xillybus:xillyvga:1.1` of the vendor's 1.0 package. The
version increment permits a Vivado Block Design upgrade without changing
ports, bus interfaces, address maps, or the display datapath.

The original Verilog wrapper, declaration and EDIF netlist come from
`vendor/xillinux-eval-SmartZynq-SP2-1.0b`. The vendor files and notices are
preserved. The FIFO customization is the upgraded Vivado 2026.1 XCI from the
receiver project: independent clocks, 36-bit data, depth 512.

The synthesis file group includes the exposed vendor logic netlist,
`xillyvga_logic.edf`, an RTL core wrapper, and `fifo/vga_fifo.xci`. The FIFO
is an explicit RTL instance, preserving the original
`xillyvga_core_ins/vga_fifo_wrapper_ins/vga_fifo` instance path. It is no
longer hidden inside the EDIF.

Regenerate the boundary adaptation with:

```bash
python3 scripts/ip/expose_vga_fifo.py
```

This mechanically replaces the original FIFO instance with boundary ports.
The generator verifies that reconnecting those ports reconstructs every
original net and every other primitive instance, including properties.
`netlist_provenance.json` records the original hash and exposed ports.
The vendor's VGA logic is otherwise unchanged.

The receiver uses global synthesis (`SYNTH_CHECKPOINT_MODE None`) so the
VGA wrapper and FIFO compile together, with the XCI's timing constraints.
No generated FIFO DCP is checked in or manually inserted.

Apply to an open receiver using `scripts/use_managed_vga_ip.tcl`. The script
backs up the canvas to `/tmp`, upgrades the existing VGA cell, removes the
old standalone FIFO XCI, generates output products, and installs
`scripts/check_vga_fifo.tcl` as the pre-opt hook. It does not launch synthesis.
The hook rejects unresolved FIFOs and applies the Gray-pointer bus-skew
constraints on every run, independent of linking.

The vendor logic netlist has only a declaration stub in behavioral simulation;
a functional model of that proprietary logic is not provided.
