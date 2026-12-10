# SmartZynq SP2 board test

This is the bundled Xillinux reference design for checking the Zynq PS,
Xillybus, HDMI/VGA, Ethernet, and basic board operation. It does not implement
the receiver snapshot or multi-channel control protocol.

After loading its bitstream and booting Xillinux, run these PS-side checks:

```bash
cd /root/sz_hf_rx
sh scripts/board_test_ps.sh
```

The script reports the PS kernel, Ethernet interfaces, and Xillybus device
nodes. It is a read-only discovery check; this design does not implement the
receiver snapshot or multi-channel control protocol. Receiver utilities from
`sz_hf_rx` require a receiver bitstream and are not applicable to this
board-test design.

The original Xillinux Tcl, Block Design, and support files are copied from
`vendor/xillinux-eval-SmartZynq-SP2-1.0b/` by `create_project.tcl`. The generated
workspace is `project/` and is ignored by Git.
