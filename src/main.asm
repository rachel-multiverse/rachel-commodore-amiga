; =============================================================================
; RACHEL - AMIGA MAIN MODULE
; 68000 Assembly for Commodore Amiga
; =============================================================================

        include "equates.asm"

        section code,code

start:
        ; Save stack
        move.l  sp,_saveSP

        ; Get ExecBase
        move.l  4.w,a6
        move.l  a6,_ExecBase

        ; Open DOS library
        lea     dos_name,a1
        moveq   #0,d0
        jsr     _LVOOpenLibrary(a6)
        move.l  d0,_DOSBase
        beq     exit_error

        ; Get stdout
        move.l  _DOSBase,a6
        jsr     _LVOOutput(a6)
        move.l  d0,_stdout
        jsr     _LVOInput(a6)
        move.l  d0,_stdin

        bsr     display_init
        bsr     input_init
        jsr     net_init
        tst.w   d0
        bne     conn_failed
        bsr     rubp_init

        bsr     display_title
        bsr     wait_key

        bsr     input_ip_address
        bsr     do_connect
        tst.w   d0
        beq.s   conn_ok
        bra     conn_failed

conn_ok:
        bsr     send_hello
        bsr     wait_for_game

main_loop:
        jsr     net_recv
        tst.w   d0
        bne     ml_input

        bsr     rubp_validate
        tst.w   d0
        bne     ml_input

        bsr     get_message_type
        cmp.b   #MSG_WELCOME,d0
        bne.s   ml_not_welcome
        bsr     parse_welcome
        bra     ml_input

ml_not_welcome:
        cmp.b   #MSG_GAME_START,d0
        bne.s   ml_not_start
        moveq   #0,d0                   ; replace hand
        bsr     parse_cards
        bsr     render_game
        bra     ml_input

ml_not_start:
        cmp.b   #MSG_CARD_DRAWN,d0
        bne.s   ml_not_drawn
        moveq   #1,d0                   ; append to hand
        bsr     parse_cards
        bsr     render_game
        bra     ml_input

ml_not_drawn:
        cmp.b   #MSG_GAME_STATE,d0
        bne     ml_input
        bsr     process_game_state
        bsr     render_game
        tst.b   is_game_over            ; GAME_STATE signals end-of-game
        bne     game_over

ml_input:
        move.b  current_turn,d0
        move.b  my_index,d1
        cmp.b   d0,d1
        bne.s   main_loop

        bsr     get_key
        tst.b   d0
        beq.s   main_loop

        cmp.b   #KEY_QUIT,d0
        beq     quit_game
        cmp.b   #KEY_LEFT,d0
        beq.s   ml_left
        cmp.b   #KEY_RIGHT,d0
        beq.s   ml_right
        cmp.b   #KEY_SELECT,d0
        beq.s   ml_select
        cmp.b   #KEY_PLAY,d0
        beq.s   ml_play
        cmp.b   #KEY_DRAW,d0
        beq.s   ml_draw
        cmp.b   #'d',d0
        beq.s   ml_draw
        bra     main_loop

ml_left:
        bsr     cursor_left
        bsr     render_hand
        bra     main_loop

ml_right:
        bsr     cursor_right
        bsr     render_hand
        bra     main_loop

ml_select:
        bsr     toggle_select
        bsr     render_hand
        bra     main_loop

ml_play:
        bsr     count_selected
        tst.b   d0
        beq     main_loop
        move.b  #$FF,d0
        bsr     send_play_card
        bra     main_loop

ml_draw:
        moveq   #0,d0                   ; reason: cannot play
        bsr     send_draw
        bra     main_loop

; -----------------------------------------------------------------------------
; Wait for game to start
; -----------------------------------------------------------------------------
wait_for_game:
        bsr     display_clear

        move.w  #10,cursor_y
        clr.w   cursor_x

        lea     msg_waiting,a0
        bsr     print_string

wfg_loop:
        jsr     net_recv
        tst.w   d0
        bne.s   wfg_loop
        bsr     rubp_validate
        tst.w   d0
        bne.s   wfg_loop
        bsr     get_message_type
        cmp.b   #MSG_WELCOME,d0
        bne.s   wfg_not_welcome
        bsr     parse_welcome
        bra.s   wfg_loop
wfg_not_welcome:
        cmp.b   #MSG_GAME_START,d0       ; initial hand dealt -> start playing
        bne.s   wfg_loop
        moveq   #0,d0
        bsr     parse_cards
        rts

; -----------------------------------------------------------------------------
; Connection failed
; -----------------------------------------------------------------------------
conn_failed:
        bsr     display_clear
        move.w  #10,cursor_y
        clr.w   cursor_x
        lea     msg_conn_fail,a0
        bsr     print_string
        bsr     wait_key
        bra.s   quit_game

; -----------------------------------------------------------------------------
; Game over
; -----------------------------------------------------------------------------
game_over:
        bsr     display_clear
        move.w  #10,cursor_y
        clr.w   cursor_x
        lea     msg_game_over,a0
        bsr     print_string
        bsr     wait_key

; -----------------------------------------------------------------------------
; Quit game
; -----------------------------------------------------------------------------
quit_game:
        jsr     net_close

        ; Close DOS library
        move.l  _ExecBase,a6
        move.l  _DOSBase,a1
        jsr     _LVOCloseLibrary(a6)

clean_exit:
        move.l  _saveSP,sp
        moveq   #0,d0
        rts

exit_error:
        move.l  _saveSP,sp
        moveq   #20,d0
        rts

; -----------------------------------------------------------------------------
; Data
; -----------------------------------------------------------------------------
        section data,data

dos_name:
        dc.b    "dos.library",0
        even

msg_waiting:
        dc.b    "Waiting for game...",0
msg_conn_fail:
        dc.b    "Connection failed!",0
msg_game_over:
        dc.b    "GAME OVER!",0
        even

        include "display.asm"
        include "input.asm"
        include "rubp.asm"
        include "game.asm"
        include "connect.asm"
        include "net/serial_real.asm"

; -----------------------------------------------------------------------------
; BSS Section
; -----------------------------------------------------------------------------
        section bss,bss

_saveSP:
        ds.l    1
_ExecBase:
        ds.l    1
_DOSBase:
        ds.l    1
_stdout:
        ds.l    1
_stdin:
        ds.l    1

net_buffers:
        ds.b    128                 ; TX (64) + RX (64)

current_turn:
        ds.b    1
my_index:
        ds.b    1
cursor_x:
        ds.w    1
cursor_y:
        ds.w    1

        even
