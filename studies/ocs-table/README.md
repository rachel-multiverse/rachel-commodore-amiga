# Rachel • OCS table study

![OCS table study showing two selected counters](preview.png)

The preview is shown at 3×. The 320 × 200 table.iff is an uncompressed, four-plane ILBM with 16 RGB4 colours. The bitmap takes 32,000 bytes before display buffers or OS overhead. No ROM is included.

This static fixture shows Nell, Jules and Ada across the table. You face a two of hearts, have selected two counters in order and are retaining the two of clubs. The fourth two is already visible, making this an interesting case for evaluating the cost of a reserve. The sample state is illustrative. No actions are transmitted.

From this directory run `python3 table.py` with Pillow 9.1+ installed to regenerate both files. Run `python3 verify.py` with FFmpeg on PATH to compare the independently decoded ILBM and the RGB preview pixel for pixel.

This is a host-generated asset study for Rachel Amiga issue 1. It does not run the console client, emulate the machine or implement interactive input. A native renderer still needs real snapshot binding, readable face cards, hand paging, input, animation, serial timing tests and hardware validation.
