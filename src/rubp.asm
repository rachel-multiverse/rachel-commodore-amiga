; =============================================================================
; AMIGA RUBP PROTOCOL MODULE
; Rachel Universal Binary Protocol implementation
; =============================================================================

        section code,code

; -----------------------------------------------------------------------------
; Initialize RUBP
; -----------------------------------------------------------------------------
rubp_init:
        clr.b   msg_sequence
        rts

; -----------------------------------------------------------------------------
; Build message header
; Entry: D0.B = message type
; -----------------------------------------------------------------------------
build_header:
        lea     net_buffers,a0

        ; Magic "RACH"
        move.b  #'R',(a0)+
        move.b  #'A',(a0)+
        move.b  #'C',(a0)+
        move.b  #'H',(a0)+

        ; Version
        move.b  #RUBP_VERSION,(a0)+

        ; Message type
        move.b  d0,(a0)+

        ; Sequence number
        move.b  msg_sequence,d1
        move.b  d1,(a0)+
        addq.b  #1,d1
        move.b  d1,msg_sequence

        ; Player ID placeholder
        clr.b   (a0)+

        ; Game ID placeholder (4 bytes)
        clr.l   (a0)+

        ; Reserved (4 bytes)
        clr.l   (a0)+

        rts

; -----------------------------------------------------------------------------
; Clear payload
; -----------------------------------------------------------------------------
clear_payload:
        lea     net_buffers+PAYLOAD_START,a0
        moveq   #PAYLOAD_SIZE-1,d1
cp_loop:
        clr.b   (a0)+
        dbf     d1,cp_loop
        rts

; -----------------------------------------------------------------------------
; Send HELLO message
; -----------------------------------------------------------------------------
send_hello:
        move.b  #MSG_HELLO,d0
        bsr     build_header
        bsr     clear_payload

        ; Copy player name to payload
        lea     player_name,a0
        lea     net_buffers+PAYLOAD_START,a1
        moveq   #15,d1
sh_copy:
        move.b  (a0)+,(a1)+
        dbf     d1,sh_copy

        ; Platform ID at payload+16 (big-endian)
        move.b  #PLATFORM_ID_HI,net_buffers+PAYLOAD_START+16
        move.b  #PLATFORM_ID_LO,net_buffers+PAYLOAD_START+17

        bsr     net_send
        rts

; -----------------------------------------------------------------------------
; Send draw card message
; -----------------------------------------------------------------------------
send_draw:
        move.b  #MSG_DRAW_CARD,d0
        bsr     build_header
        bsr     clear_payload
        bsr     net_send
        rts

; -----------------------------------------------------------------------------
; Send play card message
; Entry: D0.B = nominated suit ($FF if none)
; -----------------------------------------------------------------------------
send_play_card:
        move.b  d0,-(sp)
        move.b  #MSG_PLAY_CARD,d0
        bsr     build_header
        bsr     clear_payload
        move.b  (sp)+,net_buffers+PAYLOAD_START

        ; Copy selected cards
        lea     net_buffers+PAYLOAD_START+1,a1
        lea     hand_cards,a0
        lea     hand_selected,a2
        move.w  hand_count,d1
        subq.w  #1,d1
        bmi.s   spc_done
        moveq   #0,d2
spc_loop:
        tst.b   (a2)+
        beq.s   spc_next
        move.b  (a0),(a1)+
        addq.b  #1,d2
spc_next:
        addq.l  #1,a0
        dbf     d1,spc_loop
spc_done:
        bsr     net_send
        rts

; -----------------------------------------------------------------------------
; Validate received message
; Exit: D0.W = 0 if valid, non-zero if invalid
; -----------------------------------------------------------------------------
rubp_validate:
        lea     net_buffers+64,a0   ; RX buffer

        ; Check magic
        cmp.b   #'R',(a0)+
        bne.s   rv_fail
        cmp.b   #'A',(a0)+
        bne.s   rv_fail
        cmp.b   #'C',(a0)+
        bne.s   rv_fail
        cmp.b   #'H',(a0)+
        bne.s   rv_fail

        clr.w   d0
        rts
rv_fail:
        moveq   #-1,d0
        rts

; -----------------------------------------------------------------------------
; Get message type from received buffer
; Exit: D0.B = message type
; -----------------------------------------------------------------------------
get_message_type:
        move.b  net_buffers+64+5,d0
        rts

; -----------------------------------------------------------------------------
; Data
; -----------------------------------------------------------------------------
        section data,data

player_name:
        dc.b    "AMIGA",0
        ds.b    10                  ; Pad to 16 bytes
        even

        section bss,bss

msg_sequence:
        ds.b    1
        even
