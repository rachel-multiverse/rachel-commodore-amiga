; =============================================================================
; AMIGA GAME RENDERING MODULE
; Card game display and state management
; =============================================================================

        section code,code

; GAME_STATE / WELCOME / hand decoding lives in rubp.asm (process_game_state,
; parse_welcome, parse_cards). This module owns rendering and input only.

; -----------------------------------------------------------------------------
; Render complete game screen
; -----------------------------------------------------------------------------
render_game:
        bsr     display_clear

        ; Discard pile
        move.w  #2,cursor_y
        move.w  #5,cursor_x
        bsr     set_cursor
        lea     lbl_discard,a0
        bsr     print_string
        move.b  discard_top,d0
        bsr     print_card

        ; Current suit
        move.w  #4,cursor_y
        move.w  #5,cursor_x
        bsr     set_cursor
        lea     lbl_suit,a0
        bsr     print_string
        move.b  current_suit,d0
        bsr     print_suit

        ; Draw penalty
        move.b  draw_count,d0
        beq.s   rg_hand
        move.w  #6,cursor_y
        move.w  #5,cursor_x
        bsr     set_cursor
        lea     lbl_draw,a0
        bsr     print_string
        move.b  draw_count,d0
        bsr     print_decimal

        ; Render hand
rg_hand:
        bsr     render_hand

        ; Status line
        move.w  #22,cursor_y
        move.w  #1,cursor_x
        bsr     set_cursor
        move.b  current_turn,d0
        move.b  my_index,d1
        cmp.b   d0,d1
        bne.s   rg_wait
        lea     lbl_your_turn,a0
        bra.s   rg_status
rg_wait:
        lea     lbl_waiting,a0
rg_status:
        bsr     print_string
        rts

; -----------------------------------------------------------------------------
; Render player hand
; -----------------------------------------------------------------------------
render_hand:
        move.w  #14,cursor_y
        move.w  #1,cursor_x
        bsr     set_cursor

        lea     hand_cards,a2
        lea     hand_selected,a3
        move.w  hand_count,d2
        tst.w   d2
        beq.s   rh_done
        subq.w  #1,d2
        moveq   #0,d3
rh_loop:
        move.w  hand_cursor,d4
        cmp.w   d3,d4
        bne.s   rh_nosel
        move.b  #'[',d0
        bsr     print_char
        bra.s   rh_card
rh_nosel:
        move.b  #' ',d0
        bsr     print_char
rh_card:
        move.b  (a2)+,d0
        bsr     print_card

        tst.b   (a3)+
        beq.s   rh_notsel
        move.b  #'*',d0
        bsr     print_char
        bra.s   rh_next
rh_notsel:
        move.b  #' ',d0
        bsr     print_char
rh_next:
        addq.w  #1,d3
        dbf     d2,rh_loop
rh_done:
        rts

; -----------------------------------------------------------------------------
; Print card
; Entry: D0.B = card code (RUBP suit in bits 7-6, rank in bits 5-0)
; -----------------------------------------------------------------------------
print_card:
        move.w  d0,-(sp)
        and.w   #$3F,d0
        cmp.w   #2,d0
        blo.s   pc_unknown
        cmp.w   #14,d0
        bhi.s   pc_unknown
        lea     ranks,a0
        move.b  0(a0,d0.w),d0
        bsr     print_char

        move.w  (sp)+,d0
        and.w   #$FF,d0
        lsr.w   #6,d0
        bra.s   print_suit

pc_unknown:
        addq.l  #2,sp
        moveq   #'?',d0
        bsr     print_char
        moveq   #'?',d0
        bra     print_char

; -----------------------------------------------------------------------------
; Print suit
; Entry: D0.B = suit (0-3)
; -----------------------------------------------------------------------------
print_suit:
        and.w   #$FF,d0
        cmp.w   #3,d0
        bls.s   ps_valid
        moveq   #'-',d0              ; no nomination ($FF)
        bra     print_char
ps_valid:
        lea     suits,a0
        move.b  0(a0,d0.w),d0
        bsr     print_char
        rts

; -----------------------------------------------------------------------------
; Cursor movement
; -----------------------------------------------------------------------------
cursor_left:
        move.w  hand_cursor,d0
        tst.w   d0
        beq.s   cl_done
        subq.w  #1,d0
        move.w  d0,hand_cursor
cl_done:
        rts

cursor_right:
        move.w  hand_cursor,d0
        move.w  hand_count,d1
        subq.w  #1,d1
        cmp.w   d1,d0
        bge.s   cr_done
        addq.w  #1,d0
        move.w  d0,hand_cursor
cr_done:
        rts

; -----------------------------------------------------------------------------
; Toggle card selection
; -----------------------------------------------------------------------------
toggle_select:
        move.w  hand_cursor,d0
        lea     hand_selected,a0
        not.b   0(a0,d0.w)
        rts

; -----------------------------------------------------------------------------
; Count selected cards
; Exit: D0.B = count
; -----------------------------------------------------------------------------
count_selected:
        lea     hand_selected,a0
        move.w  hand_count,d1
        clr.b   d0
        tst.w   d1
        beq.s   cs_done
        subq.w  #1,d1
cs_loop:
        tst.b   (a0)+
        beq.s   cs_next
        addq.b  #1,d0
cs_next:
        dbf     d1,cs_loop
cs_done:
        rts

; -----------------------------------------------------------------------------
; Data
; -----------------------------------------------------------------------------
        section data,data

ranks:
        dc.b    "??23456789TJQKA"
suits:
        dc.b    "HDCS"

lbl_discard:
        dc.b    "Discard: ",0
lbl_suit:
        dc.b    "Suit: ",0
lbl_draw:
        dc.b    "Draw penalty: ",0
lbl_your_turn:
        dc.b    "[YOUR TURN] O/P:move SPACE:select RETURN:play D:draw Q:quit",0
lbl_waiting:
        dc.b    "Waiting for other player...",0
        even

        section bss,bss

discard_top:
        ds.b    1
current_suit:
        ds.b    1               ; active suit nomination (GAME_STATE @3)
draw_count:
        ds.b    1               ; pending draws (GAME_STATE @4)
direction:
        ds.b    1               ; 0=clockwise, 1=counter-clockwise (GAME_STATE @1)
pending_skips:
        ds.b    1               ; pending skips (GAME_STATE @5)
deck_count:
        ds.b    1               ; cards left in deck (GAME_STATE @6)
is_game_over:
        ds.b    1               ; 0=playing, 1=over (GAME_STATE @15)
winner_index:
        ds.b    1               ; winner seat, 0xFF none (GAME_STATE @16)
player_count:
        ds.b    1               ; total players (WELCOME @4)
conn_state:
        ds.b    1               ; CONN_* connection state
        even
player_counts:
        ds.b    8               ; card count per player (GAME_STATE @7-14)
        even
hand_count:
        ds.w    1
hand_cursor:
        ds.w    1
hand_cards:
        ds.b    20
hand_selected:
        ds.b    20
        even

