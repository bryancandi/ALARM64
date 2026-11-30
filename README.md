# ALARM64

### An interactive command-line alarm clock utility written in x86-64 assembly (MASM) for Windows.

ALARM64 is a lightweight utility built in pure x86-64 assembly. It provides a simple, interactive way to set an alarm for a specific time of day.

## Usage
When executed, this interactive command-line based alarm clock will prompt the user for a target alarm time in 24-hour format (HH:MM). If the input is invalid, the program will alert the user and prompt again to ensure the alarm is set correctly.

```text
.\ALARM64.exe

ALARM64 v1.2
----------------------------------------
Enter alarm target time (HH:MM): 07:00

Press ESC to cancel the alarm.

Alarm set for: 07:00
Current time:  23:45

Status: Alarm Set
----------------------------------------
```

The status line reports the current state:

- **Ready** - Waiting for a valid alarm time.
- **Alarm Set** - Waiting for the alarm time to arrive.
- **Alarm Ringing** - The alarm is sounding, for up to 10 minutes.
- **Alarm Completed** - The alarm sounded for the full 10 minutes.
- **Alarm Cancelled** - The alarm was cancelled with ESC.

## Features
- **Small Footprint** - Written in pure x86-64 MASM assembly. ALARM64.exe occupies roughly 7 KB disk space, and while running the process uses a few MB of RAM at most.
- **Native Application** - Uses native Windows API calls.
- **Alarm Logic** - Validates user input and exits with an error message if any API call fails. Waits for the next occurrence of the target time, whether that is later today or tomorrow, then sounds the alarm for 10 minutes.
- **Stays Awake** - Prevents the system from entering idle sleep while the alarm is waiting. The display may still turn off to save power.
- **Display Wake** - When the alarm time arrives, sends a synthetic mouse movement to wake the display if it has turned off, then sounds the alarm. The display is held awake while the alarm is ringing. This is especially useful on systems where the speakers are integrated with the display.
- **Interactive Input** - Requires an interactive console. Input redirected from a file or pipe is rejected.

## Windows API Functions
- [Beep](https://learn.microsoft.com/en-us/windows/win32/api/utilapiset/nf-utilapiset-beep) - Generates simple tones on the speaker.
- [ExitProcess](https://learn.microsoft.com/en-us/windows/win32/api/processthreadsapi/nf-processthreadsapi-exitprocess) - Ends the calling process and all its threads.
- [GetConsoleScreenBufferInfo](https://learn.microsoft.com/en-us/windows/console/getconsolescreenbufferinfo) - Retrieves information about the specified console screen buffer.
- [GetFileType](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-getfiletype) - Retrieves the file type of the specified file.
- [GetLocalTime](https://learn.microsoft.com/en-us/windows/win32/api/sysinfoapi/nf-sysinfoapi-getlocaltime) - Retrieves the current local date and time.
- [GetNumberOfConsoleInputEvents](https://learn.microsoft.com/en-us/windows/console/getnumberofconsoleinputevents) - Retrieves the number of unread input records in the console's input buffer.
- [GetStdHandle](https://learn.microsoft.com/en-us/windows/console/getstdhandle) - Retrieves a handle to the specified standard device (standard input, standard output, or standard error).
- [mouse_event](https://learn.microsoft.com/en-us/windows/win32/api/winuser/nf-winuser-mouse_event) - Synthesizes mouse motion and button clicks.
- [ReadConsoleInputW](https://learn.microsoft.com/en-us/windows/console/readconsoleinput) - Reads data from a console input buffer and removes it from the buffer.
- [ReadFile](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-readfile) - Reads data from the specified file or input/output (I/O) device.
- [SetConsoleCursorPosition](https://learn.microsoft.com/en-us/windows/console/setconsolecursorposition) - Sets the cursor position in the specified console screen buffer.
- [SetThreadExecutionState](https://learn.microsoft.com/en-us/windows/win32/api/winbase/nf-winbase-setthreadexecutionstate) - Enables an application to inform the system that it is in use, thereby preventing the system from entering sleep or turning off the display while the application is running.
- [Sleep](https://learn.microsoft.com/en-us/windows/win32/api/synchapi/nf-synchapi-sleep) - Suspends the execution of the current thread until the time-out interval elapses.
- [WriteFile](https://learn.microsoft.com/en-us/windows/win32/api/fileapi/nf-fileapi-writefile) - Writes data to the specified file or input/output (I/O) device.

## Building from Source
The [**Microsoft Visual Studio Build Tools**](https://visualstudio.microsoft.com/downloads/) package is required to assemble and link this project. Ensure the following components are installed, then run the included build batch file (`build.bat`).

- Microsoft Macro Assembler (x64) - `ml64.exe`
- Microsoft Windows Resource Compiler - `rc.exe`
- Microsoft Incremental Linker - `link.exe`

![GitHub Downloads (all assets, all releases)](https://img.shields.io/github/downloads/bryancandi/ALARM64/total?style=flat)
