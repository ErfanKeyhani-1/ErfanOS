"""Build and launch ErfanOS in an isolated QEMU guest."""
import subprocess
from build import build, tool


def arguments(image):
    return [tool('qemu-system-i386', 'QEMU'), '-name', 'ErfanOS 0.2',
            '-machine', 'pc', '-m', '16', '-boot', 'a',
            '-drive', f'file={image},format=raw,if=floppy,readonly=on',
            '-nic', 'none', '-rtc', 'base=localtime']


if __name__ == '__main__':
    subprocess.run(arguments(build()), check=True)
