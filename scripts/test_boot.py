"""Exercise the assembled OS through QEMU, reading actual VGA memory."""
import json
import os
import re
import socket
import subprocess
import time
from build import BUILD, build
from run import arguments


def main():
    image = build()
    with socket.socket() as reservation:
        reservation.bind(('127.0.0.1', 0))
        port = reservation.getsockname()[1]
    command = arguments(image) + ['-display', 'none', '-qmp',
                                  f'tcp:127.0.0.1:{port},server=on,wait=off']
    with (BUILD / 'test-qemu.log').open('w') as log:
        process = subprocess.Popen(command, stdout=log, stderr=log,
                                   creationflags=subprocess.CREATE_NO_WINDOW if os.name == 'nt' else 0)
        connection = None
        try:
            deadline = time.monotonic() + 15
            while time.monotonic() < deadline:
                if process.poll() is not None:
                    raise RuntimeError('QEMU exited; see build/test-qemu.log')
                try:
                    connection = socket.create_connection(('127.0.0.1', port), timeout=1)
                    break
                except OSError:
                    time.sleep(0.1)
            if connection is None:
                raise RuntimeError('QEMU did not open its monitor')
            connection.settimeout(5)
            stream = connection.makefile('rwb')
            json.loads(stream.readline())

            def qmp(name, **args):
                stream.write((json.dumps({'execute': name, 'arguments': args}) + '\n').encode())
                stream.flush()
                while True:
                    reply = json.loads(stream.readline())
                    if 'error' in reply:
                        raise RuntimeError(reply['error'])
                    if 'return' in reply:
                        return reply['return']

            qmp('qmp_capabilities')

            def screen():
                path = BUILD / 'vga.bin'
                qmp('pmemsave', val=0xb8000, size=4000, filename=str(path))
                data = path.read_bytes()[::2].decode('cp437')
                return '\n'.join(data[i:i+80] for i in range(0, 2000, 80))

            def key(code):
                qmp('human-monitor-command', **{'command-line': f'sendkey {code} 20'})
                time.sleep(0.045)

            def type_text(text):
                for char in text:
                    if char == ' ':
                        key('spc')
                    elif char.isupper():
                        key('shift-' + char.lower())
                    else:
                        key(char)

            def enter(text):
                type_text(text)
                key('ret')
                time.sleep(0.1)
                return screen()

            deadline = time.monotonic() + 15
            while 'erfan>' not in screen():
                if time.monotonic() > deadline:
                    raise AssertionError('Guest did not boot to a prompt')
                time.sleep(0.1)
            original = screen().splitlines()[:17]
            assert 'SYSTEM READY' in screen()
            assert 'KB conventional RAM' in screen()
            assert 'Command guide' in enter('help')
            assert 'no filesystem' in enter('about')
            assert 'Boot drive (BIOS number): 0' in enter('sysinfo')
            assert re.search(r'\d\d:\d\d:\d\d  /  BIOS', enter('time'))
            assert 'Hello World' in enter('ECHO Hello World')
            key('up')
            key('ret')
            assert screen().count('Hello World') >= 2
            type_text('echo editx')
            key('backspace')
            key('ret')
            assert '  edit ' in screen()
            type_text('discard')
            key('esc')
            assert 'Unknown command' in enter('invalid')
            assert 'erfan>' in enter('clear')
            assert 'Unknown command' not in screen()
            type_text('echo ' + 'x' * 90)
            key('ret')
            assert 'x' * 61 in screen()
            assert screen().splitlines()[:17] == original, 'Scrolling damaged dashboard'
            key('f1')
            assert 'Command guide' in screen()
            key('f2')
            assert 'Welcome to ErfanOS' in screen()
            enter('reboot')
            time.sleep(1)
            assert 'Welcome to ErfanOS' in screen()
            qmp('screendump', filename=str(BUILD / 'erfanos.ppm'))
            (BUILD / 'screen.txt').write_text(screen(), encoding='utf-8')
            assert 'System halted' in enter('halt')
            qmp('quit')
            process.wait(timeout=5)
            print('PASS: boot, commands, clock, case, editing, history, input limit, scroll, shortcuts, reboot, halt')
            print('Screenshot: build/erfanos.ppm')
        finally:
            if connection:
                connection.close()
            if process.poll() is None:
                process.terminate()
                process.wait(timeout=5)


if __name__ == '__main__':
    main()
