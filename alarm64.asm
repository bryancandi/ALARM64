;====================================================================================
; ALARM64.ASM - x86-64 Interactive Command-line Alarm Clock Utility
;
; Assemble and link:
; ml64.exe /c alarm64.asm
; rc.exe alarm64.rc
; link.exe alarm64.obj alarm64.res /SUBSYSTEM:console /ENTRY:start /OUT:ALARM64.exe
;
; Copyright (c) 2026 by Bryan C.
; Licensed under the Apache License, Version 2.0
;====================================================================================

INCLUDELIB kernel32.lib                     ; Link the Windows kernel library
INCLUDELIB user32.lib                       ; Link the Windows user interface library

;----------------------------------------------------------------------------
; Win32 function prototypes with arguments.
; x64 args in: RCX, RDX, R8, R9, stack
;----------------------------------------------------------------------------

; --- Process & System ---
ExitProcess         PROTO uExitCode:DWORD
Sleep               PROTO dwMilliseconds:DWORD
SetThreadExecutionState PROTO esFlags:DWORD

; --- Time & Date ---
GetLocalTime        PROTO lpSystemTime:PTR SYSTEMTIME

; --- Console & File I/O ---
GetStdHandle        PROTO nStdHandle:DWORD
GetFileType         PROTO hFile:QWORD
ReadFile            PROTO hFile:QWORD, lpBuffer:PTR, nNumberOfBytesToRead:DWORD, lpNumberOfBytesRead:PTR, lpOverlapped:PTR
WriteFile           PROTO hFile:QWORD, lpBuffer:PTR, nNumberOfBytesToWrite:DWORD, lpNumberOfBytesWritten:PTR, lpOverlapped:PTR
ReadConsoleInputW   PROTO hConsoleInput:QWORD, lpBuffer:PTR INPUT_RECORD, nLength:DWORD, lpNumberOfEventsRead:PTR
GetNumberOfConsoleInputEvents PROTO hConsoleInput:QWORD, lpcNumberOfEvents:PTR
GetConsoleScreenBufferInfo PROTO hConsoleOutput:QWORD
SetConsoleCursorPosition PROTO hConsoleOutput:QWORD, dwCursorPosition:DWORD

; --- Device ---
Beep                PROTO dwFreq:DWORD, dwDuration:DWORD
mouse_event         PROTO dwFlags:DWORD, dwDx:DWORD, dwDy:DWORD, dwData:DWORD, dwExtraInfo:QWORD

;----------------------------------------------------------------------------
; Constants
;----------------------------------------------------------------------------

ALARM_CYCLES        EQU 400                 ; Number of alarm cycles (400 = 10 minutes)
BEEP_FREQUENCY      EQU 700                 ; dwFreq (Hz)
BEEP_DURATION       EQU 1000                ; dwDuration (ms)
STD_INPUT_HANDLE    EQU -10
STD_OUTPUT_HANDLE   EQU -11
FILE_TYPE_DISK      EQU 0001h               ; The specified file is a disk file
FILE_TYPE_PIPE      EQU 0003h               ; The specified file is a socket, a named pipe, or an anonymous pipe
FILE_TYPE_UNKNOWN   EQU 0000h               ; Either the type of the specified file is unknown, or the function failed
KEY_EVENT           EQU 0001h               ; KEY_EVENT_RECORD structure
KEY_DOWN            EQU 1h                  ; KEY_DOWN TRUE
VK_ESCAPE           EQU 1Bh                 ; ESC virtual key code
MOUSEEVENTF_MOVE    EQU 0001h               ; Synthesize mouse movement
ES_CONTINUOUS       EQU 80000000h           ; SetThreadExecutionState function execution requirement parameters
ES_DISPLAY_REQUIRED EQU 00000002h
ES_SYSTEM_REQUIRED  EQU 00000001h
MaxSize             EQU 64

;----------------------------------------------------------------------------
; Macros
;----------------------------------------------------------------------------

; WriteFile macro for static buffers.
mWriteFile  MACRO   buffer:REQ, no_err_check
    mov     rcx, [stdout]                   ; Arg 1 = hFile (value)
    lea     rdx, buffer                     ; Arg 2 = lpBuffer (pointer)
    mov     r8, SIZEOF buffer               ; Arg 3 = nNumberOfBytesToWrite (value)
    lea     r9, nbwr                        ; Arg 4 = lpNumberOfBytesWritten (pointer)
    mov     QWORD PTR [rsp+32], 0           ; Arg 5 = lpOverlapped (NULL pointer on stack)
    call    WriteFile
IFB <no_err_check>                          ; Skip error check if second parameter exists
    test    eax, eax                        ; Non-zero = success; zero = failure
    jz      write_failure
ENDIF
ENDM

; Handle console input events and check for exit key press.
mReadExitKey MACRO
    LOCAL   event_loop, continue
event_loop:
    ; Was an input event detected?
    mov     rcx, [stdin]                    ; Handle to console input buffer
    lea     rdx, eventsRead                 ; Pointer to a variable that receives the number of input records read
    call    GetNumberOfConsoleInputEvents
    test    rax, rax                        ; Non-zero = success; zero = failure
    jz      continue                        ; API failed, disregard and keep running the alarm
    cmp     eventsRead, 0                   ; Any events read?
    je      continue                        ; No, continue

    ; If this code is reached, an input event was detected; process it.
    mov     rcx, [stdin]                    ; Handle to console input buffer
    lea     rdx, irInBuf                    ; Pointer to array of INPUT_RECORD structures that receives the input buffer data
    mov     r8, 1                           ; Size of the array pointed to by the lpBuffer parameter, in array elements
    lea     r9, eventsRead                  ; Pointer to a variable that receives the number of input records read
    call    ReadConsoleInputW               ; Call to populate struct with key events
    test    rax, rax                        ; Non-zero = success; zero = failure
    jz      continue                        ; API failed, disregard and keep running the alarm

    cmp     irInBuf.EventType, KEY_EVENT    ; Was the event a KEY_EVENT?
    jne     event_loop                      ; No, go back and check again
    cmp     irInBuf.KeyEvent.bKeyDown, KEY_DOWN ; Was the event a KEY_DOWN?
    jne     event_loop                      ; No, go back and check again
    cmp     irInBuf.KeyEvent.wVirtualKeyCode, VK_ESCAPE ; ESC key pressed?
    je      exit_esc                        ; Yes, exit
    jmp     event_loop                      ; No, key was not ESC, go back and check again
continue:
ENDM

;----------------------------------------------------------------------------
; Structures
;----------------------------------------------------------------------------

; Key Event Record and Input Record structure populated by ReadConsoleInput.
KEY_EVENT_RECORD STRUCT
    bKeyDown          DWORD ?
    wRepeatCount      WORD  ?
    wVirtualKeyCode   WORD  ?
    wVirtualScanCode  WORD  ?

    UNION
        UnicodeChar   WORD  ?
        AsciiChar     BYTE  ?
    ENDS

    dwControlKeyState DWORD ?
KEY_EVENT_RECORD ENDS

INPUT_RECORD STRUCT
    EventType       WORD ?
    Reserved        WORD ?

    UNION
        KeyEvent    KEY_EVENT_RECORD <>
    ENDS
INPUT_RECORD ENDS

; System Time structure populated by GetLocalTime.
SYSTEMTIME STRUCT
    wYear           WORD ?
    wMonth          WORD ?
    wDayOfWeek      WORD ?
    wDay            WORD ?
    wHour           WORD ?
    wMinute         WORD ?
    wSecond         WORD ?
    wMilliseconds   WORD ?
SYSTEMTIME ENDS

; Structures populated by GetConsoleScreenBufferInfo.
COORD STRUCT
    X WORD ?
    Y WORD ?
COORD ENDS

SMALL_RECT STRUCT
    Left    WORD ?
    Top     WORD ?
    Right   WORD ?
    Bottom  WORD ?
SMALL_RECT ENDS

CONSOLE_SCREEN_BUFFER_INFO STRUCT
    dwSize              COORD <>
    dwCursorPosition    COORD <>
    wAttributes         WORD ?
    srWindow            SMALL_RECT <>
    dwMaximumWindowSize COORD <>
CONSOLE_SCREEN_BUFFER_INFO ENDS

;----------------------------------------------------------------------------
; Data Segments
;----------------------------------------------------------------------------

        .DATA?
irInBuf     INPUT_RECORD <>                 ; Instance of INPUT_RECORD with default initialization
SysTime     SYSTEMTIME <>                   ; Instance of SYSTEMTIME with default initialization
csbi        CONSOLE_SCREEN_BUFFER_INFO <>   ; Instance of CONSOLE_SCREEN_BUFFER_INFO with default initialization
buffer      BYTE    MaxSize DUP (?)
fmtbuf      BYTE    MaxSize DUP (?)
str_local   BYTE    MaxSize DUP (?)
stdin       QWORD   ?
stdout      QWORD   ?
nbrd        DWORD   ?                       ; Number of bytes read
nbwr        DWORD   ?                       ; Number of bytes written
eventsRead  DWORD   ?                       ; Number of input events read
pos_input   DWORD   ?                       ; Time input screen buffer coords
pos_alarm   DWORD   ?                       ; Alarm set time screen buffer coords
pos_local   DWORD   ?                       ; Local time screen buffer coords
pos_status  DWORD   ?                       ; Status line screen buffer coords
pos_base    DWORD   ?
num_wspace  DWORD   ?
num_digits  DWORD   ?
alarm_time  DWORD   ?

        .CONST
header      BYTE    0Dh, 0Ah, "ALARM64 v1.2"
separator   BYTE    0Dh, 0Ah, "----------------------------------------"
prompt      BYTE    0Dh, 0Ah, "Enter alarm target time (HH:MM): "
waiting     BYTE    0Dh, 0Ah, "Waiting for user input...            ", 0Dh, 0Ah
error       BYTE    0Dh, 0Ah, "Invalid time. Please use 24h 'HH:MM'.", 0Dh, 0Ah
quit        BYTE    0Dh, 0Ah, "Press ESC to cancel the alarm.       ", 0Dh, 0Ah
lbl_alarm   BYTE    0Dh, 0Ah, "Alarm set for: "
lbl_local   BYTE    0Dh, 0Ah, "Current time:  "
lbl_status  BYTE    0Dh, 0Ah, "Status: "
err_handle  BYTE    0Dh, 0Ah, "ALARM64: GetStdHandle system call failure.", 0Dh, 0Ah
err_csbi    BYTE    0Dh, 0Ah, "ALARM64: Error retrieving console screen buffer info.", 0Dh, 0Ah
err_state   BYTE    0Dh, 0Ah, "ALARM64: Unable to keep the system awake for the alarm timer.", 0Dh, 0Ah
err_cursor  BYTE    0Dh, 0Ah, "ALARM64: Failed to set cursor position.", 0Dh, 0Ah
err_type    BYTE    0Dh, 0Ah, "ALARM64: GetFileType system call failure.", 0Dh, 0Ah
err_disk    BYTE    0Dh, 0Ah, "ALARM64: File input redirection is not supported.", 0Dh, 0Ah
err_pipe    BYTE    0Dh, 0Ah, "ALARM64: Piped input is not supported.", 0Dh, 0Ah
err_read    BYTE    0Dh, 0Ah, "ALARM64: ReadFile system call failure.", 0Dh, 0Ah
err_write   BYTE    0Dh, 0Ah, "ALARM64: WriteFile system call failure.", 0Dh, 0Ah
err_beep    BYTE    0Dh, 0Ah, "ALARM64: Beep system call failure.", 0Dh, 0Ah
stat_ready  BYTE    "Ready          "
stat_wake   BYTE    "Alarm Ringing  "
stat_set    BYTE    "Alarm Set      "
stat_done   BYTE    "Alarm Completed"
stat_esc    BYTE    "Alarm Cancelled"
blank       BYTE    "                                               "
dbl_space   BYTE    0Dh, 0Ah, 0Ah
crlf        BYTE    0Dh, 0Ah

;----------------------------------------------------------------------------
; Code Segment
;----------------------------------------------------------------------------

        .CODE
start   PROC    USES rbx rsi rdi r12
        ; Program entry procedure uses 4 non-volatile registers. The USES directive pushes them on the stack.
        ; Since 4 pushes x 8 bytes = 32 bytes (a multiple of 16), stack alignment remains unchanged.
        ; We will reserve 32 bytes for "shadow space" and an additional 8 bytes for alignment.
        ; Process entry begins with RSP misaligned by 8 bytes per the Windows x64 ABI because
        ; CALL pushes an 8-byte return address onto the stack.
        sub     rsp, 40                     ; Reserve shadow space on stack (32 bytes + 8 to align)

        mov     rcx, STD_INPUT_HANDLE       ; nStdHandle
        call    GetStdHandle
        cmp     eax, -1                     ; Check for failure code (-1)
        je      get_handle_failure
        mov     [stdin], rax                ; Store handle for use with ReadFile

        mov     rcx, STD_OUTPUT_HANDLE      ; nStdHandle
        call    GetStdHandle
        cmp     eax, -1                     ; Check for failure code (-1)
        je      get_handle_failure
        mov     [stdout], rax               ; Store handle for use with WriteFile

        ; Write header and separator.
        mWriteFile  header
        mWriteFile  separator

        ; Check for redirected input before continuing.
        mov     rcx, [stdin]                ; hFile = stdin
        call    GetFileType                 ; Retrieve the file type of the specified file
        cmp     eax, FILE_TYPE_UNKNOWN
        je      get_input_type_failure
        cmp     eax, FILE_TYPE_DISK
        je      input_type_disk_failure
        cmp     eax, FILE_TYPE_PIPE
        je      input_type_pipe_failure

        ; Write input prompt and save cursor position to return later.
        mWriteFile  prompt                  ; Enter alarm target time (HH:MM):
        mWriteFile  crlf
        mWriteFile  waiting                 ; Waiting for user input...
        mWriteFile  lbl_alarm               ; Alarm set time:
        mWriteFile  lbl_local               ; Current time:
        mWriteFile  crlf
        mWriteFile  lbl_status              ; Status:
        mWriteFile  stat_ready              ; Ready
        mWriteFile  separator

        ; Get final cursor position after CRLF and calculate offsets to other lines from it.
        ; Coords are a DWORD
        ; LO WORD := X coords (horizontal)
        ; HO WORD := Y coords (vertical)
        mWriteFile  crlf

        mov     rcx, [stdout]
        lea     rdx, csbi
        call    GetConsoleScreenBufferInfo
        test    eax, eax
        jz      get_csbi_failure
        mov     eax, csbi.dwCursorPosition
        mov     pos_base, eax

        ; Input line position:
        movzx   ecx, ax                     ; cx := LO x coords
        add     cx, LENGTHOF prompt - 2     ; 33 horizontal positions
        shr     eax, 16
        sub     ax, 9                       ; -9 vertical positions (up)
        shl     eax, 16
        and     eax, 0FFFF0000h             ; Ensure LO WORD is clear
        add     eax, ecx
        mov     pos_input, eax

        ; Alarm set time position:
        mov     eax, pos_base
        movzx   ecx, ax
        add     cx, LENGTHOF lbl_alarm - 2
        shr     eax, 16
        sub     ax, 5
        shl     eax, 16
        and     eax, 0FFFF0000h
        add     eax, ecx
        mov     pos_alarm, eax

        ; Current time position:
        mov     eax, pos_base
        movzx   ecx, ax
        add     cx, LENGTHOF lbl_local - 2
        shr     eax, 16
        sub     ax, 4
        shl     eax, 16
        and     eax, 0FFFF0000h
        add     eax, ecx
        mov     pos_local, eax

        ; Status line position:
        mov     eax, pos_base
        movzx   ecx, ax
        add     cx, LENGTHOF lbl_status - 2
        shr     eax, 16
        sub     ax, 2
        shl     eax, 16
        and     eax, 0FFFF0000h
        add     eax, ecx
        mov     pos_status, eax

        ; Move cursor to input line and validate user input
time_prompt:
        mov     rcx, [stdout]
        mov     edx, pos_input
        call    SetConsoleCursorPosition
        test    eax, eax
        jz      set_cursor_failure
        mWriteFile  blank
        mov     rcx, [stdout]
        mov     edx, pos_input
        call    SetConsoleCursorPosition
        test    eax, eax
        jz      set_cursor_failure

        mov     rcx, [stdin]                ; Arg 1 = hFile (value)
        lea     rdx, buffer                 ; Arg 2 = lpBuffer (pointer)
        mov     r8, MaxSize                 ; Arg 3 = nNumberOfBytesToRead (value)
        lea     r9, nbrd                    ; Arg 4 = lpNumberOfBytesRead (pointer)
        mov     QWORD PTR [rsp+32], 0       ; Arg 5 = lpOverlapped (NULL pointer on stack)
        call    ReadFile
        test    eax, eax                    ; Non-zero = success; zero = failure
        jz      read_failure

        ; Validate user input; acceptable format = HH:MM.
        lea     rsi, buffer                 ; RSI = pointer to source buffer
        lea     rdi, fmtbuf                 ; RDI = pointer to destination buffer
        xor     r8d, r8d                    ; R8D = white space counter
        xor     r9d, r9d                    ; R9D = digit counter (this should always = 4)

hour_first_digit:
        ; H position 1 / leading white space check:
        ; Acceptable range is 0-2 (10:00 or 20:00).
        mov     al, [rsi]
        cmp     al, ' '
        je      consume_leading_space       ; Consume leading white space
        cmp     al, '0'
        jb      time_invalid
        cmp     al, '2'
        ja      time_invalid
        mov     [rdi], al
        mov     cl, al                      ; CL = first hour digit, for second hour digit validation
        inc     rsi
        inc     rdi
        inc     r9d

        ; H position 2:
        ; If hour starts with 0 or 1, range is 0-9 (10:00 to 19:00).
        ; If hour starts with 2, range is 0-3 (20:00 to 23:00).
        mov     al, [rsi]
        cmp     al, '0'
        jb      time_invalid
        cmp     cl, '2'                     ; Is time after 20:00?
        je      hour_20_to_23               ; Yes
        cmp     al, '9'                     ; No
        ja      time_invalid
        mov     [rdi], al
        inc     rsi
        inc     rdi
        inc     r9d
        jmp     colon_separator
hour_20_to_23:
        cmp     al, '3'
        ja      time_invalid
        mov     [rdi], al
        inc     rsi
        inc     rdi
        inc     r9d

        ; Check for colon and remove for time comparison:
colon_separator:
        mov     al, [rsi]
        cmp     al, ':'
        jne     time_invalid
        jmp     consume_separator

minute_first_digit:
        ; M position 1:
        ; Acceptable range is 0-5.
        mov     al, [rsi]
        cmp     al, '0'
        jb      time_invalid
        cmp     al, '5'
        ja      time_invalid
        mov     [rdi], al
        inc     rsi
        inc     rdi
        inc     r9d

        ; M position 2:
        ; Acceptable range is 0-9.
        mov     al, [rsi]
        cmp     al, '0'
        jb      time_invalid
        cmp     al, '9'
        ja      time_invalid
        mov     [rdi], al
        inc     r9d
        mov     [num_wspace], r8d
        mov     [num_digits], r9d

        ; Trailing character check:
        ; Continue only if the next character is NULL, space, CR, or LF.
        ; Otherwise consider the value invalid.
        inc     rsi
        mov     al, [rsi]
        cmp     al, 0
        je      time_valid
        cmp     al, ' '
        je      time_valid
        cmp     al, 0Dh
        je      time_valid
        cmp     al, 0Ah
        je      time_valid
        jmp     time_invalid

consume_leading_space:
        inc     rsi
        inc     r8d
        jmp     hour_first_digit

consume_separator:
        inc     rsi
        jmp     minute_first_digit

time_invalid:
        mWriteFile  error
        jmp     time_prompt
time_valid:

        ; Convert user input to an integer for comparison.
        mov     ebx, [num_digits]           ; EBX = number of characters in the string
        xor     r8, r8                      ; R8 = buffer position index (0)
        xor     rax, rax
        lea     rcx, fmtbuf                 ; RCX = pointer to formatted buffer
str_to_int_loop:
        movzx   rdx, BYTE PTR [rcx+r8]      ; RDX = digit character at buffer[index], zero-extended
        sub     rdx, '0'
        imul    rax, rax, 10
        add     rax, rdx
        inc     r8                          ; Increment buffer position
        dec     ebx                         ; Decrement digit counter
        test    ebx, ebx
        jnz     str_to_int_loop
        mov     [alarm_time], eax           ; Store alarm time in 'alarm_time'

        ; Alarm is set.
        ; 1. Sound a test tone to ensure the alarm cannot fail silently due to a Beep system call failure.
        ; 2. Keep system awake with SetThreadExecutionState to prevent missed alarms.
        ; 3. Write cancel alarm instruction and alarm set time.
        ; 4. Write alarm set time.
        ; 5. Update status message to "Alarm Set".
        mov     ecx, 700                    ; dwFreq (Hz)
        mov     edx, 250                    ; dwDuration (ms)
        call    Beep
        test    eax, eax                    ; Non-zero = success; zero = failure
        jz      beep_failure

        mov     ecx, ES_CONTINUOUS          ; Flags persist until a later ES_CONTINUOUS call replaces them or the thread exits
        or      ecx, ES_SYSTEM_REQUIRED     ; Keep system awake the duration of the alarm wait
        call    SetThreadExecutionState
        test    eax, eax
        jz      set_state_failure

        mWriteFile  quit

        mov     rcx, [stdout]
        mov     edx, pos_alarm
        call    SetConsoleCursorPosition
        test    eax, eax
        jz      set_cursor_failure

        mov     r10d, [nbrd]                ; R10D = number of bytes written to buffer
        mov     eax, [num_wspace]           ; EAX = number of white spaces to skip in the buffer
        sub     r10d, eax                   ; Subtract white space count from buffer length
        mov     rcx, [stdout]
        lea     rdx, buffer
        add     rdx, rax                    ; Advance to buffer past white spaces
        mov     r8d, r10d
        lea     r9, nbwr
        mov     QWORD PTR [rsp+32], 0
        call    WriteFile
        test    eax, eax                    ; Non-zero = success; zero = failure
        jz      write_failure

        ; Update status message:
        mov     rcx, [stdout]
        mov     edx, pos_status
        call    SetConsoleCursorPosition
        test    eax, eax
        jz      set_cursor_failure
        mWriteFile  stat_set

        ; Compare loop has four functions:
        ; 1. Check if exit key has been pressed.
        ; 2. Build a string from SysTime struct for printing (wHour:wMinute).
        ;    Count characters while building string in non-volatile register R12D to survive calls.
        ; 3. Combine wMinute and wHour into a 4 digit integer time format (HHMM).
        ; 4. Compare alarm set time to the system local time, jump to alarm when they match.
compare_loop:
        mReadExitKey                        ; Check for exit key press

        lea     rdi, str_local              ; RDI = pointer to buffer to build local time string
        xor     r12d, r12d                  ; R12D = counter for characters written to local time string
        lea     rcx, SysTime                ; Arg 1 = pointer to the time structure
        call    GetLocalTime                ; Call to populate struct with current time data

        ; Store hours in buffer.
        xor     edx, edx                    ; EDX = division remainder (clear)
        movzx   eax, SysTime.wHour
        mov     ecx, 10
        div     ecx
        add     al, '0'                     ; AL = first hour digit
        add     dl, '0'                     ; DL = second hour digit
        mov     [rdi], al
        inc     rdi
        inc     r12d
        mov     [rdi], dl
        inc     rdi
        inc     r12d

        ; Store ':' in buffer.
        mov     al, ':'
        mov     [rdi], al
        inc     rdi
        inc     r12d

        ; Store minutes in buffer.
        xor     edx, edx
        movzx   eax, SysTime.wMinute
        mov     ecx, 10
        div     ecx
        add     al, '0'                     ; AL = first minute digit
        add     dl, '0'                     ; DL = second minute digit
        mov     [rdi], al
        inc     rdi
        inc     r12d
        mov     [rdi], dl
        inc     r12d

        ; Write local time label and local time string.
        ; 'lbl_local' begins with CR to overwrite the current line on each update.
        mov     rcx, [stdout]
        mov     edx, pos_local
        call    SetConsoleCursorPosition
        test    eax, eax
        jz      set_cursor_failure

        mov     rcx, [stdout]
        lea     rdx, str_local
        mov     r8d, r12d                   ; R12D = number of characters written to 'str_local'
        lea     r9, nbwr
        mov     QWORD PTR [rsp+32], 0
        call    WriteFile
        test    eax, eax                    ; Non-zero = success; zero = failure
        jz      write_failure

        ; Compare current time to alarm set time.
        movzx   eax, SysTime.wHour
        movzx   ecx, SysTime.wMinute
        imul    eax, eax, 100               ; EAX = hours * 100 (12 to 1200)
        add     eax, ecx                    ; EAX = hours + minutes
        mov     edx, [alarm_time]
        cmp     eax, edx                    ; Have we reached the alarm set time?
        je      alarm                       ; Yes, sound the alarm
        mov     ecx, 1000                   ; dwMilliseconds (ms)
        call    Sleep                       ; No, sleep, then check again
        jmp     compare_loop

        ; Sound the alarm!
        ; 1. Wake display with synthesized mouse movement.
        ; 2. Keep the display awake for the duration of the alarm.
        ; 3. Enter beep_loop.
alarm:
        mov     ecx, MOUSEEVENTF_MOVE       ; dwFlags (movement occurred)
        xor     edx, edx                    ; dx
        xor     r8d, r8d                    ; dy
        xor     r9d, r9d                    ; dwData
        mov     QWORD PTR [rsp+32], 0       ; dwExtraInfo
        call    mouse_event

        mov     ecx, ES_CONTINUOUS          ; Flags persist until a later ES_CONTINUOUS call replaces them or the thread exits
        or      ecx, ES_DISPLAY_REQUIRED    ; Keep display awake while the alarm is ringing
        or      ecx, ES_SYSTEM_REQUIRED     ; Keep system awake while the alarm is ringing
        call    SetThreadExecutionState     ; Don't branch on failure here; we want the alarm to sound regardless

        ; Update status message:
        mov     rcx, [stdout]
        mov     edx, pos_status
        call    SetConsoleCursorPosition
        test    eax, eax
        jz      set_cursor_failure
        mWriteFile  stat_wake

        mov     ebx, ALARM_CYCLES           ; EBX = number of alarm cycles
beep_loop:
        mReadExitKey                        ; Check for exit key press

        mov     ecx, BEEP_FREQUENCY         ; dwFreq (Hz)
        mov     edx, BEEP_DURATION          ; dwDuration (ms)
        call    Beep
        test    eax, eax                    ; Non-zero = success; zero = failure
        jz      beep_failure

        mov     ecx, 500                    ; Sleep 500 ms
        call    Sleep

        dec     ebx                         ; Decrement cycles
        test    ebx, ebx
        jz      exit_done
        jmp     beep_loop

set_cursor_failure:
        mWriteFile  err_cursor, NOCHECK
        jmp     exit
set_state_failure:
        mWriteFile  err_state, NOCHECK
        jmp     exit
get_handle_failure:
        mWriteFile  err_handle, NOCHECK
        jmp     exit
get_csbi_failure:
        mWriteFile  err_csbi, NOCHECK
        jmp     exit
get_input_type_failure:
        mWriteFile  err_type, NOCHECK
        jmp     exit
input_type_disk_failure:
        mWriteFile  err_disk, NOCHECK
        jmp     exit
input_type_pipe_failure:
        mWriteFile  err_pipe, NOCHECK
        jmp     exit
read_failure:
        mWriteFile  err_read, NOCHECK
        jmp     exit
write_failure:
        mWriteFile  err_write, NOCHECK
        jmp     exit
beep_failure:
        mWriteFile  err_beep, NOCHECK
        jmp     exit

exit_esc:
        mov     rcx, [stdout]
        mov     edx, pos_status
        call    SetConsoleCursorPosition
        test    eax, eax
        jz      set_cursor_failure
        mWriteFile  stat_esc
        mov     rcx, [stdout]
        mov     edx, pos_base
        call    SetConsoleCursorPosition
        test    eax, eax
        jz      set_cursor_failure
        jmp     exit
exit_done:
        mov     rcx, [stdout]
        mov     edx, pos_status
        call    SetConsoleCursorPosition
        test    eax, eax
        jz      set_cursor_failure
        mWriteFile  stat_done
        mov     rcx, [stdout]
        mov     edx, pos_base
        call    SetConsoleCursorPosition
        test    eax, eax
        jz      set_cursor_failure

exit:
        mov     ecx, ES_CONTINUOUS          ; Release display/system awake flags set by alarm
        call    SetThreadExecutionState

        xor     ecx, ecx                    ; uExitCode
        call    ExitProcess
start   ENDP
        END
