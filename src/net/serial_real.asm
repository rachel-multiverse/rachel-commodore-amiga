; =============================================================================
; AMIGA DB25 HAYES WI-FI MODEM TRANSPORT
; =============================================================================
; Primary hardware: CBMSTUFF WiModem232.  Other raw Hayes-style Wi-Fi modems
; (including Zimodem builds) can work when they accept ATDhost:port.
;
; SER: is used instead of direct custom-chip access so serial.device provides
; buffering and flow control.  MODE_OLDFILE is the bidirectional stream mode.
; On Kickstart 1.x, set baud/8N1 in Serial Preferences; later Port-Handlers can
; also accept those parameters in the device name, but relying on that would
; exclude the original A500/A1000/A2000 target.

MODE_OLDFILE    equ 1005
MODEM_TIMEOUT   equ 500             ; WaitForChar ticks (about ten seconds PAL)

net_init:
        move.l  _DOSBase,a6
        lea     ser_name,a0
        move.l  a0,d1
        move.l  #MODE_OLDFILE,d2
        jsr     _LVOOpen(a6)
        move.l  d0,_SerHandle
        beq.s   ni_fail
        clr.w   rx_frame_count

        ; Establish known verbose, echoed command mode.
        lea     cmd_attention,a0
        bsr     send_at_string
        lea     response_ok,a0
        bsr     wait_for_token
        tst.w   d0
        bne.s   ni_close_fail

        lea     cmd_setup,a0         ; E0 Q0 V1, raw TCP, DTR hangup
        bsr     send_at_string
        lea     response_ok,a0
        bsr     wait_for_token
        tst.w   d0
        bne.s   ni_close_fail

        ; WiModem232 raw-mode command. ERROR is tolerated for generic modems.
        lea     cmd_raw_mode,a0
        bsr     send_at_string
        bsr     wait_for_ok_or_error
        clr.w   d0
        rts

ni_close_fail:
        move.l  _DOSBase,a6
        move.l  _SerHandle,d1
        jsr     _LVOClose(a6)
        clr.l   _SerHandle
ni_fail:
        moveq   #-1,d0
        rts

; Dial the user-entered HOST:PORT. A successful Hayes dial enters transparent
; online mode; RUBP bytes thereafter cross the TCP stream without ESP framing.
net_connect:
        tst.l   _SerHandle
        beq.s   nco_fail
        bsr     validate_server_address
        tst.w   d0
        bne.s   nco_fail
        lea     cmd_dial,a0
        bsr     send_at_string
        lea     server_address,a0
        bsr     send_at_string
        lea     command_cr,a0
        bsr     send_at_string
        lea     response_connect,a0
        bsr     wait_for_token
        tst.w   d0
        bne.s   nco_fail
        bsr     drain_response_line
        clr.w   d0
        rts
nco_fail:
        moveq   #-1,d0
        rts

; Require a non-empty host, one colon, and a non-empty decimal port.
validate_server_address:
        lea     server_address,a0
        tst.b   (a0)
        beq.s   vsa_bad
vsa_host:
        move.b  (a0)+,d0
        beq.s   vsa_bad
        cmp.b   #':',d0
        bne.s   vsa_host
        tst.b   (a0)
        beq.s   vsa_bad
vsa_port:
        move.b  (a0)+,d0
        beq.s   vsa_good
        cmp.b   #'0',d0
        bcs.s   vsa_bad
        cmp.b   #'9'+1,d0
        bcc.s   vsa_bad
        bra.s   vsa_port
vsa_good:
        clr.w   d0
        rts
vsa_bad:
        moveq   #-1,d0
        rts

; A0 -> null-terminated string. Return D0 from Write.
send_at_string:
        movem.l d2-d3/a2,-(sp)
        move.l  a0,a2
        moveq   #0,d3
sas_len:
        tst.b   (a0)+
        beq.s   sas_write
        addq.l  #1,d3
        bra.s   sas_len
sas_write:
        tst.l   d3
        beq.s   sas_empty
        move.l  _DOSBase,a6
        move.l  _SerHandle,d1
        move.l  a2,d2
        jsr     _LVOWrite(a6)
        bra.s   sas_done
sas_empty:
        moveq   #0,d0
sas_done:
        movem.l (sp)+,d2-d3/a2
        rts

; Read one byte after waiting one tick. D0=-1 means no byte/error.
serial_read_byte:
        move.l  _DOSBase,a6
        move.l  _SerHandle,d1
        moveq   #1,d2
        jsr     _LVOWaitForChar(a6)
        tst.l   d0
        beq.s   srb_none
        move.l  _SerHandle,d1
        lea     ser_byte_buf,a0
        move.l  a0,d2
        moveq   #1,d3
        jsr     _LVORead(a6)
        cmp.l   #1,d0
        bne.s   srb_none
        moveq   #0,d0
        move.b  ser_byte_buf,d0
        rts
srb_none:
        moveq   #-1,d0
        rts

; A0 -> token. Ignore boot banners/line endings and match within timeout.
wait_for_token:
        movem.l d4/a2-a3,-(sp)
        move.l  a0,a2
        move.l  a0,a3
        move.w  #MODEM_TIMEOUT-1,d4
wft_loop:
        bsr     serial_read_byte
        tst.w   d0
        bmi.s   wft_tick
        cmp.b   (a3),d0
        bne.s   wft_restart
        addq.l  #1,a3
        tst.b   (a3)
        beq.s   wft_good
        bra.s   wft_loop
wft_restart:
        move.l  a2,a3
        cmp.b   (a3),d0
        bne.s   wft_loop
        addq.l  #1,a3
        tst.b   (a3)
        beq.s   wft_good
        bra.s   wft_loop
wft_tick:
        dbf     d4,wft_loop
        moveq   #-1,d0
        bra.s   wft_done
wft_good:
        clr.w   d0
wft_done:
        movem.l (sp)+,d4/a2-a3
        rts

; Optional vendor command response: both OK and ERROR are terminal responses.
wait_for_ok_or_error:
        move.w  #MODEM_TIMEOUT-1,d4
wfoe_loop:
        bsr     serial_read_byte
        tst.w   d0
        bmi.s   wfoe_tick
        cmp.b   #'O',d0
        beq.s   wfoe_terminal
        cmp.b   #'E',d0
        beq.s   wfoe_terminal
        bra.s   wfoe_loop
wfoe_tick:
        dbf     d4,wfoe_loop
        moveq   #-1,d0
        rts
wfoe_terminal:
        bsr     drain_response_line
        clr.w   d0
        rts

; Consume the remainder of a textual modem response. CR alone is accepted
; after one quiet tick; CRLF is consumed completely.
drain_response_line:
        clr.w   d5
drl_loop:
        bsr     serial_read_byte
        tst.w   d0
        bmi.s   drl_quiet
        cmp.b   #10,d0
        beq.s   drl_done
        cmp.b   #13,d0
        bne.s   drl_loop
        moveq   #1,d5
        bra.s   drl_loop
drl_quiet:
        tst.w   d5
        beq.s   drl_loop
drl_done:
        clr.w   d0
        rts

; Write exactly one RUBP frame in transparent online mode.
net_send:
        move.l  _DOSBase,a6
        move.l  _SerHandle,d1
        lea     net_buffers,a0
        move.l  a0,d2
        moveq   #MESSAGE_SIZE,d3
        jsr     _LVOWrite(a6)
        cmp.l   #MESSAGE_SIZE,d0
        bne.s   ns_fail
        clr.w   d0
        rts
ns_fail:
        moveq   #-1,d0
        rts

; Accumulate a frame across non-blocking calls. A short serial pause never
; discards bytes already read, unlike the original implementation.
net_recv:
        move.w  rx_frame_count,d4
        lea     net_buffers+MESSAGE_SIZE,a2
        adda.w  d4,a2
nr_loop:
        cmp.w   #MESSAGE_SIZE,d4
        beq.s   nr_complete
        bsr     serial_read_byte
        tst.w   d0
        bmi.s   nr_partial
        move.b  d0,(a2)+
        addq.w  #1,d4
        bra.s   nr_loop
nr_complete:
        clr.w   rx_frame_count
        clr.w   d0
        rts
nr_partial:
        move.w  d4,rx_frame_count
        moveq   #1,d0
        rts

; S2 is moved to $ff at setup, making accidental escape by ordinary RUBP data
; exceptionally unlikely. Use that value with guard delays, then issue ATH.
net_close:
        tst.l   _SerHandle
        beq.s   ncl_done
        move.l  _DOSBase,a6
        moveq   #60,d1
        jsr     _LVODelay(a6)
        lea     escape_sequence,a0
        bsr     send_at_string
        move.l  _DOSBase,a6
        moveq   #60,d1
        jsr     _LVODelay(a6)
        lea     cmd_hangup,a0
        bsr     send_at_string
        move.l  _DOSBase,a6
        move.l  _SerHandle,d1
        jsr     _LVOClose(a6)
        clr.l   _SerHandle
ncl_done:
        rts

        section data,data

ser_name:           dc.b "SER:",0
cmd_attention:      dc.b "AT",13,0
; Verbose responses; echo/quiet/telnet off; escape=$ff; DTR closes connection.
cmd_setup:          dc.b "ATE0Q0V1S2=255&D2",13,0
cmd_raw_mode:       dc.b "AT*T0",13,0
cmd_dial:           dc.b "ATD",0
command_cr:         dc.b 13,0
cmd_hangup:         dc.b "ATH",13,0
escape_sequence:    dc.b $ff,$ff,$ff,0
response_ok:        dc.b "OK",0
response_connect:   dc.b "CONNECT",0
        even

        section bss,bss

_SerHandle:         ds.l 1
rx_frame_count:     ds.w 1
ser_byte_buf:       ds.b 2
        even
