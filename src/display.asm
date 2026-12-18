; =============================================================================
; AMIGA DISPLAY MODULE
; Uses DOS library and ANSI escape sequences
; =============================================================================

        section code,code

; -----------------------------------------------------------------------------
; Initialize display
; -----------------------------------------------------------------------------
display_init:
        bsr     display_clear
        rts

; -----------------------------------------------------------------------------
; Clear screen (ANSI)
; -----------------------------------------------------------------------------
display_clear:
        lea     ansi_clear,a0
        bsr     print_string
        rts

; -----------------------------------------------------------------------------
; Set cursor position
; Entry: cursor_x, cursor_y contain position
; -----------------------------------------------------------------------------
set_cursor:
        ; Build ANSI sequence: CSI row;colH
        lea     pos_buffer,a0
        move.b  #CSI,(a0)+

        ; Row (1-based)
        move.w  cursor_y,d0
        addq.w  #1,d0
        bsr     write_decimal

        move.b  #$3b,(a0)+              ; semicolon

        ; Column (1-based)
        move.w  cursor_x,d0
        addq.w  #1,d0
        bsr     write_decimal

        move.b  #'H',(a0)+
        clr.b   (a0)

        lea     pos_buffer,a0
        bsr     print_string
        rts

; Write decimal to buffer at A0
write_decimal:
        and.w   #$FF,d0
        move.w  d0,d1
        divu    #10,d0
        tst.w   d0
        beq.s   wd_units
        add.b   #'0',d0
        move.b  d0,(a0)+
wd_units:
        move.w  d1,d0
        divu    #10,d0
        swap    d0
        add.b   #'0',d0
        move.b  d0,(a0)+
        rts

; -----------------------------------------------------------------------------
; Print character
; Entry: D0.B = character
; -----------------------------------------------------------------------------
print_char:
        movem.l d1-d3,-(sp)           ; preserve caller counters across DOS Write
        move.b  d0,char_buffer
        move.l  _DOSBase,a6
        move.l  _stdout,d1
        lea     char_buffer,a0
        move.l  a0,d2
        moveq   #1,d3
        jsr     _LVOWrite(a6)
        movem.l (sp)+,d1-d3
        rts

; -----------------------------------------------------------------------------
; Print string
; Entry: A0 = pointer to null-terminated string
; -----------------------------------------------------------------------------
print_string:
        movem.l d2-d3/a2,-(sp)
        move.l  a0,a2

        ; Find string length
        moveq   #0,d3
ps_len:
        tst.b   (a0)+
        beq.s   ps_write
        addq.l  #1,d3
        bra.s   ps_len

ps_write:
        tst.l   d3
        beq.s   ps_done
        move.l  _DOSBase,a6
        move.l  _stdout,d1
        move.l  a2,d2
        jsr     _LVOWrite(a6)
ps_done:
        movem.l (sp)+,d2-d3/a2
        rts

; -----------------------------------------------------------------------------
; Print decimal number (0-255)
; Entry: D0.B = number
; -----------------------------------------------------------------------------
print_decimal:
        and.w   #$FF,d0
        move.w  d0,d1
        move.w  d0,d2

        ; Hundreds
        divu    #100,d0
        tst.w   d0
        beq.s   pd_skip100
        add.b   #'0',d0
        bsr     print_char
pd_skip100:
        ; Tens
        move.w  d1,d0
        divu    #10,d0
        and.w   #$FF,d0
        tst.w   d0
        bne.s   pd_do10
        move.w  d2,d0
        cmp.w   #100,d0
        bcs.s   pd_skip10
pd_do10:
        move.w  d1,d0
        divu    #10,d0
        and.w   #$FF,d0
        add.b   #'0',d0
        bsr     print_char
pd_skip10:
        ; Ones
        move.w  d1,d0
        divu    #10,d0
        swap    d0
        add.b   #'0',d0
        bsr     print_char
        rts

; -----------------------------------------------------------------------------
; Display title screen
; -----------------------------------------------------------------------------
display_title:
        bsr     display_clear

        move.w  #8,cursor_y
        move.w  #30,cursor_x
        bsr     set_cursor
        lea     title1,a0
        bsr     print_string

        move.w  #10,cursor_y
        move.w  #25,cursor_x
        bsr     set_cursor
        lea     title2,a0
        bsr     print_string

        move.w  #14,cursor_y
        move.w  #30,cursor_x
        bsr     set_cursor
        lea     title3,a0
        bsr     print_string
        rts

; -----------------------------------------------------------------------------
; Data
; -----------------------------------------------------------------------------
        section data,data

ansi_clear:
        dc.b    CSI,"2J",CSI,"H",0

title1:
        dc.b    "R A C H E L",0
title2:
        dc.b    "The Multiplayer Card Game",0
title3:
        dc.b    "Amiga Edition",0
        even

        section bss,bss

char_buffer:
        ds.b    4
pos_buffer:
        ds.b    16
        even

