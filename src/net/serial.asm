; =============================================================================
; AMIGA SERIAL/NETWORK MODULE
; Uses serial.device via DOS library SER: handler
; =============================================================================

        section code,code

; -----------------------------------------------------------------------------
; Initialize serial port
; Opens SER: for reading and writing
; -----------------------------------------------------------------------------
net_init:
        move.l  _DOSBase,a6

        ; Open SER: for read/write (mode 1006 = old file)
        lea     ser_name,a0
        move.l  a0,d1
        move.l  #1006,d2            ; MODE_OLDFILE
        jsr     _LVOOpen(a6)
        move.l  d0,_SerHandle
        clr.b   net_status
        rts

; -----------------------------------------------------------------------------
; Connect to server
; Exit: D0.W = 0 on success, non-zero on failure
; -----------------------------------------------------------------------------
net_connect:
        ; Check if serial opened
        tst.l   _SerHandle
        beq     nc_fail

        ; Send AT+CIPSTART command
        lea     at_cipstart,a0
        bsr     send_at_string

        ; Send IP address
        bsr     send_ip_addr

        ; Send port part
        lea     at_port,a0
        bsr     send_at_string

        ; Wait for OK response
        bsr     wait_response
        rts

nc_fail:
        moveq   #-1,d0
        rts

; -----------------------------------------------------------------------------
; Send AT command string
; Entry: A0 = null-terminated string
; -----------------------------------------------------------------------------
send_at_string:
        movem.l d2-d3/a2,-(sp)
        move.l  a0,a2

        ; Find length
        moveq   #0,d3
sas_len:
        tst.b   (a0)+
        beq.s   sas_write
        addq.l  #1,d3
        bra.s   sas_len

sas_write:
        tst.l   d3
        beq.s   sas_done
        move.l  _DOSBase,a6
        move.l  _SerHandle,d1
        move.l  a2,d2
        jsr     _LVOWrite(a6)
sas_done:
        movem.l (sp)+,d2-d3/a2
        rts

; -----------------------------------------------------------------------------
; Send IP address
; -----------------------------------------------------------------------------
send_ip_addr:
        lea     ip_addr,a2
        moveq   #3,d4
sia_loop:
        move.b  (a2)+,d0
        bsr     send_decimal_byte
        tst.w   d4
        beq.s   sia_done
        move.b  #'.',d0
        bsr     serial_write_byte
        subq.w  #1,d4
        bra.s   sia_loop
sia_done:
        rts

; -----------------------------------------------------------------------------
; Send byte as decimal
; Entry: D0.B = value
; -----------------------------------------------------------------------------
send_decimal_byte:
        and.w   #$FF,d0
        move.w  d0,d5
        move.w  d0,d6

        ; Hundreds
        divu    #100,d0
        tst.w   d0
        beq.s   sdb_skip100
        add.b   #'0',d0
        bsr     serial_write_byte
sdb_skip100:
        ; Tens
        move.w  d5,d0
        divu    #10,d0
        and.w   #$FF,d0
        tst.w   d0
        bne.s   sdb_do10
        move.w  d6,d0
        cmp.w   #100,d0
        bcs.s   sdb_skip10
sdb_do10:
        move.w  d5,d0
        divu    #10,d0
        and.w   #$FF,d0
        add.b   #'0',d0
        bsr     serial_write_byte
sdb_skip10:
        ; Ones
        move.w  d5,d0
        divu    #10,d0
        swap    d0
        add.b   #'0',d0
        bsr     serial_write_byte
        rts

; -----------------------------------------------------------------------------
; Write single byte to serial
; Entry: D0.B = byte
; -----------------------------------------------------------------------------
serial_write_byte:
        move.b  d0,ser_byte_buf
        move.l  _DOSBase,a6
        move.l  _SerHandle,d1
        lea     ser_byte_buf,a0
        move.l  a0,d2
        moveq   #1,d3
        jsr     _LVOWrite(a6)
        rts

; -----------------------------------------------------------------------------
; Wait for OK response
; Exit: D0.W = 0 on success, non-zero on timeout
; -----------------------------------------------------------------------------
wait_response:
        move.l  #100000,d4          ; Timeout counter
wr_loop:
        bsr     serial_read_byte
        tst.w   d0
        bmi.s   wr_timeout
        cmp.b   #'O',d0
        bne.s   wr_cont
        bsr     serial_read_byte
        tst.w   d0
        bmi.s   wr_cont
        cmp.b   #'K',d0
        bne.s   wr_cont
        clr.w   d0
        rts
wr_cont:
        subq.l  #1,d4
        bne.s   wr_loop
wr_timeout:
        moveq   #-1,d0
        rts

; -----------------------------------------------------------------------------
; Read byte from serial (with timeout)
; Exit: D0.B = byte read, D0.W < 0 if no data
; -----------------------------------------------------------------------------
serial_read_byte:
        move.l  _DOSBase,a6

        ; Check if data available
        move.l  _SerHandle,d1
        moveq   #1,d2               ; 1 tick timeout
        jsr     _LVOWaitForChar(a6)
        tst.l   d0
        beq.s   srb_none

        ; Read byte
        move.l  _SerHandle,d1
        lea     ser_byte_buf,a0
        move.l  a0,d2
        moveq   #1,d3
        jsr     _LVORead(a6)
        move.b  ser_byte_buf,d0
        and.w   #$FF,d0
        rts
srb_none:
        moveq   #-1,d0
        rts

; -----------------------------------------------------------------------------
; Send message buffer (64 bytes)
; -----------------------------------------------------------------------------
net_send:
        ; Send AT+CIPSEND=64
        lea     at_cipsend,a0
        bsr     send_at_string

        ; Brief delay
        move.l  _DOSBase,a6
        moveq   #5,d1
        jsr     _LVODelay(a6)

        ; Send 64 bytes
        move.l  _SerHandle,d1
        lea     net_buffers,a0
        move.l  a0,d2
        moveq   #64,d3
        jsr     _LVOWrite(a6)
        rts

; -----------------------------------------------------------------------------
; Receive message (64 bytes)
; Exit: D0.W = 0 if complete message, non-zero otherwise
; -----------------------------------------------------------------------------
net_recv:
        lea     net_buffers+64,a2   ; RX buffer
        moveq   #63,d4
        clr.w   d5                  ; Bytes received

nr_loop:
        bsr     serial_read_byte
        tst.w   d0
        bmi.s   nr_partial
        move.b  d0,(a2)+
        addq.w  #1,d5
        dbf     d4,nr_loop

        ; Got 64 bytes
        clr.w   d0
        rts

nr_partial:
        tst.w   d5
        beq.s   nr_none
        moveq   #1,d0
        rts
nr_none:
        moveq   #-1,d0
        rts

; -----------------------------------------------------------------------------
; Close connection
; -----------------------------------------------------------------------------
net_close:
        lea     at_cipclose,a0
        bsr     send_at_string

        ; Close SER: handle
        tst.l   _SerHandle
        beq.s   nc_noclose
        move.l  _DOSBase,a6
        move.l  _SerHandle,d1
        jsr     _LVOClose(a6)
        clr.l   _SerHandle
nc_noclose:
        rts

; -----------------------------------------------------------------------------
; Data
; -----------------------------------------------------------------------------
        section data,data

ser_name:
        dc.b    "SER:",0
at_cipstart:
        dc.b    "AT+CIPSTART=",34,"TCP",34,",",34,0
at_port:
        dc.b    34,",8765",13,0
at_cipsend:
        dc.b    "AT+CIPSEND=64",13,0
at_cipclose:
        dc.b    "AT+CIPCLOSE",13,0
        even

        section bss,bss

_SerHandle:
        ds.l    1
net_status:
        ds.b    1
ser_byte_buf:
        ds.b    4
        even
