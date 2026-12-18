"""Source contracts for the console renderer, not a 68000 execution test."""
import re
import unittest
from pathlib import Path

SRC = Path(__file__).resolve().parents[1] / "src"
GAME = (SRC / "game.asm").read_text()


class CardDisplay(unittest.TestCase):
    def test_wire_card_layout(self):
        code = GAME.split("print_card:")[1].split("print_suit:")[0]
        # The Swift PLAY_CARD fixture encodes AH as 0x0e.
        ranks, suits = [re.search(label + r':\s+dc\.b\s+"([^"]+)"', GAME)[1]
                        for label in ("ranks", "suits")]
        mask = int(re.search(r"and\.w\s+#\$([0-9A-Fa-f]+),d0", code)[1], 16)
        shift = int(re.search(r"lsr\.w\s+#(\d+),d0", code)[1])
        self.assertIn("cmp.w   #2,d0", code)
        self.assertIn("cmp.w   #14,d0", code)
        for suit, symbol in enumerate("HDCS"):
            for rank, face in enumerate("23456789TJQKA", start=2):
                wire = suit * 64 + rank
                self.assertEqual(ranks[wire & mask] + suits[wire >> shift], face + symbol)

    def test_dos_write_preserves_hand_loop(self):
        code = (SRC / "display.asm").read_text().split("print_char:")[1].split("print_string:")[0]
        before, after = code.split("_LVOWrite")
        self.assertRegex(before, r"movem\.l\s+d1-d3,-\(sp\)")
        self.assertRegex(after, r"movem\.l\s+\(sp\)\+,d1-d3")
