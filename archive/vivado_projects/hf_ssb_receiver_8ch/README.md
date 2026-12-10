# Eight-channel HF SSB receiver test project

Separate project for SmartZynq SP2 / XC7Z020. The single-channel
`hf_ssb_receiver` working project and its sources are not changed by creation.
Eight independently tuned NCO/mixer/CIC frontends share the same real 64 MS/s
ADC input. No new Xillybus core or Linux device nodes are required.

## Open the generated block design

From the repository root:

```bash
source /tools/AMDDesignTools2026.1/2026.1/Vivado/settings64.sh
vivado -source vivado/projects/hf_ssb_receiver_8ch/open_block_design.tcl
```

Expand `DDC_receiver` to inspect `RX0` through `RX7`. Each contains a
`ddc_frontend_8ch_bd` with local ADC input registers and its own phase accumulator, mixer, CIC state and
pre-DDC gain. The rest of the path is:

```
RX0 ... RX7 -> Channel_mux -> Channel_filter (8 channels)
 -> Post_gain_clip -> Shared_SSB_demod (8 channels)
 -> Audio_gain_clip -> SSB_audio_stream
```

The FIR and Hilbert arithmetic units process channel-tagged samples in turn;
each channel has separate history and scheduling state. Post-DDC gain,
USB/LSB selection, audio gain and clipping are also channel-specific. Audio
processing remains sideband selection, divide by four, gain, PCM16 saturation.
Each channel produces 8 ksample/s after startup. The finite read32 snapshot
selects one channel; all eight DDCs continue running while it is captured.

The ADC source, ADC clock, and FT8 RF simulator are common to all channels.
The simulator provides one RF waveform, not eight independent RF generators.

## Create or build

Creation refuses to overwrite an existing `project/` directory:

```bash
vivado -mode batch -source vivado/projects/hf_ssb_receiver_8ch/create_project.tcl
```

Creation validates the block design and generates output products. It does
not launch synthesis or implementation. The project is:

```
vivado/projects/hf_ssb_receiver_8ch/project/verilog/vivado/xillydemo.xpr
```

To synthesize and produce a bitstream when ready:

```bash
vivado -mode batch -source vivado/projects/hf_ssb_receiver_8ch/build.tcl
```

Interactive changes belong to this project's own `vivado_system.bd`.
Save them before building; creation does not import GUI edits from the
single-channel project. The managed VGA IP/FIFO dependency is retained.

## Configuration and tagged audio protocol

The memory device remains `/dev/xillybus_mem_8`, with a distinct marker
**E8** at byte 3. Existing single-channel control/GUI software is incompatible
with this marker and stream format. Use `scripts/receiver_8ch.py` for testing.
The script is standalone and compatible with Python 3.5+; copy it to the PS.

The hardware channel index is 0..7; the utility labels receivers 1..8.

| Byte | Meaning |
|---|---|
| 0 | Shared ADC source: 0 simulated, 1 external |
| 1 | Selected channel snapshot mode: 0 raw, 1 I/Q, 2 USB, 3 LSB |
| 2 | Write to commit; read bit 0 toggle, bit 1 configuration pending, bit 2 reserved (zero) |
| 3 | Read-only E8 protocol marker |
| 4..9 | Selected channel tune phase, 48-bit little endian |
| 10..15 | Shared simulator phase, 48-bit little endian |
| 16 | Write selected channel 0..7; read channel in bits 2:0 and any DSP/FIFO fault in bit 7 |
| 17..20 | Existing FT8 symbol-bank interface and F8 marker |
| 21..23 | Selected channel pre-DDC, post-DDC, audio gain shifts, 0..15 |
| 24 | Selected channel sticky clip flags in bits 2:0; counter request/ACK in bits 3/4 |
| 25 | Write/read counter stage: 0 pre-DDC, 1 post-DDC, 2 audio |
| 26..31 | Selected channel coherent 48-bit counter snapshot |

Selecting a bank loads its committed values into the shadow registers.
Write all edits, then commit at byte 2. Commit transfers the selected channel's
settings and broadcasts the shared ADC source/simulator settings. All other
channel tuners and gains remain unchanged. Phase is
`round(frequency_hz * 2^48 / 64000000)`.

Both `/dev/xillybus_read_8` tagged audio and `/dev/xillybus_read_32` snapshots
may remain open while selecting a channel or committing settings. This permits
long-running decoder sessions and live monitor control. A read32 snapshot that
overlaps a channel, mode, frequency, source, or gain change is transitional;
the monitor discards it and captures a fresh frame. Wait until byte 2 bit 1
clears before another commit.
A commit clears all channel clip counters; it does not reset FIR/NCO history.
Snapshot capture and audio opening discard settling samples.

`/dev/xillybus_read_8` continuously emits four-byte records:

```
[PCM16 low byte] [PCM16 high byte] [channel 0..7] [0xA8]
```

Tags identify every sample; consumers must not assume round-robin order.
The aggregate payload is 256,000 bytes/s for eight channels at 8 ksample/s.
The FIFO holds 4,096 records (approximately 64 ms). One reader must demultiplex
the stream. Do not connect the existing mono FT8 decoder directly to it.
Overflow is an error, not a means of dropping samples silently. DSP scheduler
overruns are sticky until FPGA reconfiguration; FIFO overflow clears on close.
Inspect byte 16 bit 7 **before** closing the audio stream.

`/dev/xillybus_read_32` retains the finite snapshot format for the selected
channel: indexed raw ADC words, alternating signed 32-bit I/Q, or sign-extended
PCM16 audio words. It does not contain eight simultaneous spectra.

## Refresh an existing canvas after the timing pipeline update

The initial eight-channel implementation exposed two types of failure:
missing CDC exceptions for configuration ACK/channel selection (worst
slack -4.519 ns), and genuine 128 MHz ADC-valid fanout and gain-selection
paths (worst internal slack -0.745 ns).

The fix adds a local ADC input register bank per frontend and registers
channel-dependent gain controls/data before saturation. Post-DDC gain now
has two register stages and audio gain has three, with matching channel tags.
Targeted constraints cover the first ACK/audio-open synchronizer stages and
the held channel-selection bus used for clip-counter snapshots. The sample
rates and arithmetic order are unchanged.

To update an already open eight-channel diagram, preserving other GUI edits,
source this from the Vivado Tcl console before rerunning synthesis:

```tcl
source /home/guido/Github/SmartZynq_SP2_HF_receiver/scripts/update_ssb_8ch_timing.tcl
```

The script exports a backup under `/tmp`, replaces the eight frontend
references, reconnects the registered post-gain channel tag, validates and
saves the diagram, and generates output products. It does not launch a run.
The project's `build.tcl` applies this refresh automatically.

## PS test commands

After building and deploying this bitstream, stop the old GUI and decoder.
These commands do not upload reports:

```bash
python3 scripts/receiver_8ch.py status
python3 scripts/receiver_8ch.py configure 1 --tune 7074000 --mode usb --source external
python3 scripts/receiver_8ch.py configure 2 --tune 14074000 --mode usb --audio-gain 2
python3 scripts/receiver_8ch.py capture /tmp/eight_rx_test --seconds 15
```

Capture writes `rx1.wav` through `rx8.wav`, mono PCM16 at 8 ksample/s, and
refuses to overwrite existing files. It verifies record markers/channel tags
and detects reported overflow. Recordings start after opening and settling;
they are not aligned to FT8 UTC slots. Slot-aligned parallel live FT8 decoding
and eight-channel GUI support are separate software work.

Default tunings for RX1..RX8 are 1.840, 3.573, 7.074, 10.136, 14.074,
18.100, 21.074, and 28.074 MHz, all USB with zero gain shifts and simulated
ADC source. The shared simulator defaults to 7.075500 MHz, so RX3 is the
initial simulated-signal test channel. Select the external ADC for live bands.

## Verification and limits

```bash
vivado -mode batch -source scripts/run_ssb_8ch_sim.tcl
python3 -m unittest discover -s tests -p test_receiver_8ch.py
```

Six behavioral testbenches cover:

- Eight concurrent RF tones through eight real NCO/mixer/CIC frontends;
  retuning only one frontend preserves the other seven and the 64k cadence.
- The joined tagged multiplexer, FIR, post gain, Hilbert, sideband selection,
  audio gain and saturation: 1,544 complex and 528 PCM16 outputs match an
  independent integer convolution oracle at the production clock cadence.
- Atomic live bank transfer, per-channel gains/tuning/clipping.
- Tagged asynchronous FIFO byte order, startup settling, wrap, backpressure,
  reopen after a partial record, and overflow signalling.
- E8 memory bank selection/readback, commit ACK and shared-setting broadcast.
- Back-to-back gain-stage inputs and bubbles: 800 data/valid/tag/clip records
  stay aligned through both registered pipelines.

Five Python tests check fragmented record decoding, channel attribution,
invalid records, phase conversion and Python 3.5 syntax.

After the timing pipeline update, a separate full eight-channel build passed
synthesis, placement and routing at 128 MHz. Its routed timing summary reports
setup WNS +0.240 ns, hold WHS +0.011 ns, zero setup/hold failing endpoints,
and pulse-width slack +0.264 ns. The report is generated at
`build/ssb_8ch_timing/timing_summary.rpt`; this build did not modify the open
project's runs. All six RTL testbenches and five Python tests pass. The GUI
migration was validated twice on a copy of the existing block design.

Rerun synthesis and implementation in the working project after refreshing
its canvas. Board operation has not been tested. Vendor PS/Xillybus
interface-metadata warnings remain from the reference design.
