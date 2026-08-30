import pathlib
import unittest


ROOT = pathlib.Path(__file__).parents[1]
MAIN = (ROOT / "src/main.asm").read_text()
INPUT = (ROOT / "src/input.asm").read_text()
SERIAL = (ROOT / "src/net/serial_real.asm").read_text()


class AmigaModemTransportTests(unittest.TestCase):
    def test_real_transport_is_built(self):
        self.assertIn('include "net/serial_real.asm"', MAIN)

    def test_ser_stream_uses_correct_bidirectional_mode(self):
        self.assertRegex(SERIAL, r"MODE_OLDFILE\s+equ 1005")
        self.assertIn('ser_name:           dc.b "SER:",0', SERIAL)
        self.assertNotIn("AT+CIPSTART", SERIAL)
        self.assertNotIn("AT+CIPSEND", SERIAL)

    def test_hayes_connection_enters_raw_tcp_mode(self):
        self.assertIn('cmd_dial:           dc.b "ATD",0', SERIAL)
        self.assertIn('cmd_raw_mode:       dc.b "AT*T0"', SERIAL)
        self.assertIn('response_connect:   dc.b "CONNECT",0', SERIAL)
        self.assertIn("bsr     drain_response_line", SERIAL)

    def test_binary_safety_and_hangup_are_configured(self):
        self.assertIn("S2=255&D2", SERIAL)
        self.assertIn("escape_sequence:    dc.b $ff,$ff,$ff,0", SERIAL)
        self.assertIn('cmd_hangup:         dc.b "ATH",13,0', SERIAL)

    def test_receive_progress_survives_short_serial_pauses(self):
        receive = SERIAL[SERIAL.index("net_recv:"):SERIAL.index("net_close:")]
        self.assertIn("move.w  rx_frame_count,d4", receive)
        self.assertIn("move.w  d4,rx_frame_count", receive)
        self.assertIn("clr.w   rx_frame_count", receive)

    def test_user_enters_host_and_port(self):
        self.assertIn("server_address:", INPUT)
        self.assertIn('"Enter Rachel server HOST:PORT:"', INPUT)
        self.assertNotIn("192.168.1.100", INPUT)
        self.assertIn("validate_server_address:", SERIAL)

    def test_cross_section_network_calls_are_relocatable(self):
        for source in (MAIN, (ROOT / "src/connect.asm").read_text(),
                       (ROOT / "src/rubp.asm").read_text()):
            self.assertNotRegex(source, r"\bbsr\s+net_(?:init|connect|send|recv|close)\b")


if __name__ == "__main__":
    unittest.main()
