# ErfanOS

A small operating system built from scratch in x86 assembly. It boots from a
1.44 MB floppy image into an interactive, navy-and-teal VGA terminal.

![ErfanOS running in QEMU](docs/preview.png)

## What works

- Two-stage BIOS boot with disk-read retries and a readable failure message.
- Styled welcome screen, machine information, and an independently scrolling terminal.
- Keyboard input with backspace, bounded input, last-command recall, and shortcuts.
- Nine shell commands, including live BIOS memory information and hardware time.
- Reproducible builds and an automated QEMU integration test.

This is a **16-bit real-mode learning OS**, using BIOS services. It does not yet
have protected mode, a filesystem, processes, networking, or persistent storage.
The shell runs inside the guest; it is not a host terminal or a web mockup.

## Build and run

Requires Python 3.9+, [NASM](https://www.nasm.us/), and
[QEMU](https://www.qemu.org/download/). No GCC or Python packages are needed.
Put the executables on PATH, set `NASM` / `QEMU` to their executable paths, or
unpack portable Windows tools anywhere under `.tools/` (ignored by Git).

```powershell
python scripts/build.py
python scripts/run.py
```

On Windows, `./run.ps1` also builds and launches the OS. On Linux/macOS, use the
same Python scripts with `python3`. Build output is `build/erfanos.img`.

The emulator uses a read-only floppy image, 16 MB of guest RAM, no network card,
and a hardware clock initialized from local time. Click the QEMU window to type.
Press **Ctrl+Alt+G** to release captured input. Use **F2** for the welcome screen
before taking a screenshot. Close the QEMU window to exit.

## Shell

| Command | Action |
| --- | --- |
| `help` | Show all commands |
| `about` | Project information and limitations |
| `sysinfo` | CPU mode, display, conventional RAM, and BIOS boot drive |
| `time` | Read the BIOS hardware clock |
| `echo TEXT` | Print text, preserving its case |
| `clear` | Clear only the terminal |
| `home` | Restore the welcome screen |
| `reboot` | Reboot the guest |
| `halt` | Stop the guest CPU until reset |

Commands are case-insensitive. **F1** opens help, **F2** restores the home screen,
**Up** recalls the last submitted line, **Esc** clears the current input, and
**Backspace** deletes a character. Input is limited to 66 printable ASCII characters.

## Verify

```powershell
python scripts/test_boot.py
```

The test boots the actual assembled image in headless QEMU, sends keyboard events,
and reads VGA memory to check commands, editing, history, input limits, scrolling,
shortcuts, reboot, and halt. It also saves `build/erfanos.ppm`, a screenshot captured
directly from the emulator, and `build/screen.txt`.

## Layout and boot contract

- `boot/boot.asm`: 512-byte boot sector, loaded by the BIOS at `0000:7C00`.
- `kernel/boot2.asm`: shell and VGA interface, loaded at `0000:8000`.
- `scripts/build.py`: assembles both stages and checks image size/signature.
- `scripts/run.py`: builds and launches QEMU.
- `scripts/test_boot.py`: end-to-end guest integration checks.

The loader reads 16 sectors starting at floppy CHS 0/0/2, all within the first
track. The kernel must fit in 8 KiB; the build rejects larger kernels. The stack
grows below `7C00`, outside the loaded kernel. This image targets a legacy BIOS
floppy boot, not native UEFI or installation onto a hard drive.

The older checked-in `.bin` and `.img` files are historical artifacts and are not
used by the scripts. Always build from source to run the current version.

"Rome wasn't built in a day, and neither was ErfanOS."
