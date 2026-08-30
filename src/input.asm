; =============================================================================
; AMIGA INPUT MODULE
; Keyboard input via DOS library
; =============================================================================

        section code,code

; -----------------------------------------------------------------------------
; Initialize input
; -----------------------------------------------------------------------------
input_init:
        rts

; -----------------------------------------------------------------------------
; Wait for any key
; -----------------------------------------------------------------------------
wait_key:
        move.l  _DOSBase,a6
        move.l  _stdin,d1
        lea     key_buffer,a0
        move.l  a0,d2
        moveq   #1,d3
        jsr     _LVORead(a6)
        rts

; -----------------------------------------------------------------------------
; Get key (non-blocking)
; Exit: D0.B = key code (0 if no key)
; -----------------------------------------------------------------------------
get_key:
        move.l  _DOSBase,a6

        ; Check if key available (wait 1 tick = 1/50 sec)
        move.l  _stdin,d1
        moveq   #1,d2
        jsr     _LVOWaitForChar(a6)
        tst.l   d0
        beq.s   gk_none

        ; Read the key
        move.l  _stdin,d1
        lea     key_buffer,a0
        move.l  a0,d2
        moveq   #1,d3
        jsr     _LVORead(a6)

        move.b  key_buffer,d0

        ; Convert to uppercase
        cmp.b   #'a',d0
        bcs.s   gk_done
        cmp.b   #'z'+1,d0
        bcc.s   gk_done
        sub.b   #32,d0
gk_done:
        rts

gk_none:
        clr.b   d0
        rts

; -----------------------------------------------------------------------------
; Input server address as HOST:PORT into server_address.
; -----------------------------------------------------------------------------
input_ip_address:
        bsr     display_clear
        move.w  #8,cursor_y
        move.w  #20,cursor_x
        bsr     set_cursor
        lea     ip_prompt,a0
        bsr     print_string

        move.w  #10,cursor_y
        move.w  #20,cursor_x
        bsr     set_cursor

        lea     server_address,a2
        moveq   #0,d4
ipa_read:
        move.l  _DOSBase,a6
        move.l  _stdin,d1
        lea     key_buffer,a0
        move.l  a0,d2
        moveq   #1,d3
        jsr     _LVORead(a6)
        tst.l   d0
        ble.s   ipa_done
        move.b  key_buffer,d0
        cmp.b   #13,d0
        beq.s   ipa_done
        cmp.b   #10,d0
        beq.s   ipa_done
        cmp.b   #8,d0
        beq.s   ipa_backspace
        cmp.b   #127,d0
        beq.s   ipa_backspace
        cmp.b   #32,d0
        bcs.s   ipa_read
        cmp.w   #63,d4
        bcc.s   ipa_read
        move.b  d0,(a2)+
        addq.w  #1,d4
        bra.s   ipa_read
ipa_backspace:
        tst.w   d4
        beq.s   ipa_read
        subq.l  #1,a2
        subq.w  #1,d4
        bra.s   ipa_read
ipa_done:
        clr.b   (a2)
        rts

; -----------------------------------------------------------------------------
; Data
; -----------------------------------------------------------------------------
        section data,data

ip_prompt:
        dc.b    "Enter Rachel server HOST:PORT:",0
        even

        section bss,bss

server_address:
        ds.b    64
key_buffer:
        ds.b    4
        even
