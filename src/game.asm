; =============================================================================
; AMIGA GAME RENDERING MODULE
; Card game display and state management
; =============================================================================

        section code,code

; -----------------------------------------------------------------------------
; Process game state from received message
; -----------------------------------------------------------------------------
process_game_state:
        lea     net_buffers+64+PAYLOAD_START,a0

        ; Byte 0: Current player index
        move.b  (a0)+,current_turn

        ; Byte 1: Our player index
        move.b  (a0)+,my_index

        ; Byte 2: Discard top card
        move.b  (a0)+,discard_top

        ; Byte 3: Current suit
        move.b  (a0)+,current_suit

        ; Byte 4: Draw count (for 2s)
        move.b  (a0)+,draw_count

        ; Byte 5: Hand count
        move.b  (a0)+,d0
        and.w   #$FF,d0
        move.w  d0,hand_count

        ; Bytes 6-25: Hand cards (up to 20)
        lea     hand_cards,a1
        moveq   #19,d1
pgs_hand:
        move.b  (a0)+,(a1)+
        dbf     d1,pgs_hand

        ; Clear selection
        lea     hand_selected,a1
        moveq   #19,d1
pgs_sel:
        clr.b   (a1)+
        dbf     d1,pgs_sel

        ; Reset cursor
        clr.w   hand_cursor
        rts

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
; Entry: D0.B = card code (rank*4 + suit)
; -----------------------------------------------------------------------------
print_card:
        and.w   #$FF,d0
        move.w  d0,-(sp)

        lsr.w   #2,d0
        lea     ranks,a0
        move.b  0(a0,d0.w),d0
        bsr     print_char

        move.w  (sp)+,d0
        and.w   #3,d0
        bsr     print_suit
        rts

; -----------------------------------------------------------------------------
; Print suit
; Entry: D0.B = suit (0-3)
; -----------------------------------------------------------------------------
print_suit:
        and.w   #3,d0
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
        dc.b    "A23456789TJQK"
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
        ds.b    1
draw_count:
        ds.b    1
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
