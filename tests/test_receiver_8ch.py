import ast
import importlib.util
from pathlib import Path
import unittest

SCRIPT = Path(__file__).resolve().parents[1]/'scripts/receiver_8ch.py'
spec = importlib.util.spec_from_file_location('receiver_8ch', str(SCRIPT))
receiver = importlib.util.module_from_spec(spec)
spec.loader.exec_module(receiver)


class Receiver8Tests(unittest.TestCase):
    def test_fragmented_tagged_audio_is_demultiplexed_without_loss(self):
        records, expected = bytearray(), [bytearray() for _ in range(8)]
        for n in range(200):
            # Different ordering between frames must not alter attribution.
            for ch in sorted(range(8), reverse=bool(n%2)):
                sample = int((-1)**n*(n*31+ch)).to_bytes(2, 'little', signed=True)
                records.extend(sample+bytes(bytearray([ch,0xa8])))
                expected[ch].extend(sample)
        for size in (1,2,3,7,4096):
            pending = b''
            actual = [bytearray() for _ in range(8)]
            for offset in range(0,len(records),size):
                chunks,pending = receiver.split_records(pending,bytes(records[offset:offset+size]))
                for ch,chunk in enumerate(chunks): actual[ch].extend(chunk)
            self.assertEqual(pending,b'')
            self.assertEqual(actual,expected)

    def test_invalid_channel_or_marker_is_rejected(self):
        for record in (b'\x00\x00\x08\xa8',b'\x00\x00\x00\xff'):
            with self.assertRaises(RuntimeError): receiver.split_records(b'',record)

    def test_partial_record_is_retained(self):
        chunks,pending = receiver.split_records(b'\x01',b'\x02\x03')
        self.assertEqual(pending,b'\x01\x02\x03')
        self.assertFalse(any(chunks))
        chunks,pending = receiver.split_records(pending,b'\xa8')
        self.assertEqual(chunks[3],b'\x01\x02')
        self.assertEqual(pending,b'')

    def test_phase_conversion(self):
        self.assertEqual(int.from_bytes(receiver.phase(16000000),'little'),1<<46)
        hz=int.from_bytes(receiver.phase(7074000),'little')*64000000./(1<<48)
        self.assertAlmostEqual(hz,7074000,places=6)
        for invalid in (-1,32000001,float('nan'),float('inf')):
            with self.assertRaises(ValueError): receiver.phase(invalid)

    def test_python35_syntax(self):
        ast.parse(SCRIPT.read_text(),feature_version=(3,5))


if __name__=='__main__': unittest.main()
