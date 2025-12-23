; =============================================================================
; AMIGA CONNECTION MODULE
; Server connection handling
; =============================================================================

        section code,code

; -----------------------------------------------------------------------------
; Attempt connection to server
; Exit: D0.W = 0 on success, non-zero on failure
; -----------------------------------------------------------------------------
do_connect:
        bsr     display_clear
        move.w  #10,cursor_y
        move.w  #20,cursor_x
        bsr     set_cursor
        lea     msg_connecting,a0
        bsr     print_string

        bsr     net_connect
        rts

; -----------------------------------------------------------------------------
; Data
; -----------------------------------------------------------------------------
        section data,data

msg_connecting:
        dc.b    "Connecting to server...",0
        even
