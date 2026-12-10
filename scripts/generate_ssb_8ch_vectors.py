#!/usr/bin/env python3
"""Independent integer convolution oracle for the joined eight-channel path."""
import argparse
from pathlib import Path
import numpy as np

p = argparse.ArgumentParser()
p.add_argument('output', type=Path)
a = p.parse_args()
a.output.mkdir(parents=True, exist_ok=True)
root = Path(__file__).resolve().parents[1]

def coefficients(name):
    h = np.array([int(v, 16) for v in (root/'rtl/ddc'/name).read_text().split()], dtype=np.int64)
    return np.where(h >= 131072, h-262144, h)

def write(name, values, bits):
    (a.output/(name+'.mem')).write_text(''.join(('%0*x\n' % ((bits+3)//4, int(v)&((1<<bits)-1))) for v in values.ravel()))

h = coefficients('ddc_fir_sharp_64k.mem')
hilbert = coefficients('ssb_hilbert_8k.mem')
n = np.arange(1800)
x = np.zeros((1800, 8, 2), dtype=np.int64)
for ch in range(1, 8):
    phase = 2*np.pi*(500+ch*250)*n/64000
    x[:,ch,0] = np.rint((ch+1)*12000*np.cos(phase)).astype(np.int64)
    x[:,ch,1] = np.rint((ch+1)*12000*np.sin(phase)*(1 if ch%2==0 else -1)).astype(np.int64)
indices = np.arange(262, 1800, 8)
y = np.zeros((len(indices), 8, 2), dtype=np.int64)
for ch in range(8):
    for iq in range(2):
        y[:,ch,iq] = np.clip(np.convolve(x[:,ch,iq], h)[indices] >> 17, -8388608, 8388607)
post = np.empty_like(y)
for ch in range(8):
    post[:,ch,:] = np.clip(y[:,ch,:] << (ch%3), -8388608, 8388607)
outputs = np.arange(127, len(indices))
audio = np.zeros((len(outputs),8), dtype=np.int64)
for ch in range(8):
    hq = np.convolve(post[:,ch,1],hilbert)[outputs] >> 17
    di = post[outputs-63,ch,0]
    selected = np.clip((di + hq*(1 if ch%2 else -1)) >> 1, -8388608, 8388607)
    audio[:,ch] = np.clip((selected >> 2) << (ch%4), -32768, 32767)
for iq, label in enumerate(('i','q')):
    write('input_'+label, x[:,:,iq], 32)
    write('expected_'+label, y[:,:,iq].T, 24)
write('expected_audio', audio.T, 16)
print('Oracle: %d FIR and %d PCM16 outputs per channel' % (len(indices),len(outputs)))
