"""Assemble and validate a reproducible 1.44 MB BIOS floppy image."""
from pathlib import Path
import os
import shutil
import subprocess

ROOT = Path(__file__).resolve().parents[1]
BUILD = ROOT / 'build'
SECTORS = 16


def tool(name, variable):
    override = os.environ.get(variable)
    if override:
        return override
    installed = shutil.which(name)
    if installed:
        return installed
    for candidate in (ROOT / '.tools').rglob(name + '.exe'):
        return str(candidate)
    raise SystemExit(f'{name} not found. Install it or set {variable} to its executable path.')


def build():
    nasm = tool('nasm', 'NASM')
    BUILD.mkdir(exist_ok=True)
    for source, output in [('boot/boot.asm', 'boot.bin'), ('kernel/boot2.asm', 'kernel.bin')]:
        # Flat real-mode binaries intentionally use 16-bit absolute addresses.
        subprocess.run([nasm, '-f', 'bin', '-Wall', '-Wno-reloc-abs-word', '-Werror',
                        f'-DKERNEL_SECTORS={SECTORS}', str(ROOT / source),
                        '-o', str(BUILD / output)], check=True)
    boot = (BUILD / 'boot.bin').read_bytes()
    kernel = (BUILD / 'kernel.bin').read_bytes()
    if len(boot) != 512 or boot[-2:] != b'\x55\xaa':
        raise SystemExit('Invalid boot sector size or signature.')
    if not 0 < len(kernel) <= SECTORS * 512:
        raise SystemExit(f'Kernel must fit in {SECTORS * 512} bytes; got {len(kernel)}.')
    image = (boot + kernel).ljust(1474560, b'\0')
    path = BUILD / 'erfanos.img'
    path.write_bytes(image)
    print(f'Built {path}: boot {len(boot)} B, kernel {len(kernel)} B, image {len(image)} B')
    return path


if __name__ == '__main__':
    build()
