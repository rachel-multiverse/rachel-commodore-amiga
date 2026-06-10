; =============================================================================
; AMIGA RUBP PROTOCOL MODULE (68000)
; =============================================================================
; RUBP v1 codec. Builds 64-byte messages into net_buffers (TX @0, RX @64) and
; parses host messages back out. The 68000 is big-endian, so the multi-byte
; header and payload fields store straight to the wire with no byte-swapping.

        section code,code

; -----------------------------------------------------------------------------
; rubp_init — reset the sequence counter.
; -----------------------------------------------------------------------------
rubp_init:
        clr.w   msg_sequence
        rts

; -----------------------------------------------------------------------------
; build_header — write the 16-byte RUBP v1 header into the TX buffer.
; Entry: D0.B = message type. Sequence is written then post-incremented.
; -----------------------------------------------------------------------------
build_header:
        lea     net_buffers,a0
        move.b  #'R',(a0)+
        move.b  #'A',(a0)+
        move.b  #'C',(a0)+
        move.b  #'H',(a0)+
        move.b  #RUBP_VERSION,(a0)+     ; version @4
        move.b  d0,(a0)+               ; type @5
        move.w  msg_sequence,(a0)+     ; sequence @6-7 (big-endian)
        addq.w  #1,msg_sequence
        move.w  player_id,(a0)+        ; playerID @8-9 (big-endian)
        move.w  game_id,(a0)+          ; gameID @10-11 (big-endian)
        clr.l   (a0)+                  ; timestamp @12-15 = 0
        rts

; -----------------------------------------------------------------------------
; clear_payload — zero the 48-byte payload of the TX buffer.
; -----------------------------------------------------------------------------
clear_payload:
        lea     net_buffers+PAYLOAD_START,a0
        moveq   #PAYLOAD_SIZE-1,d1
cp_loop:
        clr.b   (a0)+
        dbf     d1,cp_loop
        rts

; -----------------------------------------------------------------------------
; write_obs_hash — write the Flags byte + ObservedStateHash into the payload.
; Entry: A1 -> the Flags byte in the TX payload; the 8-byte hash follows.
; If no state hash has been captured the (cleared) bytes stay zero.
; -----------------------------------------------------------------------------
write_obs_hash:
        tst.b   hash_valid
        beq.s   woh_done
        move.b  #$01,(a1)+            ; Flags bit0 = ObservedStateHash present
        lea     observed_hash,a0
        moveq   #7,d1
woh_loop:
        move.b  (a0)+,(a1)+
        dbf     d1,woh_loop
woh_done:
        rts

; -----------------------------------------------------------------------------
; send_hello — HELLO (0x01): player name, platform ID, spec version.
; reconnectToken is left zero (the vintage fleet does not reclaim slots).
; -----------------------------------------------------------------------------
send_hello:
        move.b  #MSG_HELLO,d0
        bsr     build_header
        bsr     clear_payload

        lea     player_name,a0       ; name @0-15 (fixed 16 bytes)
        lea     net_buffers+PAYLOAD_START,a1
        moveq   #15,d1
sh_copy:
        move.b  (a0)+,(a1)+
        dbf     d1,sh_copy

        move.b  #PLATFORM_ID_HI,net_buffers+PAYLOAD_START+16   ; platformID @16-17
        move.b  #PLATFORM_ID_LO,net_buffers+PAYLOAD_START+17
        move.b  #SPEC_VERSION_HI,net_buffers+PAYLOAD_START+18  ; specVersion @18-19
        move.b  #SPEC_VERSION_LO,net_buffers+PAYLOAD_START+19

        bsr     net_send
        rts

; -----------------------------------------------------------------------------
; send_play_card — PLAY_CARD (0x04). Emits every selected card, the nominated
; suit, spec version, and the observed state hash. Payload: CardCount@0,
; Cards@1.., NominatedSuit@33, SpecVersion@34-35, Flags@36, hash@37-44.
; Entry: D0.B = nominated suit (0xFF if none).
; -----------------------------------------------------------------------------
send_play_card:
        move.b  d0,-(sp)             ; save nominated suit
        move.b  #MSG_PLAY_CARD,d0
        bsr     build_header
        bsr     clear_payload

        lea     net_buffers+PAYLOAD_START+1,a1   ; cards write pointer
        lea     hand_cards,a0
        lea     hand_selected,a2
        move.w  hand_count,d1
        moveq   #0,d2                ; cards written
        subq.w  #1,d1
        bmi.s   spc_done
spc_loop:
        tst.b   (a2)+
        beq.s   spc_next
        move.b  (a0),(a1)+
        addq.b  #1,d2
spc_next:
        addq.l  #1,a0
        dbf     d1,spc_loop
spc_done:
        move.b  d2,net_buffers+PAYLOAD_START         ; CardCount @0
        move.b  (sp)+,net_buffers+PAYLOAD_START+33    ; NominatedSuit @33
        move.b  #SPEC_VERSION_HI,net_buffers+PAYLOAD_START+34  ; SpecVersion @34-35
        move.b  #SPEC_VERSION_LO,net_buffers+PAYLOAD_START+35
        lea     net_buffers+PAYLOAD_START+36,a1       ; Flags @36 + hash @37-44
        bsr     write_obs_hash

        bsr     net_send
        rts

; -----------------------------------------------------------------------------
; send_draw — DRAW_CARD (0x05). Payload: Reason@0, Count@1, SpecVersion@2-3,
; Flags@4, ObservedStateHash@5-12. Entry: D0.B = reason (0=cannot play).
; -----------------------------------------------------------------------------
send_draw:
        move.b  d0,-(sp)             ; save reason
        move.b  #MSG_DRAW_CARD,d0
        bsr     build_header
        bsr     clear_payload
        move.b  (sp)+,net_buffers+PAYLOAD_START        ; Reason @0
        move.b  #1,net_buffers+PAYLOAD_START+1         ; Count @1
        move.b  #SPEC_VERSION_HI,net_buffers+PAYLOAD_START+2   ; SpecVersion @2-3
        move.b  #SPEC_VERSION_LO,net_buffers+PAYLOAD_START+3
        lea     net_buffers+PAYLOAD_START+4,a1         ; Flags @4 + hash @5-12
        bsr     write_obs_hash

        bsr     net_send
        rts

; -----------------------------------------------------------------------------
; rubp_validate — D0.W = 0 if the RX buffer carries the RACH magic, else -1.
; -----------------------------------------------------------------------------
rubp_validate:
        lea     net_buffers+64,a0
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
; get_message_type — D0.B = the RX message type byte (@5).
; -----------------------------------------------------------------------------
get_message_type:
        move.b  net_buffers+64+5,d0
        rts

; -----------------------------------------------------------------------------
; parse_welcome — WELCOME (0x02). Stores assignedPlayerID / gameID, the player
; count, our seat index, and advances to the WAITING connection state.
; Payload: AssignedPlayerID@0 (BE), GameID@2 (BE), PlayerCount@4, GameState@5.
; -----------------------------------------------------------------------------
parse_welcome:
        lea     net_buffers+64+PAYLOAD_START,a0
        move.w  (a0)+,player_id       ; AssignedPlayerID @0-1 (BE)
        move.w  (a0)+,game_id         ; GameID @2-3 (BE)
        move.b  (a0)+,player_count    ; PlayerCount @4
        move.b  player_id+1,my_index  ; our seat = low byte of playerID
        move.b  #CONN_WAITING,conn_state
        rts

; -----------------------------------------------------------------------------
; process_game_state — GAME_STATE (0x07), the public state summary. Captures
; the fields the UI needs and, when Flags bit0 is set, latches the 8-byte state
; hash into observed_hash so the next PLAY/DRAW echoes it. GAME_STATE carries no
; hand; cards arrive via GAME_START / CARD_DRAWN (parse_cards).
; -----------------------------------------------------------------------------
process_game_state:
        lea     net_buffers+64+PAYLOAD_START,a0
        move.b  (a0)+,current_turn   ; CurrentPlayer @0
        move.b  (a0)+,direction      ; Direction @1
        move.b  (a0)+,discard_top    ; TopCard @2
        move.b  (a0)+,current_suit   ; NominatedSuit @3
        move.b  (a0)+,draw_count     ; PendingDraws @4
        move.b  (a0)+,pending_skips  ; PendingSkips @5
        move.b  (a0)+,deck_count     ; DeckCount @6
        lea     player_counts,a1     ; PlayerCardCounts @7-14
        moveq   #7,d1
pgs_pc:
        move.b  (a0)+,(a1)+
        dbf     d1,pgs_pc
        move.b  (a0)+,is_game_over   ; IsGameOver @15
        move.b  (a0)+,winner_index   ; WinnerIndex @16

        lea     6(a0),a0             ; advance @17 -> Flags @23
        move.b  (a0)+,d0
        and.b   #$01,d0
        beq.s   pgs_nohash
        lea     observed_hash,a1     ; StateHash @24-31
        moveq   #7,d1
pgs_hash:
        move.b  (a0)+,(a1)+
        dbf     d1,pgs_hash
        move.b  #1,hash_valid
pgs_nohash:
        rts

; -----------------------------------------------------------------------------
; parse_cards — GAME_START (0x03) / CARD_DRAWN (0x06): the private hand.
; D0.B = 0 replaces the hand (GAME_START); non-zero appends (CARD_DRAWN). The
; hand is clamped to its 20-card capacity. Payload: CardCount@0, Cards@1.. .
; -----------------------------------------------------------------------------
parse_cards:
        lea     net_buffers+64+PAYLOAD_START,a0
        tst.b   d0
        bne.s   pc_append
        clr.w   hand_count           ; replace: fresh hand, clear UI state
        clr.w   hand_cursor
        lea     hand_selected,a1
        moveq   #19,d1
pc_clr:
        clr.b   (a1)+
        dbf     d1,pc_clr
pc_append:
        move.b  (a0)+,d2             ; cards in this message
        and.w   #$FF,d2
        lea     hand_cards,a1
        move.w  hand_count,d3
        add.w   d3,a1                ; dest = hand_cards + hand_count
        tst.w   d2
        beq.s   pc_done
        subq.w  #1,d2
pc_loop:
        move.w  hand_count,d3
        cmp.w   #20,d3               ; stop at hand capacity
        bge.s   pc_done
        move.b  (a0)+,(a1)+
        addq.w  #1,hand_count
        dbf     d2,pc_loop
pc_done:
        rts

; -----------------------------------------------------------------------------
; Data
; -----------------------------------------------------------------------------
        section data,data

player_name:
        dc.b    "AMIGA",0           ; the client's own name (host treats as user data)
        ds.b    10                  ; pad to 16 bytes
        even

; -----------------------------------------------------------------------------
; Codec working storage (referenced by both the client and the conformance
; harness via this include; the other game-state variables live in game.asm).
; -----------------------------------------------------------------------------
        section bss,bss

msg_sequence:
        ds.w    1                   ; 16-bit sequence counter
player_id:
        ds.w    1                   ; assigned by WELCOME (big-endian word)
game_id:
        ds.w    1                   ; assigned by WELCOME
observed_hash:
        ds.b    8                   ; last GAME_STATE hash, echoed in PLAY/DRAW
hash_valid:
        ds.b    1                   ; 1 once a state hash is captured
        even
