#!/usr/bin/env python3
"""Independent integer-convolution reference for sixteen SSB channels."""
import argparse
from pathlib import Path
import numpy as np

p = argparse.ArgumentParser()
p.add_argument('output', type=Path)
args = p.parse_args()
args.output.mkdir(parents=True, exist_ok=True)
root = Path(__file__).resolve().parents[1]
raw = np.array([int(v, 16) for v in (root/'rtl/ddc/ssb_hilbert_8k.mem').read_text().split()], dtype=np.int64)
h = np.where(raw >= 131072, raw - 262144, raw)
rng = np.random.RandomState(375)
samples = rng.randint(-600000, 600001, size=(260, 16, 2)).astype(np.int64)
index = np.arange(127, 260)
usb = np.empty((133, 16), dtype=np.int64)
lsb = np.empty_like(usb)
for ch in range(16):
    delayed = samples[index-63, ch, 0]
    hilbert = np.convolve(samples[:, ch, 1], h)[index] >> 17
    usb[:, ch] = np.clip((delayed-hilbert) >> 1, -8388608, 8388607)
    lsb[:, ch] = np.clip((delayed+hilbert) >> 1, -8388608, 8388607)
def write(name, values):
    (args.output/(name+'.mem')).write_text(''.join('%06x\n' % (int(v) & 0xffffff) for v in values.ravel()))
write('ssb_input_i', samples[:,:,0]); write('ssb_input_q', samples[:,:,1])
write('ssb_expected_usb', usb.T); write('ssb_expected_lsb', lsb.T)
print('Oracle: 133 USB and LSB samples per channel')
