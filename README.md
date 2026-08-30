# Rachel Amiga Client

[![Amiga CI](https://github.com/rachel-multiverse/rachel-commodore-amiga/actions/workflows/ci.yml/badge.svg)](https://github.com/rachel-multiverse/rachel-commodore-amiga/actions/workflows/ci.yml)

A client for the Rachel card game for the Commodore Amiga, written in 68000 assembly.

## Requirements

- **Hardware**: Amiga 500, 1000, 2000, or later (Kickstart 1.3+)
- **Networking**: DB25 serial port + Hayes-compatible Wi-Fi modem
- **Assembler**: vasm, pending [Asm198x repeated-section compatibility](https://github.com/asm198x/asm198x/issues/409)
- **Disk mastering**: [Build198x](https://github.com/build198x/build198x) for conformance ADFs

## Building

```bash
make clean
make
make test
make conformance # Run RUBP codec checks under Emu198x
```

This produces `build/rachel` (Amiga executable).

## Controls

| Key | Action |
|-----|--------|
| O/P | Move cursor |
| SPACE | Select/deselect card |
| RETURN | Play selected cards |
| D | Draw card |
| Q | Quit game |

## Platform ID

Amiga = `0x0005` (5)

## Protocol

Uses RUBP (Rachel Unified Binary Protocol) - 64-byte fixed messages.

Full specification: [rachel-multiverse/protocol](https://github.com/rachel-multiverse/protocol) — also rendered at <https://rachel.stevehill.xyz/protocol>.

## About the Amiga

The Commodore Amiga (1985) was a 16/32-bit computer featuring:
- Motorola 68000 CPU at 7.14MHz (PAL)
- Custom chipset (Agnus, Denise, Paula)
- 256KB-2MB+ RAM
- Advanced graphics and sound for its era
- Preemptive multitasking OS
- Legendary demo scene

## Architecture

The Amiga uses a microkernel-based OS:
- **exec.library** - Core executive functions
- **dos.library** - File I/O and processes
- **SER:** device handler for serial communication

This client uses DOS library calls for console I/O and buffered serial access.

## Real networking hardware

The primary target is the **CBMSTUFF WiModem232**, a real DB25 RS-232 Wi-Fi
modem documented for direct use with an Amiga. Hayes-compatible Zimodem devices
that support raw `ATDhost:port` connections should also work.

Before starting Rachel:

1. Configure the modem's Wi-Fi connection using a terminal program.
2. Set both Serial Preferences and the modem to the same speed and `8N1`.
   Start with 9600 or 19200 baud on an unaccelerated Amiga.
3. Ensure hardware flow control is configured consistently at both ends.
4. Start Rachel and enter the server as `HOST:PORT`.

Rachel opens the Kickstart-compatible `SER:` stream, disables command echo and
Telnet translation, dials with the Hayes `ATD` command, and then exchanges raw
64-byte RUBP frames. It preserves partial frames across serial pauses. The
escape character is moved from `+` to `$ff` to make accidental command-mode
entry by binary game traffic exceptionally unlikely, and DTR/explicit hangup
are configured for shutdown.

The executable and modem state machine are tested in CI, but final validation
on a physical Amiga and modem remains outstanding.

## Files

- `src/main.asm` - Entry point, main loop
- `src/equates.asm` - System constants
- `src/display.asm` - Screen output (ANSI)
- `src/input.asm` - Keyboard input
- `src/rubp.asm` - RUBP protocol
- `src/game.asm` - Game rendering
- `src/connect.asm` - Connection handling
- `src/net/serial.asm` - SER: device driver
