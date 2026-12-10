#!/usr/bin/env python3
"""Expose the EDIF's FIFO pins without changing its remaining logic or nets.

This makes the existing FIFO an explicit RTL instance, so Vivado can discover
and synthesize the packaged XCI rather than requiring manual DCP insertion.
"""
import copy
import hashlib
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / 'vendor/xillinux-eval-SmartZynq-SP2-1.0b'
DEST = ROOT / 'ip/xillyvga_managed'

class ListNode:
    def __init__(self, start):
        self.start = start
        self.end = None
        self.items = []

def parse(text):
    stack = []
    root = None
    for token in re.finditer(r'"(?:\\.|[^"\\])*"|[()]|[^\s()]+', text):
        value = token.group()
        if value == '(':
            node = ListNode(token.start())
            if stack:
                stack[-1].items.append(node)
            else:
                assert root is None
                root = node
            stack.append(node)
        elif value == ')':
            stack.pop().end = token.end()
        else:
            stack[-1].items.append(value)
    assert root is not None and not stack
    return root

def head(node):
    return node.items[0] if isinstance(node, ListNode) else None

def children(node, kind):
    return [n for n in node.items if head(n) == kind]

def walk(node):
    yield node
    for item in node.items:
        if isinstance(item, ListNode):
            yield from walk(item)

def render(node):
    if isinstance(node, str):
        return node
    return '(' + ' '.join(render(item) for item in node.items) + ')'

def name(node):
    return node if isinstance(node, str) else node.items[1]

def main():
    source_path = SOURCE / 'cores/xillyvga_core.edf'
    text = source_path.read_text()
    tree = parse(text)
    core = next(n for n in walk(tree) if head(n) == 'cell' and n.items[1] == 'xillyvga_core')
    fifo = next(n for n in walk(tree) if head(n) == 'cell' and n.items[1] == 'vga_fifo')
    interface = children(children(core, 'view')[0], 'interface')[0]
    fifo_interface = children(children(fifo, 'view')[0], 'interface')[0]
    instances = children(children(children(core, 'view')[0], 'contents')[0], 'instance')
    fifo_instance = next(n for n in instances if name(n.items[1]) == 'vga_fifo_wrapper_ins_vga_fifo')
    ports = []
    new_ports = []
    for port in children(fifo_interface, 'port'):
        ident = port.items[1]
        width = int(ident.items[2]) if head(ident) == 'array' else 1
        pin = name(ident.items[1]) if head(ident) == 'array' else ident
        direction = children(port, 'direction')[0].items[1]
        ports.append((pin, width, direction))
        opposite = 'OUTPUT' if direction == 'INPUT' else 'INPUT'
        if width == 1:
            new_ports.append(f'(port fifo_{pin} (direction {opposite}))')
        else:
            new_ports.append(f'(port (array (rename fifo_{pin} "fifo_{pin}[{width-1}:0]") {width}) (direction {opposite}))')
    edits = [(interface.end-1, interface.end-1, '\n' + '\n'.join(new_ports) + '\n'),
             (fifo_instance.start, fifo_instance.end, '')]
    ref_count = 0
    for node in walk(core):
        if head(node) != 'portRef':
            continue
        refs = children(node, 'instanceRef')
        if not refs or refs[0].items[1] != 'vga_fifo_wrapper_ins_vga_fifo':
            continue
        pin = copy.deepcopy(node.items[1])
        if isinstance(pin, str):
            pin = 'fifo_' + pin
        else:
            assert head(pin) == 'member'
            pin.items[1] = 'fifo_' + pin.items[1]
        edits.append((node.start, node.end, f'(portRef {render(pin)})'))
        ref_count += 1
    # Unused FIFO outputs are intentionally absent from the vendor netlist.
    # Every FIFO input must still have exactly one connected reference per bit.
    for pin, width, direction in ports:
        if direction != 'INPUT':
            continue
        refs = []
        for node in walk(core):
            inst = children(node, 'instanceRef') if head(node) == 'portRef' else []
            if inst and inst[0].items[1] == 'vga_fifo_wrapper_ins_vga_fifo':
                ident = node.items[1]
                if (ident if isinstance(ident, str) else ident.items[1]) == pin:
                    refs.append(ident)
        assert len(refs) == width, (pin, width, refs)
    generated = text
    for start, end, replacement in sorted(edits, reverse=True):
        generated = generated[:start] + replacement + generated[end:]
    generated = re.sub(r'(\((?:edif|cell|design|cellRef) )xillyvga_core(?=[\s)])', r'\1xillyvga_logic', generated)
    # Prove that reversing the boundary edits restores every original net and
    # every remaining primitive instance, including all properties.
    new_tree = parse(generated)
    new_core = next(n for n in walk(new_tree) if head(n) == 'cell' and n.items[1] == 'xillyvga_logic')
    old_contents = children(children(core, 'view')[0], 'contents')[0]
    new_contents = children(children(new_core, 'view')[0], 'contents')[0]
    restored = copy.deepcopy(new_contents)
    for node in walk(restored):
        if head(node) != 'portRef' or children(node, 'instanceRef'):
            continue
        pin = node.items[1]
        ident = pin if isinstance(pin, str) else pin.items[1]
        if not ident.startswith('fifo_'):
            continue
        if isinstance(pin, str):
            node.items[1] = ident[5:]
        else:
            pin.items[1] = ident[5:]
        inst = ListNode(0)
        inst.items = ['instanceRef', 'vga_fifo_wrapper_ins_vga_fifo']
        node.items.append(inst)
    expected = copy.deepcopy(old_contents)
    expected.items = [n for n in expected.items if not (head(n) == 'instance' and name(n.items[1]) == 'vga_fifo_wrapper_ins_vga_fifo')]
    assert render(restored) == render(expected), 'Netlist connectivity or logic changed'
    (DEST / 'xillyvga_logic.edf').write_text(generated)
    original_stub = (SOURCE / 'vivado-essentials/vivado-ip/xillyvga/xillyvga.srcs/sources_1/imports/verilog/xillyvga_core.v').read_text()
    base_names = re.findall(r'\b(?:input|output)\s+(?:\[[^]]+\]\s*)?(\w+)', original_stub)
    declarations = []
    extra_decl = []
    for pin, width, direction in ports:
        vector = f'[{width-1}:0] ' if width > 1 else ''
        declarations.append(f' wire {vector}fifo_{pin};')
        extra_decl.append(f" {'output' if direction == 'INPUT' else 'input'} {vector}fifo_{pin}")
    original_header = original_stub[:original_stub.rindex(');')+2]
    core_wrapper = original_header + '\n' + '\n'.join(declarations) + '\n'
    mappings = [f'.{pin}({pin})' for pin in base_names] + [f'.fifo_{pin}(fifo_{pin})' for pin, _, _ in ports]
    core_wrapper += ' xillyvga_logic logic_ins(\n  ' + ',\n  '.join(mappings) + '\n );\n'
    core_wrapper += ' xillyvga_fifo_bridge vga_fifo_wrapper_ins(\n  ' + ',\n  '.join(f'.{pin}(fifo_{pin})' for pin, _, _ in ports) + '\n );\nendmodule\n'
    bridge_ports = [f" {'input' if direction == 'INPUT' else 'output'} " + (f'[{width-1}:0] ' if width>1 else '') + pin for pin,width,direction in ports]
    bridge = '\nmodule xillyvga_fifo_bridge(\n' + ',\n'.join(bridge_ports) + '\n);\n vga_fifo vga_fifo(\n  ' + ',\n  '.join(f'.{pin}({pin})' for pin,_,_ in ports) + '\n );\nendmodule\n'
    logic_stub = original_header.replace('module xillyvga_core', 'module xillyvga_logic')
    logic_stub = logic_stub[:-2].rstrip() + ',\n' + ',\n'.join(extra_decl) + '\n);\nendmodule\n'
    header = '// Generated by scripts/ip/expose_vga_fifo.py; do not edit by hand.\n// Vendor logic remains in xillyvga_logic.edf; the FIFO is an explicit RTL IP.\n'
    target = DEST / 'xillyvga.srcs/sources_1/imports/verilog/xillyvga_core.v'
    target.write_text(header + core_wrapper + bridge + '\n' + logic_stub)
    (DEST/'netlist_provenance.json').write_text(json.dumps({'source': str(source_path.relative_to(ROOT)), 'source_sha256': hashlib.sha256(text.encode()).hexdigest(), 'exposed_fifo_ports': ports, 'rewired_pin_references': ref_count, 'remaining_logic_and_nets_identical': True}, indent=2)+'\n')
    print(f'PASS: exposed {len(ports)} FIFO ports ({ref_count} pin references); all other logic/nets identical')

if __name__ == '__main__':
    main()
