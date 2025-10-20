# Bare Metal Functions Documentation

This document provides a detailed technical explanation of the core utility functions implemented in `kernel/string.c` and `kernel/common.c`, along with their corresponding header files. These functions form the low-level foundation for basic string manipulation, memory operations, and formatted output within the Novix kernel.

---

## Table of Contents

1. [Header Files Overview](#header-files-overview)
   - [File: include/types.h](#file-includetypesh)
     - [Physical and Virtual Addresses](#physical-and-virtual-addresses)
     - [Page Table Types](#page-table-types)
     - [Process and System Types](#process-and-system-types)
   - [File: include/string.h](#file-includestringh)
     - [String Length Functions](#string-length-functions)
     - [String Comparison Functions](#string-comparison-functions)
     - [String Manipulation Functions](#string-manipulation-functions)
     - [Memory Functions](#memory-functions)
   - [File: include/common.h](#file-includecommonh)
     - [Alignment Utilities](#alignment-utilities)
     - [Formatted Output Functions](#formatted-output-functions)
     - [Integer to String Conversion](#integer-to-string-conversion)
   - [File: include/sbi.h](#file-includesbih)
   - [File: include/uart.h](#file-includeuarth)
   - [File: include/kernel.h](#file-includekernelh)
   - [File: include/test.h](#file-includetesth)

2. [File: kernel/string.c](#file-kernelstringc)
   - [strcmp()](#function-int-strcmpconst-char-s1-const-char-s2)
   - [strncmp()](#function-int-strncmpconst-char-s1-const-char-s2-unsigned-int-n)
   - [strlen()](#function-size_t-strlenconst-char-str)
   - [strnlen()](#function-size_t-strnlenconst-char-s-size_t-maxlen)
   - [strcpy()](#function-char-strcpychar-dst-const-char-src)
   - [strncpy()](#function-char-strncpychar-dest-const-char-src-size_t-n)
   - [strstr()](#function-char-strstrconst-char-haystack-const-char-needle)
   - [strcat()](#function-char-strcatchar-dest-const-char-src)
   - [strchr()](#function-char-strchrconst-char-s-int-c)
   - [strtok()](#function-char-strtokchar-str-const-char-delim)
   - [memcpy()](#function-void-memcpyvoid-dest-const-void-src-size_t-n)
   - [memset()](#function-void-memsetvoid-dest-int-val-size_t-n)

3. [File: kernel/common.c](#file-kernelcommonc)
   - [itoa_unsigned()](#function-void-itoa_unsignedunsigned-int-value-char-str-int-base)
   - [itoa_signed()](#function-void-itoa_signedint-value-char-str-int-base)
   - [kvnprintf()](#function-int-kvnprintfchar-buf-size_t-size-const-char-fmt-va_list-args)
   - [ksnprintf()](#function-int-ksnprintfchar-buf-size_t-size-const-char-fmt-)

4. [File: kernel/sbi.c](#file-kernelsbic)
   - [sbi_call() Implementation](#function-implementation-sbi_call)

5. [SBI (Supervisor Binary Interface)](#sbi-supervisor-binary-interface)
   - [sbi_call()](#function-sbi_call)
   - [sbi_set_timer()](#function-sbi_set_timer)
   - [SBI Interface Summary](#sbi-interface-summary)

6. [The UART Module](#the-uart-module)
   - [Basic I/O Functions](#basic-io-functions)
     - [uart_getc()](#function-uart_getc)
     - [uart_putc()](#function-uart_putc)
     - [uart_puts()](#function-uart_puts)
   - [Hexadecimal Output Functions](#hexadecimal-output-functions)
     - [uart_puthex8/16/32/64()](#function-uart_puthex8--uart_puthex8_prefixed)
   - [Decimal Output Functions](#decimal-output-functions)
     - [uart_put_udec()](#function-uart_put_udec)
     - [uart_put_dec()](#function-uart_put_dec)
   - [Advanced Formatting Functions](#advanced-formatting-functions)
     - [uart_puthex()](#function-uart_puthex)
     - [uart_putpad()](#function-uart_putpad)
     - [uart_printf()](#function-uart_printf)
   - [Terminal Control Functions](#terminal-control-functions)
     - [uart_cls()](#function-uart_cls)
     - [uart_set_color()](#function-uart_set_color)

7. [File: kernel/test.c](#file-kerneltestc)
   - [getc_test() Implementation](#function-implementation-getc_test)

8. [Test Functions](#test-functions)
   - [heap_test()](#function-heap_test)
   - [getc_test()](#function-getc_test)
   - [date_time_test()](#function-date_time_test)
   - [log_test()](#function-log_test)

9. [Kernel Entry Point](#kernel-entry-point)
   - [kernel_main()](#function-kernel_main)

10. [Summary](#summary)

---

## Header Files Overview

### File: include/types.h

**Purpose:**  
Defines custom type aliases used throughout the kernel for consistency and portability.

**Type Definitions:**

#### Physical and Virtual Addresses
```c
typedef uint64_t paddr_t;  // Physical address type (64-bit)
typedef uint64_t vaddr_t;  // Virtual address type (64-bit)
```
- **`paddr_t`** — Represents physical memory addresses in the system.
- **`vaddr_t`** — Represents virtual memory addresses used by processes.

These types make the code more self-documenting and easier to port to different architectures.

#### Page Table Types
```c
typedef uint64_t pte_t;        // Page table entry (64-bit)
typedef uint64_t* pagetable_t; // Pointer to page table
```
- **`pte_t`** — A single page table entry, containing flags and physical page number.
- **`pagetable_t`** — Pointer to a page table structure used in virtual memory management.

These types are essential for implementing the SV39 paging scheme in RISC-V.

#### Process and System Types
```c
typedef int pid_t;          // Process ID
typedef int64_t ssize_t;    // Signed size type (counterpart to size_t)
typedef int64_t time_t;     // Time representation
```
- **`pid_t`** — Process identifier for multitasking.
- **`ssize_t`** — Signed version of `size_t`, used when functions need to return -1 on error.
- **`time_t`** — Represents time values in the kernel.

---

### File: include/string.h

**Purpose:**  
Declares string manipulation and memory operation functions, providing a bare-metal replacement for standard C library string functions.

**Categories:**

#### String Length Functions
```c
size_t strlen(const char* str);
size_t strnlen(const char *s, size_t maxlen);
```
- Safe string length calculation, with bounded variant to prevent overruns.

#### String Comparison Functions
```c
int strcmp(const char *s1, const char *s2);
int strncmp(const char *s1, const char *s2, unsigned int n);
```
- Compare strings lexicographically, with bounded variant for safety.

#### String Manipulation Functions
```c
char *strcpy(char *dst, const char *src);
char *strncpy(char *dest, const char *src, size_t n);
char *strcat(char *dest, const char *src);
char *strchr(const char* s, int c);
char *strstr(const char *haystack, const char *needle);
char *strtok(char* str, const char* delim);
```
- Full set of string operations: copy, concatenate, search, and tokenize.

#### Memory Functions
```c
void *memset(void *dest, int value, unsigned long size);
void *memcpy(void *dest, const void *src, unsigned long size);
```
- Low-level memory operations for filling and copying byte arrays.

**Key Design Decisions:**
- All functions use explicit types (`unsigned long` for sizes) for clarity.
- No dependencies on standard library — pure bare-metal implementation.
- Functions match standard C library signatures for familiarity.

---

### File: include/common.h

**Purpose:**  
Provides common utilities, macros, and formatted output functions used across the kernel.

**Includes:**
```c
#include <stdint.h>   // Fixed-width integer types
#include <stdarg.h>   // Variadic function support (va_list)
#include <stddef.h>   // Standard definitions (size_t, NULL, etc.)
#include "types.h"    // Custom kernel types
```

**Macros:**

#### Alignment Utilities
```c
#define align_up(value, align)   __builtin_align_up(value, align)
#define is_aligned(value, align) __builtin_is_aligned(value, align)
```
- **`align_up(value, align)`** — Rounds `value` up to the nearest multiple of `align`.
  - Example: `align_up(0x80200005, 4096)` → `0x80201000`
  - Critical for page-aligned memory allocation.
  
- **`is_aligned(value, align)`** — Checks if `value` is already aligned to `align`.
  - Example: `is_aligned(0x80200000, 4096)` → `true`
  - Used for validation before memory operations.

These compiler built-ins provide efficient, architecture-optimized alignment operations.

**Function Declarations:**

#### Formatted Output Functions
```c
int ksnprintf(char *buf, size_t size, const char *fmt, ...);
int kvnprintf(char *buf, size_t size, const char *fmt, va_list args);
```
- **`ksnprintf`** — Kernel-safe snprintf replacement with variadic arguments.
- **`kvnprintf`** — Low-level version accepting `va_list` for wrapper functions.

These functions support format specifiers: `%s`, `%d`, `%x`, `%p`, `%c`.

#### Integer to String Conversion
```c
void itoa(int value, char *str, int base);
```
- Converts integers to string representation in any base (2-16).
- Handles both signed and unsigned values.

**Why These Headers Matter:**
- **Separation of Concerns:** Interface (headers) vs. implementation (source files).
- **Type Safety:** Custom types prevent mixing physical/virtual addresses.
- **No Standard Library:** Kernel runs in freestanding environment with no libc.
- **Portability:** Type definitions centralized for easy architecture changes.

---

### File: include/sbi.h

**Purpose:**  
Declares the SBI (Supervisor Binary Interface) call mechanism and return structure for machine mode communication.

**Structure Definition:**

#### `struct sbiret`
```c
struct sbiret {
    long error;  // SBI error code, or 0 if successful
    long value;  // Return value from the SBI function
};
```
- **`error`** — Contains the SBI error code. A value of `0` indicates success.
- **`value`** — Holds the return value from the SBI function call.

**Function Declaration:**

```c
struct sbiret sbi_call(long arg0, long arg1, long arg2, long arg3, 
                       long arg4, long arg5, long fid, long eid);
```
- Core function to perform supervisor-to-machine mode transitions via `ecall` instruction.
- See [SBI (Supervisor Binary Interface)](#sbi-supervisor-binary-interface) section for detailed usage.

**Key Purpose:**
- Provides a standardized interface for kernel to request services from machine mode firmware (OpenSBI)
- Enables privilege separation between supervisor and machine modes
- Used for timer management, console I/O, power management, and IPI operations

---

### File: include/uart.h

**Purpose:**  
Declares UART (Universal Asynchronous Receiver-Transmitter) functions for console I/O, logging, and debugging.

**ANSI Color Code Definitions:**
```c
#define ANSI_RESET       "\x1b[0m"
#define ANSI_RED         "\x1b[31m"
#define ANSI_GREEN       "\x1b[32m"
#define ANSI_YELLOW      "\x1b[33m"
#define ANSI_BLUE        "\x1b[34m"
#define ANSI_MAGENTA     "\x1b[35m"
#define ANSI_CYAN        "\x1b[36m"
#define ANSI_WHITE       "\x1b[37m"
#define ANSI_BOLD        "\x1b[1m"
#define ANSI_UNDERLINE   "\x1b[4m"
```
- Pre-defined ANSI escape sequences for colored terminal output
- Used for visual distinction in logging and debugging

**Core I/O Functions:**
```c
void uart_putc(char c);
long uart_getc(void);
void uart_puts(const char *s);
void uart_printf(const char *fmt, ...);
void uart_cls();
void uart_set_color(const char *ansi_code);
```
- Basic character and string I/O operations
- Printf-style formatted output
- Terminal control (clear screen, colors)

**Hexadecimal Output Functions:**
```c
void uart_puthex8(uint8_t val);
void uart_puthex8_prefixed(uint8_t val);
void uart_puthex16(uint16_t val);
void uart_puthex16_prefixed(uint16_t val);
void uart_puthex32(uint32_t val);
void uart_puthex32_prefixed(uint32_t val);
void uart_puthex64(uint64_t val);
void uart_puthex64_prefixed(uint64_t val);
```
- Specialized functions for hexadecimal output of various integer sizes
- Prefixed variants include "0x" prefix for clarity

**Usage Context:**
- Primary debugging and logging mechanism in early boot
- No dependencies on standard library
- Works directly with QEMU's virtual UART device

---

### File: include/kernel.h

**Purpose:**  
Main kernel header that declares the kernel entry point and includes fundamental C library headers.

**Includes:**
```c
#include <stdint.h>   // Fixed-width integer types (uint64_t, etc.)
#include <stddef.h>   // Standard definitions (size_t, NULL, ptrdiff_t)
#include <stdarg.h>   // Variadic function support (va_list, va_start, va_end)
```

**Function Declaration:**
```c
void kernel_main(void);
```
- Declares the main kernel entry point called from the bootloader
- See [Kernel Entry Point](#kernel-entry-point) section for implementation details

**Design Purpose:**
- Minimal header for core kernel functionality
- Relies on freestanding C library headers (stdint.h, stddef.h, stdarg.h)
- Entry point declaration for linker and boot code

---

### File: include/test.h

**Purpose:**  
Declares test functions for validating kernel subsystems.

**Function Declaration:**
```c
void getc_test(void);
```
- UART input/output test function
- Validates bidirectional UART communication
- See [Test Functions](#test-functions) section for implementation

**Usage:**
- Called from `kernel_main()` during early boot
- Provides interactive validation of UART subsystem
- Ensures both transmit and receive functionality work correctly

---

## File: kernel/string.c

### Function: `int strcmp(const char *s1, const char *s2)`

**Purpose:**  
Compares two null-terminated strings lexicographically.

**Parameters:**
- `s1` — Pointer to the first string.
- `s2` — Pointer to the second string.

**Return Value:**
- `0` if the strings are equal.
- A positive value if `s1` is greater than `s2`.
- A negative value if `s1` is less than `s2`.

**Description:**  
Iterates through both strings character by character. The loop continues until a mismatch is found or the null terminator (`'\0'`) is reached. Returns the numerical difference between the first mismatched characters.

---

### Function: `int strncmp(const char *s1, const char *s2, unsigned int n)`

**Purpose:**  
Compares up to `n` characters of two strings.

**Parameters:**
- `s1`, `s2` — Strings to compare.
- `n` — Maximum number of characters to compare.

**Return Value:**  
Same as `strcmp`.

**Description:**  
Performs a bounded comparison of two strings. Stops when either `n` characters are compared, or a null terminator is found. Used for safe comparisons in limited buffers.

---

### Function: `size_t strlen(const char *str)`

**Purpose:**  
Returns the length of a string (excluding the null terminator).

**Parameters:**
- `str` — Pointer to the null-terminated string.

**Return Value:**  
Number of characters before the null terminator.

**Description:**  
Counts each character until `'\0'` is found.

---

### Function: `size_t strnlen(const char *s, size_t maxlen)`

**Purpose:**  
Returns the length of a string, up to a maximum limit.

**Parameters:**
- `s` — String pointer.
- `maxlen` — Maximum number of bytes to scan.

**Return Value:**  
Length of the string or `maxlen`, whichever is smaller.

---

### Function: `char *strcpy(char *dst, const char *src)`

**Purpose:**  
Copies a string from `src` to `dst`.

**Parameters:**
- `dst` — Destination buffer.
- `src` — Source string.

**Return Value:**  
Pointer to `dst`.

**Description:**  
Copies characters one by one until `'\0'`. The destination string is null-terminated.

---

### Function: `char *strncpy(char *dest, const char *src, size_t n)`

**Purpose:**  
Copies up to `n` characters from `src` to `dest`.

**Parameters:**
- `dest`, `src` — Pointers to destination and source buffers.
- `n` — Maximum number of bytes to copy.

**Return Value:**  
Pointer to `dest`.

**Description:**  
If `src` is shorter than `n`, the remainder of `dest` is filled with `'\0'`.  
Prevents buffer overflows by limiting copy size.

---

### Function: `char *strstr(const char *haystack, const char *needle)`

**Purpose:**  
Finds the first occurrence of substring `needle` in `haystack`.

**Return Value:**  
Pointer to the first match or `NULL` if not found.

**Description:**  
Sequentially checks all starting positions in `haystack` for a match with `needle`.

---

### Function: `char *strcat(char *dest, const char *src)`

**Purpose:**  
Appends `src` string to the end of `dest`.

**Return Value:**  
Pointer to `dest`.

**Description:**  
Finds the end of `dest` and copies `src` to that position. Ensures final null termination.

---

### Function: `char *strchr(const char *s, int c)`

**Purpose:**  
Finds the first occurrence of character `c` in string `s`.

**Return Value:**  
Pointer to character in `s`, or `NULL` if not found.

---

### Function: `char *strtok(char *str, const char *delim)`

**Purpose:**  
Splits a string into tokens using delimiters.

**Parameters:**
- `str` — Input string (or `NULL` to continue previous tokenization).
- `delim` — Set of delimiter characters.

**Return Value:**  
Pointer to next token, or `NULL` when no more tokens.

**Description:**  
Uses a static pointer saved to remember the next starting position.  
Replaces delimiters with `'\0'` to isolate tokens.

---

### Function: `void *memcpy(void *dest, const void *src, size_t n)`

**Purpose:**  
Copies `n` bytes from `src` to `dest`.

**Return Value:**  
Pointer to destination buffer.

**Description:**  
Simple byte-by-byte copy, safe for non-overlapping memory regions.

---

### Function: `void *memset(void *dest, int val, size_t n)`

**Purpose:**  
Fills a memory block with a given byte value.

**Parameters:**
- `dest` — Pointer to memory.
- `val` — Value to set.
- `n` — Number of bytes to write.

**Return Value:**  
Pointer to `dest`.

---

## File: kernel/common.c

### Function: `void itoa_unsigned(unsigned int value, char *str, int base)`

**Purpose:**  
Converts an unsigned integer to a string representation in the given base (2–16).

**Parameters:**
- `value` — Number to convert.
- `str` — Output buffer.
- `base` — Numerical base (binary, decimal, hex, etc.).

**Return Value:**  
None.

**Description:**  
Repeatedly divides the number by the base and collects digits in reverse order using a temporary buffer. Then reverses them for correct output.

---

### Function: `void itoa_signed(int value, char *str, int base)`

**Purpose:**  
Converts a signed integer to string, handling negative values.

**Behavior:**  
If the value is negative and `base = 10`, a minus sign is prefixed.

---

### Function: `int kvnprintf(char *buf, size_t size, const char *fmt, va_list args)`

**Purpose:**  
Implements a minimal kernel-safe version of `vsnprintf`.

**Parameters:**
- `buf` — Destination buffer.
- `size` — Maximum buffer length.
- `fmt` — Format string.
- `args` — Variable argument list.

**Return Value:**  
Number of characters written.

**Description:**  
Processes format specifiers like `%s`, `%d`, `%x`, `%p`, and `%c`.  
Performs no dynamic allocation and ensures buffer safety by checking `i < size - 1`.

---

### Function: `int ksnprintf(char *buf, size_t size, const char *fmt, ...)`

**Purpose:**  
Wrapper for `kvnprintf`, providing the standard variadic function interface.

**Description:**  
Initializes a `va_list`, forwards it to `kvnprintf`, and returns the result.

---

## File: kernel/sbi.c

This file contains the implementation of the SBI (Supervisor Binary Interface) call mechanism.

### Function Implementation: `sbi_call()`

**Source Code:**
```c
struct sbiret sbi_call(long arg0, long arg1, long arg2, long arg3, 
                       long arg4, long arg5, long fid, long eid) 
{
    register long a0 __asm__("a0") = arg0;
    register long a1 __asm__("a1") = arg1;
    register long a2 __asm__("a2") = arg2;
    register long a3 __asm__("a3") = arg3;
    register long a4 __asm__("a4") = arg4;
    register long a5 __asm__("a5") = arg5;
    register long a6 __asm__("a6") = fid;
    register long a7 __asm__("a7") = eid;

    __asm__ __volatile__("ecall"
                        : "=r"(a0), "=r"(a1)
                        : "r"(a0), "r"(a1), "r"(a2), "r"(a3), "r"(a4), "r"(a5), "r"(a6), "r"(a7)
                        : "memory");
    return (struct sbiret){.error = a0, .value = a1};
}
```

**Implementation Details:**

1. **Register Variable Declarations:**
   ```c
   register long a0 __asm__("a0") = arg0;
   ```
   - Uses GCC/Clang extended syntax to bind C variables to specific RISC-V registers
   - Registers `a0`-`a7` are used per the RISC-V calling convention
   - This ensures arguments are placed in the correct registers for the SBI call

2. **Inline Assembly:**
   ```c
   __asm__ __volatile__("ecall" ...)
   ```
   - **`__volatile__`** — Prevents compiler optimization from reordering or eliminating the asm block
   - **`"ecall"`** — RISC-V instruction to trigger environment call (supervisor → machine mode)

3. **Assembly Constraints:**
   - **Output operands:** `"=r"(a0), "=r"(a1)` — Tells compiler that `a0` and `a1` will be modified
   - **Input operands:** All registers `a0`-`a7` — Ensures values are loaded before `ecall`
   - **Clobbers:** `"memory"` — Indicates that memory may be modified by the call

4. **Return Value Construction:**
   ```c
   return (struct sbiret){.error = a0, .value = a1};
   ```
   - Uses C99 designated initializer syntax
   - After `ecall` returns, `a0` contains error code, `a1` contains return value
   - Packages both into `struct sbiret` for caller

**Why This Works:**
- The RISC-V `ecall` instruction causes a trap to machine mode
- OpenSBI firmware (running in M-mode) handles the trap
- OpenSBI reads the function/extension IDs from `a6`/`a7`
- Executes the requested operation using arguments from `a0`-`a5`
- Returns results in `a0` (error) and `a1` (value)
- Control returns to supervisor mode at the instruction after `ecall`

---

## SBI (Supervisor Binary Interface)

This section explains the purpose and inner workings of the SBI (Supervisor Binary Interface) layer used by the Novix OS kernel to communicate with the underlying RISC-V machine mode firmware (OpenSBI).

### Function: `sbi_call()`

```c
struct sbiret sbi_call(
    long arg0, long arg1, long arg2, long arg3,
    long arg4, long arg5, long fid, long eid
);
```

**Purpose:**  
Performs a low-level `ecall` from supervisor mode to machine mode.

This function is the core mechanism used by Novix OS to invoke SBI extensions such as setting timers, shutting down, or performing inter-mode communication.

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| `arg0` – `arg5` | `long` | General purpose arguments passed to the SBI call. Their meaning depends on the SBI function invoked. |
| `fid` | `long` | Function ID (within a given SBI extension). Identifies the specific operation to execute. |
| `eid` | `long` | Extension ID, identifying the SBI extension group (e.g., `SBI_EXT_TIMER`, `SBI_EXT_CONSOLE`). |

**Return Value:**  
Returns a `struct sbiret`:

```c
struct sbiret {
    long error;  // SBI error code, or 0 if successful
    long value;  // Return value from the SBI function
};
```

**Detailed Description:**

1. **Register Setup:** Each of the input parameters is placed into the corresponding RISC-V register (`a0`–`a7`).
   - Registers `a0`–`a5` carry the general arguments.
   - `a6` holds the Function ID (FID).
   - `a7` holds the Extension ID (EID).

2. **Privilege Mode Switch:** The inline assembly instruction `ecall` is then executed.
   - This switches from **Supervisor mode** to **Machine mode**, where OpenSBI processes the request.

3. **Return from OpenSBI:** After OpenSBI finishes, it returns two register values:
   - `a0` → `ret.error`
   - `a1` → `ret.value`

4. **Return to Caller:** These are packaged into a `struct sbiret` and returned to the caller.

**Use Cases:**
- `sbi_set_timer()` (see below)
- Console output via `SBI_EXT_CONSOLE`
- Power management or shutdown functions
- Inter-processor interrupts (IPI)
- Remote fence operations

---

### Function: `sbi_set_timer()`

```c
void sbi_set_timer(uint64_t stime_value);
```

**Purpose:**  
Programs the next machine timer interrupt by setting the `stimecmp` register in machine mode through the SBI timer extension.

**Parameters:**

| Parameter | Type | Description |
|-----------|------|-------------|
| `stime_value` | `uint64_t` | The absolute time (in clock ticks) when the next timer interrupt should occur. |

**Return Value:**  
This function does not return a value.

If successful, the system timer interrupt will be scheduled at the given timestamp.

**Detailed Description:**

1. **Internal SBI Call:** The function internally calls `sbi_call()` with:
   - `arg0` = `stime_value`
   - `fid` = `SBI_SET_TIMER`
   - `eid` = `SBI_EXT_TIMER`
   - Other arguments (`arg1`–`arg5`) set to `0`.

2. **Timer Configuration:** The machine mode (OpenSBI) updates the system's timer comparator, causing a timer interrupt when the specified time is reached.

3. **Interrupt Handling:** This interrupt is handled later by the kernel's timer interrupt handler, enabling multitasking and time-based events.

**Example Usage:**

```c
// Schedule an interrupt 1 second from now (assuming 10 MHz clock)
uint64_t current_time = 10000000;
sbi_set_timer(current_time + 10000000);
```

**Common Timer Frequencies:**
- **10 MHz** = 10,000,000 ticks/second
- **1 MHz** = 1,000,000 ticks/second
- Check your platform's `timebase-frequency` in the device tree

---

### SBI Interface Summary

The SBI interface abstracts away machine-level operations and provides a clean, architecture-defined API for supervisor kernels.

**Key Benefits:**
- **Privilege Separation:** Supervisor kernel doesn't need machine mode access
- **Portability:** Same SBI interface works across different RISC-V implementations
- **Safety:** Machine mode firmware (OpenSBI) validates all requests
- **Standardization:** RISC-V SBI specification ensures compatibility

**Through `sbi_call()` and helpers like `sbi_set_timer()`, Novix OS can perform privileged tasks such as:**
- Timer scheduling for preemptive multitasking
- Console I/O for early debugging
- Power management (shutdown, reset, suspend)
- Inter-processor communication in multi-core systems
- Memory barrier operations (fence instructions)

**Without directly touching machine registers or mode-specific CSRs.**

---

## The UART Module

This section introduces the UART (Universal Asynchronous Receiver-Transmitter) module of Novix OS. UART is the primary way for the kernel to send and receive data to and from the host — it is our basic input/output device.

It is used extensively throughout debugging, logging, and communication between the OS and QEMU console.

### Basic I/O Functions

#### Function: `uart_getc()`

```c
long uart_getc(void);
```

**Description:**  
Performs an SBI call to receive a single character from the UART input buffer.

**Return Value:**  
- Returns the received character (0-255) if available
- Returns `-1` if no character is available

---

#### Function: `uart_putc()`

```c
void uart_putc(char ch);
```

**Description:**  
Sends a single character to the UART output using SBI call (extension ID 1).

**Parameters:**
- `ch` — The character to output

---

#### Function: `uart_puts()`

```c
void uart_puts(const char *s);
```

**Description:**  
Prints an entire string by repeatedly calling `uart_putc()` until a null terminator is reached.

**Parameters:**
- `s` — Null-terminated string to output

---

### Hexadecimal Output Functions

#### Function: `uart_puthex8()` / `uart_puthex8_prefixed()`

```c
void uart_puthex8(uint8_t val);
void uart_puthex8_prefixed(uint8_t val);
```

**Description:**  
Prints an 8-bit value in hexadecimal; the prefixed version adds "0x".

**Example:**
- `uart_puthex8(0xFF)` → `"FF"`
- `uart_puthex8_prefixed(0xFF)` → `"0xFF"`

---

#### Function: `uart_puthex16()` / `uart_puthex16_prefixed()`

```c
void uart_puthex16(uint16_t val);
void uart_puthex16_prefixed(uint16_t val);
```

**Description:**  
Prints a 16-bit value in hexadecimal; the prefixed version adds "0x".

**Example:**
- `uart_puthex16(0x1234)` → `"1234"`
- `uart_puthex16_prefixed(0x1234)` → `"0x1234"`

---

#### Function: `uart_puthex32()` / `uart_puthex32_prefixed()`

```c
void uart_puthex32(uint32_t val);
void uart_puthex32_prefixed(uint32_t val);
```

**Description:**  
Outputs a 32-bit value in hexadecimal format. The prefixed version includes "0x".

**Example:**
- `uart_puthex32(0xDEADBEEF)` → `"DEADBEEF"`
- `uart_puthex32_prefixed(0xDEADBEEF)` → `"0xDEADBEEF"`

---

#### Function: `uart_puthex64()` / `uart_puthex64_prefixed()`

```c
void uart_puthex64(uint64_t val);
void uart_puthex64_prefixed(uint64_t val);
```

**Description:**  
Prints a 64-bit value in hexadecimal; `_prefixed` adds "0x". Used for printing addresses and large integers.

**Example:**
- `uart_puthex64(0x0000000080200000)` → `"0000000080200000"`
- `uart_puthex64_prefixed(0x0000000080200000)` → `"0x0000000080200000"`

---

### Decimal Output Functions

#### Function: `uart_put_udec()`

```c
void uart_put_udec(uint64_t value);
```

**Description:**  
Prints an unsigned integer in decimal format. Implemented manually without libc.

**Example:**
- `uart_put_udec(12345)` → `"12345"`

---

#### Function: `uart_put_dec()`

```c
void uart_put_dec(int64_t value);
```

**Description:**  
Prints a signed integer with a leading minus sign if negative.

**Example:**
- `uart_put_dec(-42)` → `"-42"`
- `uart_put_dec(100)` → `"100"`

---

### Advanced Formatting Functions

#### Function: `uart_puthex()`

```c
void uart_puthex(uint64_t value, int width);
```

**Description:**  
Prints any integer value in hexadecimal format, padding zeros to match width.

**Parameters:**
- `value` — The number to print
- `width` — Minimum number of digits (zero-padded)

**Example:**
- `uart_puthex(0x42, 8)` → `"00000042"`

---

#### Function: `uart_putpad()`

```c
void uart_putpad(uint64_t val, int base, int width, int zero_pad, int signed_val);
```

**Description:**  
Flexible number formatting helper that supports padding, base, and signed output.

**Parameters:**
- `val` — Value to print
- `base` — Numerical base (2, 8, 10, 16)
- `width` — Minimum width
- `zero_pad` — Use zeros instead of spaces for padding
- `signed_val` — Treat value as signed

---

#### Function: `uart_printf()`

```c
void uart_printf(const char *fmt, ...);
```

**Description:**  
Implements a minimal formatted print system supporting various format specifiers.

**Supported Format Specifiers:**
- `%d` — Signed decimal integer
- `%u` — Unsigned decimal integer
- `%x` — Hexadecimal (lowercase)
- `%X` — Hexadecimal (uppercase)
- `%p` — Pointer (hexadecimal with 0x prefix)
- `%c` — Single character
- `%s` — Null-terminated string
- `%%` — Literal percent sign

**Padding Options:**
- `%08x` — Zero-padded to 8 digits
- `%16s` — Space-padded to 16 characters

**Example:**
```c
uart_printf("Value: %d, Address: %p, Hex: 0x%08x\n", 42, ptr, 0xDEAD);
```

---

### Terminal Control Functions

#### Function: `uart_cls()`

```c
void uart_cls(void);
```

**Description:**  
Clears the terminal screen using ANSI escape sequences.

**ANSI Code Used:**  
`\x1b[2J\x1b[H` — Clear screen and move cursor to home position

---

#### Function: `uart_set_color()`

```c
void uart_set_color(const char *ansi_code);
```

**Description:**  
Sets ANSI color for terminal text.

**Parameters:**
- `ansi_code` — ANSI escape code string

**Common Color Codes:**
- `"\x1b[31m"` — Red
- `"\x1b[32m"` — Green
- `"\x1b[33m"` — Yellow
- `"\x1b[34m"` — Blue
- `"\x1b[0m"` — Reset to default

**Example:**
```c
uart_set_color("\x1b[31m");
uart_puts("Error message");
uart_set_color("\x1b[0m");
```

---

## File: kernel/test.c

This file contains test functions for validating kernel subsystems.

### Function Implementation: `getc_test()`

**Source Code:**
```c
#include "uart.h"

void getc_test(void)
{
    uart_printf("Kernel booted. Type a key: ");

    int c;
    while ((c = uart_getc()) == -1) {
        // Wait until a key is pressed
    }

    uart_putc(c); // echo key
    uart_printf("\nReady with uart_getc() test\n");
}
```

**Implementation Details:**

1. **Initial Prompt:**
   ```c
   uart_printf("Kernel booted. Type a key: ");
   ```
   - Displays a message to the user asking for keyboard input
   - Confirms kernel has successfully booted and UART output is working

2. **Input Loop:**
   ```c
   while ((c = uart_getc()) == -1) {
       // Wait until a key is pressed
   }
   ```
   - **Polling loop** — Continuously calls `uart_getc()` until a character is available
   - `uart_getc()` returns `-1` when no character is in the input buffer
   - Blocks execution until user types a key
   - **Busy-wait** implementation (no interrupts or sleep)

3. **Echo Character:**
   ```c
   uart_putc(c);
   ```
   - Immediately echoes the received character back to the console
   - Provides visual confirmation that the correct character was received
   - Tests UART transmit functionality

4. **Completion Message:**
   ```c
   uart_printf("\nReady with uart_getc() test\n");
   ```
   - Prints newline and confirmation message
   - Indicates test completed successfully

**Test Purpose:**
- **Validates UART RX (receive):** Confirms characters can be read from input buffer
- **Validates UART TX (transmit):** Confirms characters can be written to output
- **Bidirectional Test:** Ensures both directions of UART communication work
- **Interactive Verification:** User can visually confirm correct character echo

**Usage Context:**
- Called from `kernel_main()` during early boot sequence
- Provides immediate feedback that kernel is interactive
- Simple diagnostic for debugging UART issues

---

## Test Functions

### Function: `heap_test()`

**Description:**  
Tests dynamic memory allocation by allocating and freeing several memory blocks.

**Purpose:**  
Validates the kernel's heap allocator implementation.

---

### Function: `getc_test()`

**Description:**  
Waits for a character input via UART, then echoes it to confirm UART RX/TX.

**Purpose:**  
Verifies bidirectional UART communication (both receive and transmit).

**Example Output:**
```
Press any key to test UART input...
You pressed: A
```

**Implementation:**  
See [File: kernel/test.c](#file-kerneltestc) for detailed implementation.

---

### Function: `date_time_test()`

**Description:**  
Fetches and prints current time using `get_time()` and `compute_datetime()`.

**Purpose:**  
Demonstrates time management and date/time conversion functions.

---

### Function: `log_test()`

**Description:**  
Demonstrates `LOG_INFO`, `LOG_WARN`, `LOG_ERR`, and `LOG_DEBUG` macros for kernel logging.

**Purpose:**  
Shows different logging levels with color-coded output.

**Example Output:**
```
[INFO] System initialized
[WARN] Low memory condition
[ERROR] Failed to allocate page
[DEBUG] Variable x = 42
```

---

## Kernel Entry Point

### Function: `kernel_main()`

```c
void kernel_main(void);
```

**Parameters:**  
None.

**Return Value:**  
None. This function does not return — it contains an infinite loop to keep the kernel active.

**Purpose:**  
`kernel_main()` is the main entry point of the Novix OS kernel after the bootloader (`boot()` function) has set up the stack and transferred control.

It initializes the system's basic runtime environment and provides user feedback through UART output.

**Detailed Description:**

#### 1. Screen Initialization

The function starts by clearing the UART terminal screen using:

```c
uart_cls();
```

This ensures that the kernel output starts from a clean display after boot.

#### 2. Welcome Message

Next, a versioned welcome message is printed to the console:

```c
uart_printf("Novix RISC-V 64 OS, (c) NovixManiac, Version 0.0.1\n\n");
```

This identifies the running OS and confirms successful control transfer from the bootloader.

#### 3. Boot Feedback

The message "Booting ..." is printed using:

```c
uart_puts("Booting ...\n");
```

This provides immediate user feedback that the kernel startup process has begun.

#### 4. UART Input Test

The kernel performs a basic UART input test by calling:

```c
getc_test();
```

This test prompts the user to type a key and echoes it back to verify both UART transmission and reception functionality.

#### 5. Infinite Loop

Finally, the kernel enters an infinite loop:

```c
for (;;);
```

This keeps the kernel running indefinitely, preventing control from returning to the bootloader and maintaining the system in an operational state.

**Summary of `kernel_main()`:**

The `kernel_main()` function is the central initialization point for the Novix kernel. It demonstrates successful boot, performs a UART diagnostic, and transitions the system into its idle operational state.

---

## Summary

These functions provide:
- Core C library equivalents for the Novix kernel.
- Deterministic behavior and no dynamic memory usage.
- Strict buffer safety for low-level environments.
- SBI interface for supervisor-to-machine mode communication.
- Comprehensive UART module for I/O, debugging, and logging.

**Tip:**  
These utilities form the foundation for higher-level kernel modules like UART logging, ELF loading, system calls, and timer-based scheduling. Understanding them ensures you can safely manipulate data structures without relying on standard libraries.

---
