; =============================================================================
; RACHEL - AMIGA SYSTEM EQUATES
; 68000 Assembly for Commodore Amiga
; =============================================================================

; Platform identification
PLATFORM_ID_HI  equ $00
PLATFORM_ID_LO  equ $05             ; canonical RUBP Amiga ID

; Exec library offsets (negative from ExecBase)
_LVOOpenLibrary     equ -552
_LVOCloseLibrary    equ -414
_LVOOpenDevice      equ -444
_LVOCloseDevice     equ -450
_LVODoIO            equ -456
_LVOSendIO          equ -462
_LVOWaitIO          equ -474
_LVOCheckIO         equ -468
_LVOAbortIO         equ -480
_LVOAllocMem        equ -198
_LVOFreeMem         equ -210

; DOS library offsets
_LVOOpen            equ -30
_LVOClose           equ -36
_LVORead            equ -42
_LVOWrite           equ -48
_LVOOutput          equ -60
_LVOInput           equ -54
_LVODelay           equ -198
_LVOWaitForChar     equ -204

; Memory flags
MEMF_PUBLIC         equ $0001
MEMF_CHIP           equ $0002
MEMF_FAST           equ $0004
MEMF_CLEAR          equ $10000

; Serial device commands
CMD_READ            equ 2
CMD_WRITE           equ 3
SDCMD_SETPARAMS     equ 9

; IORequest offsets
io_Message          equ 0
io_Device           equ 20
io_Unit             equ 24
io_Command          equ 28
io_Flags            equ 30
io_Error            equ 31
io_Actual           equ 32
io_Length           equ 36
io_Data             equ 40
io_Baud             equ 44
io_ReadLen          equ 48
io_WriteLen         equ 49
io_StopBits         equ 50
io_SerFlags         equ 51

IOEXTSER_SIZE       equ 82

; Console codes
CSI                 equ $9B           ; ANSI CSI

; Screen dimensions
SCREEN_COLS         equ 80
SCREEN_ROWS         equ 25

; Message types (RUBP v1)
MSG_HELLO           equ $01             ; C->H: connect / slot claim
MSG_WELCOME         equ $02             ; H->C: slot assigned
MSG_GAME_START      equ $03             ; H->C: initial hand (private)
MSG_PLAY_CARD       equ $04             ; C->H: play one or more cards
MSG_DRAW_CARD       equ $05             ; C->H: draw
MSG_CARD_DRAWN      equ $06             ; H->C: cards just drawn (private)
MSG_GAME_STATE      equ $07             ; H->C: public state summary

; RUBP constants
RUBP_VERSION        equ $01
HEADER_SIZE         equ 16
PAYLOAD_SIZE        equ 48
MESSAGE_SIZE        equ 64
PAYLOAD_START       equ 16

; RachelSpec version this client speaks (negotiated via HELLO/WELCOME)
SPEC_VERSION_HI     equ $00
SPEC_VERSION_LO     equ $01

; Connection states
CONN_DISCONNECTED   equ 0
CONN_HANDSHAKE      equ 1
CONN_WAITING        equ 2               ; got WELCOME, waiting for GAME_START
CONN_PLAYING        equ 3

; Key codes
KEY_LEFT            equ 'O'
KEY_RIGHT           equ 'P'
KEY_SELECT          equ ' '
KEY_PLAY            equ 13
KEY_DRAW            equ 'D'
KEY_QUIT            equ 'Q'
