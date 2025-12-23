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
; Input IP address
; Stores result in ip_addr buffer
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

        ; Default IP
        move.b  #192,ip_addr
        move.b  #168,ip_addr+1
        move.b  #1,ip_addr+2
        move.b  #100,ip_addr+3

        lea     ip_default,a0
        bsr     print_string
        bsr     wait_key
        rts

; -----------------------------------------------------------------------------
; Data
; -----------------------------------------------------------------------------
        section data,data

ip_prompt:
        dc.b    "Enter server IP address:",0
ip_default:
        dc.b    "192.168.1.100",0
        even

        section bss,bss

ip_addr:
        ds.b    4
key_buffer:
        ds.b    4
        even
