#!/usr/bin/env python3
"""Configure the E8 receiver or demultiplex its tagged audio into eight WAVs.

Copy this standalone Python 3.5+ script to the PS. The existing mono receiver
programs cannot consume this project's read_8 stream.
"""
import argparse
from contextlib import contextmanager
import fcntl
import math
import os
from pathlib import Path
import signal
import time
import wave


@contextmanager
def deadline(seconds):
    def expired(signum, frame):
        raise TimeoutError('Receiver I/O timed out')
    previous = signal.signal(signal.SIGALRM, expired)
    signal.setitimer(signal.ITIMER_REAL, seconds)
    try:
        yield
    finally:
        signal.setitimer(signal.ITIMER_REAL, 0)
        signal.signal(signal.SIGALRM, previous)


class Registers(object):
    def __init__(self, device):
        self.fd = os.open(device, os.O_RDWR)
        try:
            if self.read(3)[0] != 0xe8:
                raise RuntimeError('Expected eight-channel E8 bitstream; device left unchanged')
        except Exception:
            os.close(self.fd)
            raise

    def read(self, offset, count=1):
        os.lseek(self.fd, offset, os.SEEK_SET)
        data = os.read(self.fd, count)
        if len(data) != count:
            raise RuntimeError('Short receiver register read')
        return data

    def write(self, offset, data):
        os.lseek(self.fd, offset, os.SEEK_SET)
        if os.write(self.fd, data) != len(data):
            raise RuntimeError('Short receiver register write')

    def select(self, channel):
        if self.read(2)[0] & 6:
            raise RuntimeError('Close both streams and wait for configuration ACK before selecting a channel')
        self.write(16, bytes(bytearray([channel])))
        if self.read(16)[0] & 7 != channel:
            raise RuntimeError('Channel selector rejected the request')

    def wait_applied(self):
        while self.read(2)[0] & 2:
            time.sleep(.001)


def phase(hz):
    if not math.isfinite(hz) or not 0 <= hz <= 32000000:
        raise ValueError('Frequency must be between 0 and 32 MHz')
    return int(round(hz * (1 << 48) / 64000000.)).to_bytes(6, 'little')


def split_records(pending, data):
    """Return complete per-channel PCM chunks and retain a partial record."""
    pending += data
    complete = len(pending)//4*4
    chunks = [bytearray() for _ in range(8)]
    for offset in range(0, complete, 4):
        channel, marker = pending[offset+2], pending[offset+3]
        if channel > 7 or marker != 0xa8:
            raise RuntimeError('Invalid tagged audio record; refusing to misattribute samples')
        chunks[channel].extend(pending[offset:offset+2])
    return chunks, pending[complete:]


def capture(registers, args):
    output = Path(args.output)
    output.mkdir(parents=True, exist_ok=True)
    paths = [output/('rx%d.wav' % (ch+1)) for ch in range(8)]
    if any(path.exists() for path in paths):
        raise RuntimeError('Output WAV files already exist; choose a new directory')
    files, waves = [], []
    counts = [0]*8
    audio_fd = None
    pending = b''
    try:
        for path in paths:
            raw = path.open('xb')
            files.append(raw)
            wav = wave.open(raw, 'wb')
            wav.setnchannels(1)
            wav.setsampwidth(2)
            wav.setframerate(8000)
            waves.append(wav)
        with deadline(10):
            audio_fd = os.open(args.audio_device, os.O_RDONLY)
        end = time.monotonic()+args.seconds
        while time.monotonic() < end:
            # Bound a blocked read by the remaining recording duration.
            try:
                with deadline(max(.001, end-time.monotonic())):
                    data = os.read(audio_fd, 4096)
            except TimeoutError:
                break
            if not data:
                raise RuntimeError('Unexpected audio EOF')
            chunks, pending = split_records(pending, data)
            for ch, chunk in enumerate(chunks):
                waves[ch].writeframesraw(bytes(chunk))
                counts[ch] += len(chunk)//2
            with deadline(10):
                fault = registers.read(16)[0] & 0x80
            if fault:
                raise RuntimeError('DSP overrun or FIFO overflow: recording contains lost samples')
        # Read faults before close clears the FIFO overflow indication.
        with deadline(10):
            fault = registers.read(16)[0] & 0x80
        if fault:
            raise RuntimeError('DSP overrun or FIFO overflow: recording contains lost samples')
        if not all(counts):
            raise RuntimeError('No audio received for one or more channels')
        print('Samples per RX: ' + ', '.join(str(count) for count in counts))
    finally:
        if audio_fd is not None:
            os.close(audio_fd)
        for wav in waves:
            wav.close()
        for raw in files:
            raw.close()


def main(argv=None):
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('--control-device', default='/dev/xillybus_mem_8')
    p.add_argument('--audio-device', default='/dev/xillybus_read_8')
    sub = p.add_subparsers(dest='command')
    sub.add_parser('status')
    config = sub.add_parser('configure')
    config.add_argument('channel', type=int, choices=range(1,9))
    config.add_argument('--tune', type=float)
    config.add_argument('--mode', choices=('raw','iq','usb','lsb'))
    config.add_argument('--source', choices=('simulated','external'), help='shared by all eight receivers')
    config.add_argument('--sim', type=float, help='shared simulator frequency in Hz')
    for gain in ('pre','post','audio'):
        config.add_argument('--'+gain+'-gain', type=int, choices=range(16))
    record = sub.add_parser('capture')
    record.add_argument('output', help='directory for rx1.wav through rx8.wav')
    record.add_argument('--seconds', type=float, default=15.)
    args = p.parse_args(argv)
    if args.command is None:
        p.error('Choose status, configure or capture')
    if args.command == 'capture' and (not math.isfinite(args.seconds) or args.seconds <= 0):
        p.error('--seconds must be finite and positive')
    # Cooperating eight-channel clients serialize configuration and capture.
    with open('/tmp/smartzynq_receiver_8ch.lock', 'a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
        with deadline(10):
            registers = Registers(args.control_device)
        try:
            if args.command == 'capture':
                capture(registers, args)
                return
            with deadline(10):
                registers.wait_applied()
                if args.command == 'status':
                    for ch in range(8):
                        registers.select(ch)
                        data = registers.read(0, 24)
                        tune = int.from_bytes(data[4:10], 'little')*64000000./(1<<48)
                        print('RX%d: %.3f Hz | %s | gains %d/%d/%d | source %s' %
                              (ch+1, tune, ('raw','iq','usb','lsb')[data[1]], data[21],data[22],data[23],
                               'external' if data[0] else 'simulated'))
                else:
                    # Validate frequencies before the first register write.
                    tune = phase(args.tune) if args.tune is not None else None
                    sim = phase(args.sim) if args.sim is not None else None
                    registers.select(args.channel-1)
                    if tune is not None: registers.write(4, tune)
                    if sim is not None: registers.write(10, sim)
                    if args.mode is not None: registers.write(1, bytes(bytearray([('raw','iq','usb','lsb').index(args.mode)])))
                    if args.source is not None: registers.write(0, bytes(bytearray([int(args.source=='external')])))
                    for offset, gain in enumerate(('pre','post','audio'),21):
                        value = getattr(args,gain+'_gain')
                        if value is not None: registers.write(offset, bytes(bytearray([value])))
                    registers.write(2, b'\x01')
                    registers.wait_applied()
                    print('RX%d configuration applied' % args.channel)
        finally:
            os.close(registers.fd)


if __name__ == '__main__':
    try:
        main()
    except (OSError, RuntimeError, ValueError) as exc:
        raise SystemExit('ERROR: '+str(exc))
