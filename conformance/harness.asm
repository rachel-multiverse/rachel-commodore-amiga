; =============================================================================
; RUBP CODEC CONFORMANCE HARNESS (Amiga / 68000)
; =============================================================================
; Drives the REAL client codec from ../src/rubp.asm with the golden fixture
; values and leaves the results in a fixed RAM capture region. Built as a normal
; AmigaDOS executable and run from a bootable disk's startup-sequence: once it
; runs it writes every test result, sets a done marker, and busy-loops so the
; capture persists for memory_read. The codec uses normal (relocated) BSS; only
; this harness's capture copy uses absolute addresses.
;
;   Encoders — build HELLO / PLAY_CARD / DRAW_CARD with the fixture field
;     values and copy each 64-byte TX buffer out to a capture slot.
;   Decoders — load the golden WELCOME / GAME_STATE vectors into the RX buffer,
;     run the parsers, and capture what they extract.
;
; Capture region (absolute chip RAM, well clear of the booted DOS exe):
;   $60000  HELLO encoder output      (64)
;   $60040  PLAY_CARD encoder output  (64)
;   $60080  DRAW_CARD encoder output  (64)
;   $600C0  WELCOME decode  : playerID lo/hi, gameID lo/hi, playerCount, connState
;   $600D0  GAME_STATE decode: currentTurn, direction, topCard, nominatedSuit,
;           pendingDraws, deckCount, playerCounts[8], gameOver, winnerIndex,
;           observedHash[8], hashValid
;   $600FF  done marker = $AA once every test has run

        include "equates.asm"

CAP_HELLO   equ $60000
CAP_PLAY    equ $60040
CAP_DRAW    equ $60080
CAP_WELCOME equ $600C0
CAP_GS      equ $600D0
CAP_DONE    equ $600FF

        section code,code

_start:
        bsr     test_hello
        bsr     test_play
        bsr     test_draw
        bsr     test_welcome
        bsr     test_game_state
        move.b  #$AA,CAP_DONE
hloop:
        bra.s   hloop

; -----------------------------------------------------------------------------
; HELLO: name AMIGA, seq 0x0021, playerID 0xFFFF, gameID 0x0042.
; -----------------------------------------------------------------------------
test_hello:
        move.w  #$0021,msg_sequence
        move.w  #$FFFF,player_id
        move.w  #$0042,game_id
        bsr     send_hello
        lea     net_buffers,a0
        move.l  #CAP_HELLO,a1
        bsr     copy64
        rts

; -----------------------------------------------------------------------------
; PLAY_CARD: one card A-hearts (0x0E) selected, nominated suit clubs (0x02),
; seq 0x0022, playerID 0x0001, gameID 0x0042, observed hash = the play vector's.
; -----------------------------------------------------------------------------
test_play:
        move.w  #$0022,msg_sequence
        move.w  #$0001,player_id
        move.w  #$0042,game_id
        move.b  #$0E,hand_cards         ; MY hand[0] = A-hearts
        move.w  #1,hand_count
        move.b  #1,hand_selected        ; card 0 selected
        lea     hash_play,a0
        bsr     set_obs_hash
        move.b  #$02,d0                 ; nominated suit = clubs
        bsr     send_play_card
        lea     net_buffers,a0
        move.l  #CAP_PLAY,a1
        bsr     copy64
        rts

; -----------------------------------------------------------------------------
; DRAW_CARD: reason 0, seq 0x0023, playerID 0x0001, gameID 0x0042,
; observed hash = the draw vector's.
; -----------------------------------------------------------------------------
test_draw:
        move.w  #$0023,msg_sequence
        move.w  #$0001,player_id
        move.w  #$0042,game_id
        lea     hash_draw,a0
        bsr     set_obs_hash
        moveq   #0,d0                  ; reason = cannot play
        bsr     send_draw
        lea     net_buffers,a0
        move.l  #CAP_DRAW,a1
        bsr     copy64
        rts

; -----------------------------------------------------------------------------
; WELCOME: parse the golden vector, capture what it extracts.
; -----------------------------------------------------------------------------
test_welcome:
        lea     welcome_msg,a0
        bsr     load_rx
        bsr     parse_welcome
        move.b  player_id+1,CAP_WELCOME+0   ; playerID low
        move.b  player_id,CAP_WELCOME+1     ; playerID high
        move.b  game_id+1,CAP_WELCOME+2     ; gameID low
        move.b  game_id,CAP_WELCOME+3       ; gameID high
        move.b  player_count,CAP_WELCOME+4
        move.b  conn_state,CAP_WELCOME+5
        rts

; -----------------------------------------------------------------------------
; GAME_STATE: clear the hash state first so we prove the parser sets it, then
; parse the golden vector and capture everything it extracts.
; -----------------------------------------------------------------------------
test_game_state:
        clr.b   hash_valid
        lea     observed_hash,a0
        moveq   #7,d1
tgs_clr:
        clr.b   (a0)+
        dbf     d1,tgs_clr

        lea     game_state_msg,a0
        bsr     load_rx
        bsr     process_game_state

        move.b  current_turn,CAP_GS+0
        move.b  direction,CAP_GS+1
        move.b  discard_top,CAP_GS+2
        move.b  current_suit,CAP_GS+3
        move.b  draw_count,CAP_GS+4
        move.b  deck_count,CAP_GS+5
        lea     player_counts,a0
        lea     CAP_GS+6,a1
        moveq   #7,d1
tgs_pc:
        move.b  (a0)+,(a1)+
        dbf     d1,tgs_pc               ; CAP_GS+6 .. +13
        move.b  is_game_over,CAP_GS+14
        move.b  winner_index,CAP_GS+15
        lea     observed_hash,a0
        lea     CAP_GS+16,a1
        moveq   #7,d1
tgs_h:
        move.b  (a0)+,(a1)+
        dbf     d1,tgs_h                ; CAP_GS+16 .. +23
        move.b  hash_valid,CAP_GS+24
        rts

; -----------------------------------------------------------------------------
; Helpers.
; -----------------------------------------------------------------------------
; Copy 8 bytes at A0 into observed_hash and mark it valid.
set_obs_hash:
        lea     observed_hash,a1
        moveq   #7,d1
soh_loop:
        move.b  (a0)+,(a1)+
        dbf     d1,soh_loop
        move.b  #1,hash_valid
        rts

; Copy 64 bytes from A0 into the RX buffer.
load_rx:
        lea     net_buffers+64,a1
        move.w  #63,d1
lrx_loop:
        move.b  (a0)+,(a1)+
        dbf     d1,lrx_loop
        rts

; Copy 64 bytes from A0 to A1.
copy64:
        move.w  #63,d1
c64_loop:
        move.b  (a0)+,(a1)+
        dbf     d1,c64_loop
        rts

; Serial stubs — the codec references these; we want no real I/O.
net_send:
        rts
net_recv:
        rts

; The real client codec under test.
        include "rubp.asm"

; -----------------------------------------------------------------------------
; Data
; -----------------------------------------------------------------------------
        section data,data
hash_play:
        dc.b    $11,$22,$33,$44,$55,$66,$77,$88
hash_draw:
        dc.b    $88,$77,$66,$55,$44,$33,$22,$11
        even
        include "build/vectors.inc"     ; welcome_msg, game_state_msg

; -----------------------------------------------------------------------------
; Codec working storage the harness owns (rubp.asm supplies msg_sequence,
; player_id, game_id, observed_hash, hash_valid; the rest the client puts in
; main.asm / game.asm).
; -----------------------------------------------------------------------------
        section bss,bss
net_buffers:    ds.b    128
current_turn:   ds.b    1
my_index:       ds.b    1
discard_top:    ds.b    1
current_suit:   ds.b    1
draw_count:     ds.b    1
direction:      ds.b    1
pending_skips:  ds.b    1
deck_count:     ds.b    1
is_game_over:   ds.b    1
winner_index:   ds.b    1
player_count:   ds.b    1
conn_state:     ds.b    1
        even
player_counts:  ds.b    8
        even
hand_count:     ds.w    1
hand_cursor:    ds.w    1
hand_cards:     ds.b    20
hand_selected:  ds.b    20
        even
        end
