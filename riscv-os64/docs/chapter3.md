# Chapter 3: Understanding the Boot Process and Control Flow

## Overview

This chapter explains how a RISC-V kernel boots, the role of the linker script, and the complete control flow from QEMU startup to executing kernel code.

---

## Table of Contents

1. [Quick Start: Build and Run](#quick-start-build-and-run)
2. [Control Flow Diagram](#control-flow-diagram)
3. [The Role of kernel.ld](#the-role-of-kernelld)
4. [Build Time vs Runtime](#build-time-vs-runtime)
5. [Memory Layout](#memory-layout)
6. [Understanding Memory Regions: Stack, BSS, and Heap](#understanding-memory-regions-stack-bss-and-heap)
7. [Detailed Execution Flow](#detailed-execution-flow)
8. [How QEMU Loads the Kernel](#how-qemu-loads-the-kernel)
9. [Key Components](#key-components)
10. [Build System](#build-system)
11. [Running the Kernel](#running-the-kernel)
12. [RISC-V Privilege Modes](#risc-v-privilege-modes)
13. [Summary](#summary)
14. [References and further reading](#references-and-further-reading)
15. [Next Steps](#next-steps)

---

## Quick Start: Build and Run

Build with Zig and boot in QEMU:

```
./run.sh
```

What you should see:

```
OpenSBI v0.9
...
Domain0 Next Address: 0x0000000080200000
Domain0 Next Mode   : S-mode
...
hello world!
```

Tips:
- If you don’t see “hello world!”, ensure `zig` is installed and `run.sh` passes `-Wl,--entry=boot` and `-T kernel.ld`.
- Exit QEMU with Ctrl+A then X (or Ctrl+C if running without `-nographic`).

---

## Control Flow Diagram

```
1. QEMU Starts
   ↓
2. OpenSBI loads at 0x80000000
   ↓
3. OpenSBI initializes hardware
   ↓
4. OpenSBI reads kernel.elf header
   ↓
5. kernel.ld determines memory layout
   ↓
6. OpenSBI jumps to entry point (boot function)
   ↓
7. boot() sets up stack
   ↓
8. boot() jumps to kernel_main()
   ↓
9. kernel_main() prints "hello world!"
   ↓
10. Infinite loop
```

---

## The Role of kernel.ld

### What is a Linker Script?

A linker script (`kernel.ld`) is a blueprint that tells the linker how to organize compiled code and data in memory. It defines:

- **Where** code and data are placed in memory
- **What order** sections appear in the binary
- **Entry point** - which function runs first
- **Memory regions** - stack, heap, free RAM locations

### When is kernel.ld Used?

**⚠️ Important: kernel.ld is used at BUILD TIME, not RUNTIME**

The linker script is processed during the linking phase of compilation, before the kernel ever runs.

---

## Build Time vs Runtime

### BUILD TIME (Compilation & Linking)

When you run `./run.sh`, here's what happens:

```bash
zig cc ... -T kernel.ld -o bin/kernel.elf boot/boot.c kernel/kernel.c
```

**Step 1: Compilation Phase**
```
boot.c    → compiler → boot.o (object file)
kernel.c  → compiler → kernel.o (object file)
```

**Step 2: Linking Phase (kernel.ld is used here)**

The linker reads `kernel.ld` and:

1. Sets the entry point:
   ```ld
   ENTRY(boot)
   ```

2. Positions code at specific addresses:
   ```ld
   . = 0x80200000;           # Start kernel here
   __kernel_base = .;
   
   .text : {
       KEEP(*(.text.boot));  # boot() goes first
       *(.text .text.*);     # rest of code follows
   }
   ```

3. Allocates memory regions:
   ```ld
   .bss : ALIGN(4) {
       __bss = .;
       *(.bss .bss.* .sbss .sbss.*);
       __bss_end = .;
   }
   
   __stack_bottom = .;
   . += 128 * 1024;          # 128 KB stack
   __stack_top = .;
   ```

**Output:** `bin/kernel.elf` with:
- Entry point = address of `boot()`
- Code starting at 0x80200000
- Symbols like `__stack_top`, `__bss`, etc. defined

---

### RUNTIME (Execution in QEMU)

**Step 1: QEMU Starts**
```bash
qemu-system-riscv64 -machine virt -kernel bin/kernel.elf -bios default
```

- `qemu-system-riscv64` - 64-bit RISC-V emulator
- `-machine virt` - Generic RISC-V virtual machine with UART, interrupts, etc.
- `-bios default` - Use built-in OpenSBI firmware
- `-kernel bin/kernel.elf` - Our kernel binary

**Step 2: OpenSBI Firmware Loads**

OpenSBI (Supervisor Binary Interface) is the M-mode firmware:
- Loads at `0x80000000` (RISC-V reset vector)
- Initializes platform (interrupts, timers, UART, etc.)
- Provides runtime services to the kernel
- Located at: `/usr/share/qemu/opensbi-riscv64-generic-fw_dynamic.bin`

**Step 3: OpenSBI Loads Kernel**

OpenSBI:
1. Reads `bin/kernel.elf` ELF headers
2. Finds the entry point (set by `ENTRY(boot)` in kernel.ld)
3. Loads kernel code to `0x80200000`
4. Jumps to the entry point

**Step 4: boot() Executes**

```c
extern char __stack_top[];

__attribute__((section(".text.boot")))
__attribute__((naked))
void boot(void) {
    __asm__ __volatile__(
        "mv sp, %[stack_top]\n"     // Set stack pointer
        "j kernel_main\n"            // Jump to kernel_main
        :
        : [stack_top] "r" (__stack_top)  // From kernel.ld
    );
}
```

- `__stack_top` is defined in kernel.ld
- `section(".text.boot")` ensures this code is first
- Sets up the stack pointer (sp register)
- Jumps to `kernel_main()`

**Step 5: kernel_main() Runs**

```c
void kernel_main() {
    puts("hello world!\n");
    for (;;);  // Infinite loop
}
```

---

## Memory Layout

Here's how kernel.ld organizes memory:

```
Address         Section              Description
─────────────────────────────────────────────────────────────
0x80000000  ┌─────────────────┐
            │   OpenSBI       │    M-mode firmware (100 KB)
            │   (firmware)    │
            │                 │
0x80200000  ├─────────────────┤    ← __kernel_base (from kernel.ld)
            │                 │    ← ENTRY(boot) starts here
            │ .text.boot      │    boot() function
            │                 │
            ├─────────────────┤
            │ .text           │    kernel_main() and other functions
            │                 │    All executable code
            │                 │
            ├─────────────────┤
            │ .rodata         │    Read-only data
            │                 │    "hello world!\n" string
            │                 │
            ├─────────────────┤
            │ .data           │    Initialized global variables
            │                 │
            ├─────────────────┤
            │ .bss            │    Uninitialized globals (zeroed)
            │                 │    __bss to __bss_end
            ├─────────────────┤
            │                 │    ← __stack_bottom
            │ Stack           │    128 KB stack space
            │   (grows down)  │    for function calls
            │                 │    ← __stack_top
            ├─────────────────┤
            │                 │    ← __free_ram
            │ Free RAM        │    64 MB of free memory
            │                 │    for kernel use
            │                 │    ← __free_ram_end
            ├─────────────────┤
            │                 │    ← __heap_start
            │ Heap            │    32 MB for dynamic allocation
            │   (grows up)    │    malloc/free would use this
            │                 │    ← __heap_end
            └─────────────────┘
```

---

## Understanding Memory Regions: Stack, BSS, and Heap

### The Stack

**What it is:**
- A region of memory that grows **downward** (from high to low addresses)
- Used for **automatic/local variables** and **function calls**
- Managed automatically by the compiler
- Fast allocation/deallocation (just move a pointer)

**What it stores:**
```c
void function(int param) {        // param goes on stack
    int local_var = 42;           // local_var goes on stack
    char buffer[100];             // buffer goes on stack
    function2();                  // return address goes on stack
}
```

**How the stack works:**

```
High Address (e.g., __stack_top = 0x80220000)
    ↓
    │ Stack grows DOWN ↓
    │
    ├─────────────────┐
    │ function2()     │  ← Current function
    │ - local vars    │
    │ - parameters    │
    ├─────────────────┤
    │ return address  │  ← Where to go when function2() returns
    ├─────────────────┤
    │ function()      │  ← Calling function
    │ - local_var     │
    │ - buffer[100]   │
    │ - param         │
    ├─────────────────┤
    │ return address  │
    ├─────────────────┤
    │ kernel_main()   │  ← First function
    └─────────────────┘
         ↓
    Stack Pointer (SP) - points to top of stack
    ↓
Low Address (__stack_bottom)
```

**Stack Frame Structure:**
```
    Before function call          After function call
    ┌─────────────────┐          ┌─────────────────┐
    │                 │          │ Return Address  │ ← Where to return
    │                 │          ├─────────────────┤
    │                 │          │ Saved Registers │ ← Save caller's regs
    │                 │          ├─────────────────┤
    │                 │          │ Parameters      │ ← Function arguments
    │ Stack           │          ├─────────────────┤
    │                 │          │ Local Variables │ ← int x, char buf[]
    └─────────────────┘          ├─────────────────┤
         ↑ SP                    │                 │
                                      ↑ SP (moved down)
```

**In our kernel:**
```c
// From kernel.ld:
. = ALIGN(4);
__stack_bottom = .;
. += 128 * 1024;        // 128 KB stack
__stack_top = .;

// From boot.c:
void boot(void) {
    __asm__ __volatile__(
        "mv sp, %[stack_top]\n"     // Set stack pointer to top
        "j kernel_main\n"
        : : [stack_top] "r" (__stack_top)
    );
}
```

**Stack overflow example:**
```c
void bad_function() {
    char huge_buffer[1024 * 1024];  // 1 MB - won't fit in 128 KB stack!
    // STACK OVERFLOW! Will corrupt other memory
}

void recursive_overflow() {
    recursive_overflow();  // Infinite recursion = stack overflow
}
```

**Characteristics:**
- ✅ **Fast:** Just move stack pointer
- ✅ **Automatic:** Compiler manages allocation/deallocation
- ✅ **Scoped:** Variables disappear when function returns
- ❌ **Limited size:** Fixed size (128 KB in our kernel)
- ❌ **Can't return:** Local variables die with function

---

### The BSS Section

**What BSS means:**
- **B**lock **S**tarted by **S**ymbol
- Or: **B**etter **S**ave **S**pace
- Historical term from assembly language

**What it is:**
- Memory for **uninitialized global** and **static variables**
- Not stored in the ELF file (saves disk space!)
- **Automatically zeroed** before program starts
- Read-write memory region

**What it stores:**
```c
// These go in BSS (uninitialized):
int global_var;                    // Uninitialized global → BSS
static char buffer[1024];          // Uninitialized static → BSS
static int count;                  // Uninitialized static → BSS

// These DO NOT go in BSS:
int initialized_var = 42;          // Initialized → .data section
const int constant = 100;          // Constant → .rodata section
void func() {
    int local_var;                 // Local → stack
}
```

**BSS vs .data vs .rodata:**

```c
// .rodata (read-only data) - Can't be modified
const char* message = "Hello";     // String literal is read-only
const int MAX = 100;               // Constant value

// .data (initialized read-write data)
int global_initialized = 42;       // Initialized global
static int counter = 1;            // Initialized static

// .bss (uninitialized data - zeroed at boot)
int global_uninitialized;          // Uninitialized global = 0
static char buffer[1024];          // Uninitialized static = all zeros
```

**In our kernel:**
```c
// From kernel.ld:
.bss : ALIGN(4) {
    __bss = .;                     // Mark start of BSS
    *(.bss .bss.* .sbss .sbss.*);  // Include all BSS sections
    __bss_end = .;                 // Mark end of BSS
}
```

**Why BSS exists - saves space:**

**Without BSS** (storing zeros in file):
```
kernel.elf size: 10 MB (includes 10 MB of zeros!)
Wasted disk space: 10 MB
```

**With BSS** (zeros not in file):
```
kernel.elf size: 100 KB (no zeros stored)
BSS section: 10 MB (will be zeroed at runtime)
Disk space saved: 9.9 MB!
```

**BSS initialization** (usually done by bootloader or kernel startup):
```c
void clear_bss(void) {
    extern char __bss[];
    extern char __bss_end[];
    
    // Zero out all BSS memory
    for (char* ptr = __bss; ptr < __bss_end; ptr++) {
        *ptr = 0;
    }
}
```

**Why BSS is automatically zero:**
- C standard requires uninitialized globals to be zero
- Bootloader or runtime zeros BSS before calling main
- OpenSBI may do this for us, or we do it in boot code

**Characteristics:**
- ✅ **Saves disk space:** Not stored in ELF file
- ✅ **Auto-zeroed:** Guaranteed to be 0 at program start
- ✅ **Global lifetime:** Lives entire program execution
- ✅ **Shared:** Accessible from all functions
- ❌ **Fixed size:** Determined at compile time
- ❌ **Not thread-safe:** Shared state (we'll handle this later)

---

### The Heap

**What it is:**
- A region of memory that grows **upward** (from low to high addresses)
- Used for **dynamic allocation** (`malloc`, `free` equivalents)
- Manually managed by programmer
- Flexible size - allocate exactly what you need

**What it's for:**
```c
// When you don't know size at compile time:
size_t n = get_user_input();
char* buffer = malloc(n);           // Allocate n bytes from heap

// For data that outlives a function:
struct data* create_data() {
    struct data* d = malloc(sizeof(struct data));
    d->value = 42;
    return d;                       // Can return heap memory safely!
}

// For large data structures:
int* huge_array = malloc(1000000 * sizeof(int));  // 4 MB on heap
```

**Complete memory map showing heap:**
```
Low Address
    ↓
0x80200000  ├─────────────────┐
            │ Code (.text)    │  Fixed at compile time
            ├─────────────────┤
            │ Data (.data)    │  Fixed at compile time
            ├─────────────────┤
            │ BSS (.bss)      │  Fixed at compile time, zeroed
            ├─────────────────┤
            │                 │
0x80220000  │ Stack ↓         │  Grows downward
            │                 │
            ├─────────────────┤
            │ Free RAM        │  64 MB unused
            ├─────────────────┤
            │                 │
0x84220000  │ Heap ↑          │  Grows upward (malloc here)
            │                 │
            └─────────────────┘
High Address
```

**In our kernel:**
```c
// From kernel.ld:
. = ALIGN(4096);
__heap_start = .;
. += 32 * 1024 * 1024;              // 32 MB heap
__heap_end = .;
```

**How malloc/free work (simplified):**
```c
// Simple heap allocator structure
struct block {
    size_t size;          // Size of this block
    int is_free;          // 1 if free, 0 if allocated
    struct block* next;   // Next block in list
};

void* malloc(size_t size) {
    // Find free block big enough
    struct block* b = find_free_block(size);
    if (!b) {
        // No free block, allocate new one from heap
        b = extend_heap(size);
    }
    b->is_free = 0;
    return (void*)(b + 1);  // Return memory after header
}

void free(void* ptr) {
    if (!ptr) return;
    
    struct block* b = (struct block*)ptr - 1;
    b->is_free = 1;
    
    // Coalesce with adjacent free blocks
    coalesce_free_blocks();
}
```

**Heap fragmentation:**
```
Initial heap: [            32 MB free space            ]

After some allocations and frees:
[Used 1MB][Free 5MB][Used 2MB][Free 10MB][Used 3MB][Free 11MB]
          ↑                    ↑                     ↑
         Free                 Free                  Free

Problem: Can't allocate 15 MB even though 26 MB is free!
         (fragmented into smaller pieces)
```

**Heap vs Stack example:**
```c
// Stack allocation - temporary, automatic
void process_small_file() {
    char buffer[1024];              // Stack: fast, automatic cleanup
    read_file(buffer, 1024);
    process(buffer);
    // buffer automatically freed when function returns
}

// Heap allocation - dynamic, manual
void process_large_file(size_t size) {
    char* buffer = malloc(size);    // Heap: runtime size
    if (!buffer) {
        return;                     // Out of memory!
    }
    read_file(buffer, size);
    process(buffer);
    free(buffer);                   // Must manually free!
}
```

**Memory leaks (forgetting to free):**
```c
void leak_memory() {
    for (int i = 0; i < 1000; i++) {
        char* buf = malloc(1024);   // Allocate 1 KB
        // ... use buf ...
        // Oops! Forgot to free(buf)
    }
    // Lost 1 MB of memory!
}

void correct_usage() {
    for (int i = 0; i < 1000; i++) {
        char* buf = malloc(1024);   // Allocate 1 KB
        // ... use buf ...
        free(buf);                  // Free it!
    }
    // No memory lost
}
```

**Characteristics:**
- ✅ **Flexible:** Allocate any size at runtime
- ✅ **Survives:** Memory persists until explicitly freed
- ✅ **Large:** Can be much bigger than stack (32 MB for us)
- ✅ **Shareable:** Can return pointers from functions
- ❌ **Slower:** More complex allocation/deallocation
- ❌ **Manual:** Must call free() or memory leaks
- ❌ **Fragmentation:** Memory can become fragmented
- ❌ **Errors:** Use-after-free, double-free bugs possible

---

### Complete Memory Map with All Regions

Here's how everything fits together in our kernel:

```
Address         Section          Type        Size      Purpose
──────────────────────────────────────────────────────────────────
0x80000000  ┌─────────────────┐
            │   OpenSBI       │  Firmware   100 KB    M-mode runtime
            │                 │
0x80200000  ├─────────────────┤  ← __kernel_base
            │ .text.boot      │  Code       ~210 B    boot() function
            │ .text           │  Code                 kernel_main(), etc.
0x802000D2  ├─────────────────┤
            │ .rodata         │  Read-Only  ~220 B    "hello world!\n"
            │                 │  Data                 Constants
0x802001AE  ├─────────────────┤
            │ .data           │  Data       varies    int x = 42;
            │                 │                       Initialized globals
            ├─────────────────┤  ← __bss
            │ .bss            │  BSS        varies    int buf[1024];
            │ (zeroed)        │                       Uninitialized globals
            ├─────────────────┤  ← __bss_end, __stack_bottom
            │                 │
            │ Stack ↓         │  Stack      128 KB    Local variables
            │ (grows down)    │                       Function calls
            │                 │  ← SP (stack pointer)
0x80220000  ├─────────────────┤  ← __stack_top, __free_ram
            │                 │
            │ Free RAM        │  Free       64 MB     Reserved for future
            │                 │
0x84220000  ├─────────────────┤  ← __free_ram_end, __heap_start
            │                 │
            │ Heap ↑          │  Heap       32 MB     malloc() memory
            │ (grows up)      │                       Dynamic allocation
            │                 │
0x86220000  └─────────────────┘  ← __heap_end
```

**Memory region purposes:**

| Region | Usage | Example |
|--------|-------|---------|
| **.text** | Executable code | `boot()`, `kernel_main()`, `puts()` |
| **.rodata** | Constants, strings | `"hello world!\n"`, `const int MAX = 100` |
| **.data** | Initialized globals | `int counter = 0;` |
| **.bss** | Uninitialized globals | `int buffer[1024];` |
| **Stack** | Locals, function calls | `int x; func();` |
| **Free RAM** | Reserved, unused | Future page tables, buffers |
| **Heap** | Dynamic allocation | `malloc()`, `free()` |

---

### In this build: exact addresses and sizes

The following values are from the current compiled ELF and linker symbols:

- Loaded footprint (ELF LOAD segments):
    - .text: 210 bytes at 0x80200000
    - .rodata: 220 bytes at 0x802000D4
    - Total spanned: 0x80200000..0x802001AF (~432 bytes)
- BSS: size 0 in this build (no uninitialized globals)
    - __bss = __bss_end = 0x802001B0
- Stack (128 KiB):
    - __stack_bottom = 0x802001B0
    - __stack_top    = 0x802201B0 (grows downward)
- Free RAM (64 MiB):
    - __free_ram     = 0x80221000
    - __free_ram_end = 0x84221000
- Heap (32 MiB):
    - __heap_start   = 0x84221000
    - __heap_end     = 0x86221000 (grows upward)

Note: The diagrams above are schematic. This section reflects measured addresses for this exact build.

### Growth and collision scenarios

- Stack grows down from __stack_top toward __stack_bottom. If it goes past __stack_bottom, it will start overwriting static regions below (BSS/.data/.rodata/.text) — that’s stack overflow corruption.
- BSS is part of the static image and does not grow at runtime.
- Heap grows up from __heap_start toward __heap_end. If it exceeds __heap_end, it will overwrite whatever follows that region — also corruption. In our layout the heap is placed after a 64 MiB free RAM block, so it won’t collide with BSS unless the layout is changed.
- The Free RAM block is simply a reserved range you can manage (e.g., as a page/frame allocator). It doesn’t move on its own.

Practical limits right now are fixed by `kernel.ld`: 128 KiB stack, 64 MiB free RAM, 32 MiB heap. The actual ELF-loaded bytes near 0x80200000 are small (~432 bytes) and do not change at runtime.

---

### When to Use Each Region

**Use Stack when:**
- ✅ Small, temporary data
- ✅ Size known at compile time
- ✅ Automatic cleanup desired
- ✅ Fast allocation needed

```c
void parse_line() {
    char line[256];     // Stack: temporary, fixed size, fast
    int count = 0;      // Stack: temporary
    // Automatically freed when function returns
}
```

**Use BSS/Global when:**
- ✅ Data shared across functions
- ✅ Data lives entire program lifetime
- ✅ Zero initialization is fine
- ✅ State that must persist

```c
// At file scope:
static char log_buffer[8192];   // BSS: shared, persistent, zeroed
static int boot_time;           // BSS: global state
```

**Use .data when:**
- ✅ Global data with specific initial value
- ✅ Configuration that shouldn't be zero

```c
// At file scope:
int max_processes = 256;        // .data: initialized non-zero
struct config default_config = {...};  // .data: complex initialization
```

**Use Heap when:**
- ✅ Size unknown at compile time
- ✅ Data must outlive function
- ✅ Very large allocations
- ✅ Variable number of items

```c
void load_file(const char* filename) {
    size_t size = get_file_size(filename);
    char* buffer = malloc(size);    // Heap: runtime size
    read_file(buffer, size);
    process(buffer);
    free(buffer);                   // Manual cleanup
}
```

---

### Memory Region Comparison Table

| Aspect | Stack | BSS | .data | Heap |
|--------|-------|-----|-------|------|
| **Growth** | Down (↓) | Fixed | Fixed | Up (↑) |
| **Speed** | Very fast | N/A | N/A | Slower |
| **Lifetime** | Function scope | Program | Program | Manual |
| **Size** | Fixed (128 KB) | Compile time | Compile time | Runtime (32 MB max) |
| **Management** | Automatic | Auto-zeroed | Auto-init | Manual (malloc/free) |
| **Use for** | Locals, calls | Uninitialized globals | Initialized globals | Dynamic alloc |
| **Cleanup** | Automatic | Never | Never | Manual (free) |
| **In ELF file** | No | No (saves space) | Yes | No |
| **Initial value** | Undefined | Zero | As specified | Undefined |
| **Example** | `int x;` in func | `int buf[100];` global | `int n = 42;` global | `malloc(100)` |

---

### Practical Code Examples

**Stack example:**
```c
void process_data() {
    // All these go on stack:
    int count = 0;              // 4 bytes
    char buffer[256];           // 256 bytes
    struct point {
        int x, y;
    } p = {10, 20};             // 8 bytes
    
    do_something(count, buffer);
    
    // When function returns:
    // - count, buffer, p are destroyed
    // - Stack space is reclaimed
    // - 268 bytes freed instantly
}
```

**BSS example:**
```c
// At top of file (global scope)
static char packet_buffer[4096];  // BSS: zeroed at boot
static int request_count;         // BSS: starts at 0

void handle_packet(void* data, size_t size) {
    // packet_buffer available to all functions
    // request_count persists between calls
    request_count++;
    memcpy(packet_buffer, data, size);
    process_packet(packet_buffer, size);
}
```

**Heap example (when we implement malloc):**
```c
struct process {
    char* name;
    int pid;
    struct process* next;
};

struct process* create_process(const char* name) {
    // Allocate from heap - persists after function returns
    struct process* p = malloc(sizeof(struct process));
    if (!p) return NULL;  // Out of memory
    
    p->name = malloc(strlen(name) + 1);
    if (!p->name) {
        free(p);
        return NULL;
    }
    
    strcpy(p->name, name);
    p->pid = next_pid++;
    p->next = NULL;
    
    return p;  // OK! Heap memory survives function return
}

void destroy_process(struct process* p) {
    if (!p) return;
    free(p->name);   // Must manually free name
    free(p);         // Must manually free struct
}
```

---

## Detailed Execution Flow

### 1. QEMU Boot Sequence

```
Power On → QEMU loads OpenSBI at 0x80000000
         → CPU starts executing at 0x80000000 (M-mode)
```

### 2. OpenSBI Initialization

OpenSBI performs:
- Hardware detection
- Interrupt controller setup (PLIC)
- Timer setup (CLINT)
- UART initialization
- Memory protection (PMP)

Console output:
```
OpenSBI v0.9
Platform Name       : riscv-virtio,qemu
Platform HART Count : 1
...
Domain0 Next Address: 0x0000000080200000  ← Will jump here
Domain0 Next Mode   : S-mode              ← Supervisor mode
```

### 3. Kernel Loading

**Important: QEMU loads the kernel, not OpenSBI!**

QEMU handles all the work of parsing and loading the kernel **before** the CPU even starts:

1. QEMU reads the `-kernel bin/kernel.elf` argument
2. QEMU parses the ELF file format
3. QEMU loads kernel sections into emulated RAM at the correct addresses
4. QEMU passes the entry point address to OpenSBI
5. OpenSBI just jumps to that address

**The kernel is already in memory when OpenSBI starts!**

See the detailed explanation in the section: [How QEMU Loads the Kernel](#how-qemu-loads-the-kernel)

OpenSBI then:
1. Switches to S-mode (Supervisor mode)
2. Sets mepc register to 0x80200000 (entry point)
3. Executes `mret` to jump to the kernel

### 4. Boot Function

Location: `boot/boot.c`

```c
extern char __stack_top[];  // Symbol from kernel.ld

__attribute__((section(".text.boot")))  // Goes in .text.boot section
__attribute__((naked))                  // No function prologue/epilogue
void boot(void) {
    __asm__ __volatile__(
        "mv sp, %[stack_top]\n"     // sp = __stack_top
        "j kernel_main\n"            // jump to kernel_main
        :
        : [stack_top] "r" (__stack_top)
    );
}
```

**What happens:**
1. CPU executes first instruction at `0x80200000` (boot function)
2. Stack pointer (sp) is set to `__stack_top` (defined in kernel.ld)
3. Unconditional jump to `kernel_main()`

### 5. Kernel Main

Location: `kernel/kernel.c`

```c
#define UART0_BASE 0x10000000UL
#define UART0_THR (*(volatile unsigned char *)(UART0_BASE + 0x00))
#define UART0_LSR (*(volatile unsigned char *)(UART0_BASE + 0x05))

void kernel_main() {
    puts("hello world!\n");  // Write to UART
    for (;;);                 // Infinite loop - kernel runs forever
}
```

**What happens:**
1. `puts()` writes characters to UART at `0x10000000`
2. Each character appears on console
3. Enters infinite loop (normal for a kernel)
4. Waits for interrupts or events (in more advanced kernels)

---

## How QEMU Loads the Kernel

### The Question

**How does OpenSBI know where the kernel.elf is located?**

### The Answer

**It doesn't! QEMU does all the work.**

When you run:
```bash
qemu-system-riscv64 -kernel bin/kernel.elf -bios default
```

Here's what actually happens:

### Step-by-Step Process

```
┌─────────────────────────────────────────────────────┐
│ 1. Your Computer (Host)                             │
│    $ qemu-system-riscv64 -kernel bin/kernel.elf     │
└────────────────┬────────────────────────────────────┘
                 │
                 ↓
┌─────────────────────────────────────────────────────┐
│ 2. QEMU (Before Starting CPU)                       │
│    - Reads bin/kernel.elf                           │
│    - Parses ELF header                              │
│    - Entry point = 0x80200000                       │
│    - Loads .text section to 0x80200000              │
│    - Loads .rodata section to 0x802000d4            │
│    - Creates device tree with kernel info           │
└────────────────┬────────────────────────────────────┘
                 │
                 ↓
┌─────────────────────────────────────────────────────┐
│ 3. Emulated RAM (0x80000000 - 0xA0000000)           │
│                                                      │
│  0x80000000: ┌────────────────┐                     │
│              │  OpenSBI       │  Loaded by QEMU     │
│              │  (from -bios)  │                     │
│  0x80200000: ├────────────────┤                     │
│              │  Your Kernel   │  Loaded by QEMU     │
│              │  (from -kernel)│  from kernel.elf    │
│              └────────────────┘                     │
└────────────────┬────────────────────────────────────┘
                 │
                 ↓
┌─────────────────────────────────────────────────────┐
│ 4. QEMU Starts CPU                                  │
│    - PC (Program Counter) = 0x80000000              │
│    - a0 = 0 (hart ID)                               │
│    - a1 = address of device tree                    │
│    - Mode = M-mode                                  │
└────────────────┬────────────────────────────────────┘
                 │
                 ↓
┌─────────────────────────────────────────────────────┐
│ 5. OpenSBI Executes (M-mode at 0x80000000)          │
│    void fw_dynamic_main(unsigned long a0,           │
│                         unsigned long a1) {         │
│        // a0 = hart ID                              │
│        // a1 = device tree address                  │
│                                                      │
│        init_platform();                             │
│                                                      │
│        // QEMU told us: next_addr = 0x80200000      │
│        unsigned long next_addr = 0x80200000;        │
│        unsigned long next_mode = PRV_S;             │
│                                                      │
│        // Jump to kernel in S-mode                  │
│        mepc = next_addr;                            │
│        mret;  // → 0x80200000 in S-mode             │
│    }                                                 │
└────────────────┬────────────────────────────────────┘
                 │
                 ↓
┌─────────────────────────────────────────────────────┐
│ 6. Your Kernel Executes (S-mode at 0x80200000)      │
│    void boot(void) {                                │
│        // Set stack pointer                         │
│        // Jump to kernel_main                       │
│    }                                                 │
└─────────────────────────────────────────────────────┘
```

### Understanding ELF Format

**ELF (Executable and Linkable Format)** is the binary format for executables on Linux/Unix.

**ELF Header Structure:**
```c
// Simplified ELF header
struct elf_header {
    uint32_t magic;           // 0x7f 'E' 'L' 'F'
    uint8_t  class;           // 32-bit or 64-bit
    uint8_t  endian;          // Little or big endian
    // ... other fields ...
    uint64_t entry_point;     // Address where execution starts
    uint64_t program_headers; // Offset to program headers
    // ... more fields ...
};

// Program header tells where to load data
struct program_header {
    uint32_t type;            // LOAD, DYNAMIC, etc.
    uint64_t offset;          // Offset in file
    uint64_t vaddr;           // Virtual address to load at
    uint64_t paddr;           // Physical address (0x80200000 for us)
    uint64_t filesz;          // Size in file
    uint64_t memsz;           // Size in memory
    uint32_t flags;           // R/W/X permissions
    // ...
};
```

### Inspecting Your Kernel ELF

You can view the ELF information using `readelf`:

**View ELF header:**
```bash
$ readelf -h bin/kernel.elf

ELF Header:
  Magic:   7f 45 4c 46 02 01 01 00 00 00 00 00 00 00 00 00 
  Class:                             ELF64
  Data:                              2's complement, little endian
  Version:                           1 (current)
  OS/ABI:                            UNIX - System V
  ABI Version:                       0
  Type:                              EXEC (Executable file)
  Machine:                           RISC-V
  Version:                           0x1
  Entry point address:               0x80200000  ← OpenSBI jumps here!
  Start of program headers:          64 (bytes into file)
  Start of section headers:          8984 (bytes into file)
  Flags:                             0x5, RVC, double-float ABI
  Size of this header:               64 (bytes)
  Size of program headers:           56 (bytes)
  Number of program headers:         5
  Size of section headers:           64 (bytes)
  Number of section headers:         17
  Section header string table index: 15
```

**Key information:**
- **Entry point address: 0x80200000** - This is where execution starts
- **Machine: RISC-V** - Architecture type
- **Type: EXEC** - Executable file (not relocatable)
- **Flags: RVC, double-float ABI** - RISC-V compressed instructions, double-precision floating point

**View program headers (load sections):**
```bash
$ readelf -l bin/kernel.elf

Elf file type is EXEC (Executable file)
Entry point 0x80200000
There are 5 program headers, starting at offset 64

Program Headers:
  Type           Offset             VirtAddr           PhysAddr
                 FileSiz            MemSiz              Flags  Align
  LOAD           0x0000000000001000 0x0000000080200000 0x0000000080200000
                 0x00000000000000d2 0x00000000000000d2  R E    0x1000
  LOAD           0x00000000000010d4 0x00000000802000d4 0x00000000802000d4
                 0x00000000000000dc 0x00000000000000dc  R      0x1000
  GNU_EH_FRAME   0x00000000000010e4 0x00000000802000e4 0x00000000802000e4
                 0x000000000000002c 0x000000000000002c  R      0x4
  GNU_STACK      0x0000000000000000 0x0000000000000000 0x0000000000000000
                 0x0000000000000000 0x0000000001000000  RW     0x0
  RISCV_ATTRIBUT 0x00000000000016a1 0x0000000000000000 0x0000000000000000
                 0x0000000000000068 0x0000000000000068  R      0x1

 Section to Segment mapping:
  Segment Sections...
   00     .text 
   01     .rodata .eh_frame_hdr .eh_frame 
   02     .eh_frame_hdr 
   03     
   04     .riscv.attributes
```

**Understanding the program headers:**

**First LOAD segment (executable code):**
- **Type:** LOAD - Must be loaded into memory
- **Offset:** 0x1000 - Starts at byte 4096 in the file
- **PhysAddr:** 0x0000000080200000 - Load to this physical address
- **FileSiz:** 0xd2 (210 bytes) - Size in the file
- **MemSiz:** 0xd2 (210 bytes) - Size in memory
- **Flags:** R E - Readable and Executable
- **Contains:** .text section (your code: boot(), kernel_main(), etc.)

**Second LOAD segment (read-only data):**
- **Type:** LOAD
- **PhysAddr:** 0x00000000802000d4 - Right after code
- **FileSiz:** 0xdc (220 bytes)
- **Flags:** R - Read-only
- **Contains:** .rodata section ("hello world!\n" string and other constants)

**What QEMU does with this:**
1. Reads first LOAD segment from file offset 0x1000
2. Copies 210 bytes to RAM address 0x80200000
3. Reads second LOAD segment from file offset 0x10d4
4. Copies 220 bytes to RAM address 0x802000d4
5. Sets entry point to 0x80200000
6. Starts CPU execution

### How QEMU Communicates with OpenSBI

QEMU passes information to OpenSBI through:

**1. Device Tree Blob (DTB)**
```c
// When OpenSBI starts:
// a0 = hart ID (hardware thread ID, usually 0)
// a1 = Device Tree Blob address

// Device tree contains:
chosen {
    bootargs = "";
    linux,initrd-start = <0x0>;
    linux,initrd-end = <0x0>;
    // QEMU includes kernel entry point info
};
```

**2. OpenSBI Firmware Interface**
```c
struct fw_dynamic_info {
    unsigned long magic;
    unsigned long version;
    unsigned long next_addr;   // 0x80200000 (kernel entry)
    unsigned long next_mode;   // PRV_S (S-mode)
    unsigned long options;
    unsigned long boot_hart;
};
```

### Alternative Loading Methods

**Without `-kernel` flag:**

**Method 1: Embedded in firmware**
```bash
# Kernel compiled into OpenSBI
qemu-system-riscv64 -bios opensbi-with-kernel.bin
```

**Method 2: Manual loader**
```bash
# Load binary to specific address
qemu-system-riscv64 -device loader,file=kernel.bin,addr=0x80200000
```

**Method 3: Real hardware**
On actual hardware, a bootloader (like U-Boot) would:
1. Read kernel from SD card / flash / network
2. Parse the ELF file
3. Load sections to RAM
4. Jump to entry point

### Summary

**Key Points:**

1. **QEMU parses the ELF file** before starting the CPU
2. **QEMU loads the kernel into RAM** at the addresses specified in the ELF program headers
3. **QEMU passes the entry point** (0x80200000) to OpenSBI via device tree
4. **OpenSBI doesn't parse ELF** - it just jumps to the address QEMU provides
5. **The kernel is already in memory** when OpenSBI executes `mret`

**The `-kernel` flag is a convenience feature** - QEMU does all the hard work of ELF parsing and loading. On real hardware, you'd need a proper bootloader to do this.

---

## Key Components

### 1. Linker Script Symbols

These symbols are defined in `kernel.ld` and can be used in C code:

```c
extern char __kernel_base[];    // Start of kernel
extern char __stack_top[];      // Top of stack
extern char __stack_bottom[];   // Bottom of stack
extern char __bss[];            // Start of BSS
extern char __bss_end[];        // End of BSS
extern char __heap_start[];     // Start of heap
extern char __heap_end[];       // End of heap
```

**Usage in code:**
```c
// Clear BSS section (uninitialized globals)
char *bss = __bss;
while (bss < __bss_end) {
    *bss++ = 0;
}
```

### 2. Section Attributes

Control which section code/data goes into:

```c
// Put function in .text.boot section (first in binary)
__attribute__((section(".text.boot")))
void boot(void) { ... }

// Put data in specific section
__attribute__((section(".data.config")))
struct config_t kernel_config = { ... };
```

### 3. OpenSBI Services

OpenSBI provides services to the kernel (SBI calls):

```c
// Example: Console output via SBI
#define SBI_CONSOLE_PUTCHAR 1

void sbi_console_putchar(char ch) {
    register unsigned long a7 asm("a7") = SBI_CONSOLE_PUTCHAR;
    register unsigned long a0 asm("a0") = ch;
    asm volatile ("ecall" : : "r"(a7), "r"(a0));
}
```

### 4. Memory-Mapped I/O

Devices are accessed via memory addresses:

```c
// UART registers
#define UART0_BASE 0x10000000
#define UART0_THR  (UART0_BASE + 0x00)  // Transmit Holding Register
#define UART0_LSR  (UART0_BASE + 0x05)  // Line Status Register

// Write a character
*(volatile char *)UART0_THR = 'A';

// Check if ready to transmit
if (*(volatile char *)UART0_LSR & 0x20) {
    // Ready!
}
```

---

## Build System

### The Complete Build Command

Our kernel is built with this command:

```bash
zig cc -std=c11 -O2 -g -Wall -Wextra \
    -fno-stack-protector -ffreestanding -nostdlib \
    -mcmodel=medany -Iinclude -I../include \
    -Wl,--entry=boot \
    -target riscv64-freestanding \
    -T kernel.ld \
    -o bin/kernel.elf \
    boot/boot.c \
    kernel/kernel.c
```

Let's break down every single flag and understand what it does:

---

### Compiler: Zig vs Traditional Toolchains

**Why Zig?**
```bash
zig cc        # Zig's C compiler (wraps Clang)
```

Zig provides:
- ✅ Built-in cross-compilation (no separate toolchain needed)
- ✅ Target RISC-V without building GCC
- ✅ Simpler setup and faster compilation
- ✅ Better error messages
- ✅ Same LLVM backend as Clang

**Traditional Alternative:**
```bash
riscv64-unknown-elf-gcc  # Requires building entire GNU toolchain
# or
clang --target=riscv64-unknown-elf  # Requires LLVM with RISC-V support
```

---

### C Language Standard

```bash
-std=c11
```

**What it does:**
- Use the C11 standard (ISO/IEC 9899:2011)
- Enables C11 features like `_Static_assert`, `_Alignas`, etc.

**Why c11 and not c17/c23?**
- C11 is widely supported and stable
- Provides modern features without cutting-edge complexity
- Good balance for kernel development

**Example C11 features we might use:**
```c
_Static_assert(sizeof(void*) == 8, "Must be 64-bit");
_Alignas(16) char buffer[256];  // Align to 16 bytes
```

---

### Optimization Level

```bash
-O2
```

**What it does:**
- Optimization level 2 (out of 0, 1, 2, 3, s, fast)
- Enables most optimization passes
- Good balance between speed and code size
- Doesn't enable aggressive optimizations that might break code

**Optimization levels:**
- `-O0` - No optimization (fastest compile, slowest code, best debugging)
- `-O1` - Basic optimization
- `-O2` - Moderate optimization ← **We use this**
- `-O3` - Aggressive optimization (might increase code size)
- `-Os` - Optimize for size
- `-Ofast` - Aggressive, may break standards compliance

**Why -O2?**
- Good performance without excessive compile time
- Safer than -O3 for kernel code
- Maintains code structure for debugging

**What -O2 enables:**
- Function inlining
- Dead code elimination
- Constant folding
- Loop optimizations
- Register allocation optimization

---

### Debug Information

```bash
-g
```

**What it does:**
- Generate debug symbols in DWARF format
- Allows using GDB to debug the kernel
- Maps machine code back to C source lines
- Adds symbol names to functions and variables

**Without -g:**
```bash
(gdb) bt
#0  0x0000000080200010 in ?? ()
#1  0x0000000080200020 in ?? ()
```

**With -g:**
```bash
(gdb) bt
#0  kernel_main () at kernel/kernel.c:23
#1  boot () at boot/boot.c:10
```

**Debug levels:**
- `-g` or `-g2` - Standard debug info (what we use)
- `-g1` - Minimal debug info
- `-g3` - Maximum debug info (includes macro definitions)

**Trade-off:**
- Increases binary size
- No runtime performance impact
- Can be stripped later with `strip` command

---

### Warning Flags

```bash
-Wall -Wextra
```

**-Wall (Warn All):**
Enables common warnings (despite the name, not ALL warnings):
- Uninitialized variables
- Unused variables
- Missing return statements
- Implicit function declarations
- Comparison between signed/unsigned
- Format string issues

**-Wextra (Warn Extra):**
Enables additional useful warnings:
- Unused parameters
- Comparison of signed and unsigned
- Uninitialized variables in constructors
- Missing field initializers in structs

**Example warnings caught:**
```c
// -Wall catches this
int x;
return x;  // Warning: 'x' is used uninitialized

// -Wextra catches this
void func(int a, int b) {
    return a;  // Warning: unused parameter 'b'
}
```

**Why use warnings?**
- Catch bugs early
- Enforce good coding practices
- Prevent undefined behavior

**Other useful warning flags (not used here):**
```bash
-Werror          # Treat warnings as errors
-Wpedantic       # Strict ISO C compliance
-Wconversion     # Warn on implicit type conversions
```

---

### Freestanding Environment

```bash
-ffreestanding
```

**What it does:**
- Tell compiler we're in a "freestanding" environment
- No hosted C library (no libc)
- Only basic language features available
- Compiler won't assume standard library functions exist

**Freestanding vs Hosted:**

**Hosted environment (normal programs):**
```c
#include <stdio.h>
#include <stdlib.h>

int main() {
    printf("Hello\n");    // Standard library available
    malloc(100);          // Memory functions available
    return 0;
}
```

**Freestanding environment (kernel):**
```c
// No #include <stdio.h> - doesn't exist!
// No #include <stdlib.h> - doesn't exist!

void kernel_main() {
    // Must implement our own functions
    puts("Hello\n");      // We implement this
    // No malloc() - must implement our own
    for (;;);             // Only language features
}
```

**What's available in freestanding:**
- Basic types: `int`, `char`, `void*`, etc.
- Control flow: `if`, `for`, `while`, `switch`
- Operators: `+`, `-`, `*`, `/`, `&`, `|`, etc.
- Minimal headers: `<stdint.h>`, `<stddef.h>`, `<stdbool.h>`

**What's NOT available:**
- No `printf()`, `malloc()`, `free()`
- No `memcpy()`, `strlen()`, `strcpy()`
- No file I/O, networking, threading
- No system calls (we ARE the system!)

---

### Stack Protection

```bash
-fno-stack-protector
```

**What it does:**
- Disable stack canaries (stack smashing protection)
- Normally, compiler adds "canaries" to detect buffer overflows

**What stack protection normally does:**
```c
void function() {
    unsigned long canary = RANDOM_VALUE;  // Added by compiler
    char buffer[100];
    // ... use buffer ...
    if (canary != RANDOM_VALUE)           // Added by compiler
        __stack_chk_fail();               // Requires runtime support
}
```

**Why disable it?**
- Requires runtime library (`__stack_chk_fail`, `__stack_chk_guard`)
- We don't have a runtime library in kernel
- Would cause undefined reference errors
- We'll implement our own security measures later

**Trade-off:**
- Less automatic protection
- Must be careful with buffers
- Will add manual bounds checking

---

### Standard Library

```bash
-nostdlib
```

**What it does:**
- Don't link against the standard C library (libc)
- Don't link startup files (`crt0.o`, `crti.o`, `crtn.o`)
- We're completely on our own

**What standard library normally provides:**
- `printf`, `scanf`, `malloc`, `free`
- `memcpy`, `memset`, `strlen`, `strcpy`
- `fopen`, `fread`, `fwrite`
- System call wrappers: `open`, `read`, `write`, `close`

**Why -nostdlib?**
- Standard library depends on an operating system
- We ARE the operating system
- Standard library would call system calls that don't exist yet
- We'll implement our own replacements

**What we must provide:**
```c
// We must implement these ourselves
void* memcpy(void* dst, const void* src, size_t n);
void* memset(void* s, int c, size_t n);
size_t strlen(const char* s);
// etc.
```

---

### Memory Model

```bash
-mcmodel=medany
```

**What it does:**
- Use "medium any" code model for RISC-V
- Determines how addresses are generated in code

**RISC-V Code Models:**

1. **medlow (Medium Low):**
   - Code and data within [-2GB, +2GB] of address 0
   - Uses absolute addressing
   - Not suitable for kernel at 0x80200000

2. **medany (Medium Any):** ← **We use this**
   - Code and data within [-2GB, +2GB] of PC (program counter)
   - Uses PC-relative addressing
   - Works at any address
   - Perfect for kernels

**Why medany for kernels?**
```asm
# medlow (won't work for us):
lui  a0, %hi(0x80200000)    # Load upper immediate
addi a0, a0, %lo(variable)  # Absolute address

# medany (what we use):
auipc a0, %pcrel_hi(variable)  # Add upper immediate to PC
addi  a0, a0, %pcrel_lo(variable)  # PC-relative address
```

**Benefits:**
- Position independent code
- Works at our kernel address (0x80200000)
- Can be relocated if needed

---

### Include Directories

```bash
-Iinclude -I../include
```

**What it does:**
- `-I` adds directories to search for header files
- `-Iinclude` → look in `riscv-os64/include/`
- `-I../include` → look in parent's include directory

**Include search order:**
```c
#include "kernel.h"    // 1. Current directory
                        // 2. -Iinclude
                        // 3. -I../include

#include <stdint.h>    // 1. -Iinclude
                        // 2. -I../include
                        // 3. System includes (compiler's)
```

**Why multiple include directories?**
- Organize headers by component
- Share common headers across modules
- Separate project headers from system headers

---

### Linker Flags

```bash
-Wl,--entry=boot
```

**What it does:**
- `-Wl,` passes following argument to the linker
- `--entry=boot` sets entry point to `boot` function

**Without this flag:**
```bash
ld.lld: warning: cannot find entry symbol _start; defaulting to 0x0
```

**With this flag:**
```bash
Entry point: boot (at address 0x80200000)
```

**Why necessary?**
- Linker expects entry point called `_start` by default
- We call ours `boot` instead
- Must explicitly tell linker

**Alternative approaches:**
```c
// Method 1: Rename function (not preferred)
void _start(void) { ... }

// Method 2: Use linker script (we also do this)
ENTRY(boot)  /* in kernel.ld */

// Method 3: Use linker flag (what we do)
-Wl,--entry=boot
```

---

### Target Architecture

```bash
-target riscv64-freestanding
```

**What it does:**
- Cross-compile for RISC-V 64-bit architecture
- Freestanding environment (no OS)

**Target triple format:**
```
<arch>-<vendor>-<os>-<environment>
riscv64-unknown-linux-gnu     # RISC-V Linux
riscv64-freestanding          # RISC-V bare metal (us)
x86_64-pc-linux-gnu           # x86_64 Linux
arm-none-eabi                 # ARM bare metal
```

**What this enables:**
- RISC-V instruction set
- 64-bit addressing
- No OS-specific features
- Correct calling conventions
- Proper register usage

**RISC-V features used:**
- RV64G (64-bit general purpose)
  - RV64I: Base integer instructions
  - M: Multiplication/division
  - A: Atomic operations
  - F: Single-precision floating point
  - D: Double-precision floating point
  - Zicsr: Control and status registers

---

### Linker Script

```bash
-T kernel.ld
```

**What it does:**
- `-T` specifies custom linker script
- Use `kernel.ld` to control memory layout

**What kernel.ld defines:**
- Entry point: `ENTRY(boot)`
- Load address: `. = 0x80200000`
- Section order: `.text.boot` first, then `.text`, `.rodata`, etc.
- Memory regions: stack, heap, free RAM
- Symbols: `__stack_top`, `__bss`, etc.

**Without -T:**
```bash
# Linker uses default script
# Code might be at wrong address
# Sections in random order
# No custom symbols
```

**With -T kernel.ld:**
```bash
# Precise control over layout
# Code at exactly 0x80200000
# boot() function is first
# All our symbols defined
```

See previous sections for detailed kernel.ld explanation.

---

### Output File

```bash
-o bin/kernel.elf
```

**What it does:**
- `-o` specifies output file name
- Create `bin/kernel.elf` as the result

**File format: ELF (Executable and Linkable Format)**
- Standard binary format on Unix/Linux
- Contains code, data, and metadata
- Includes section headers, program headers
- QEMU can parse and load it directly

---

### Input Files

```bash
boot/boot.c \
kernel/kernel.c
```

**What happens:**
1. **Compile boot.c:**
   ```bash
   boot.c → [preprocess] → [compile] → [assemble] → boot.o
   ```

2. **Compile kernel.c:**
   ```bash
   kernel.c → [preprocess] → [compile] → [assemble] → kernel.o
   ```

3. **Link together:**
   ```bash
   boot.o + kernel.o → [link with kernel.ld] → bin/kernel.elf
   ```

---

### Complete Build Process

Here's what happens step by step:

```
1. Preprocessing
   ├─ Expand #include directives
   ├─ Process #define macros
   ├─ Handle #if/#ifdef conditionals
   └─ Remove comments

2. Compilation
   ├─ Parse C code into AST (Abstract Syntax Tree)
   ├─ Type checking and semantic analysis
   ├─ Optimization passes (-O2)
   └─ Generate RISC-V assembly code

3. Assembly
   ├─ Convert assembly to machine code
   ├─ Create object files (.o)
   └─ Generate relocation information

4. Linking
   ├─ Combine boot.o and kernel.o
   ├─ Resolve symbol references
   ├─ Apply linker script (kernel.ld)
   ├─ Set entry point (boot)
   ├─ Create program headers
   └─ Generate final ELF binary
```

---

### Build Script (run.sh)

Complete build script with all components:

```bash
#!/bin/bash
set -xue  # Exit on error, print commands, error on undefined vars
clear

QEMU=qemu-system-riscv64

# Using Zig compiler
ZIG=~/zig/zig
TARGET=riscv64-freestanding
CFLAGS="-std=c11 -O2 -g -Wall -Wextra \
    -fno-stack-protector -ffreestanding -nostdlib \
    -mcmodel=medany -Iinclude -I../include"
LDFLAGS="-Wl,--entry=boot"

# Create output directory
mkdir -p bin
rm -f bin/kernel.elf bin/kernel.map

echo "=== Build kernel ==="
$ZIG cc $CFLAGS $LDFLAGS \
    -target $TARGET \
    -T kernel.ld \
    -o bin/kernel.elf \
    boot/boot.c \
    kernel/kernel.c

echo "=== Start QEMU ==="
$QEMU -machine virt \
      -m 512M \
      -nographic \
      -bios sbi/opensbi-riscv64-generic-fw_dynamic.bin \
      -kernel bin/kernel.elf \
      --no-reboot
```

---

### Summary of All Flags

| Flag | Purpose | Why We Need It |
|------|---------|----------------|
| `-std=c11` | C11 standard | Modern C features |
| `-O2` | Optimization level 2 | Good performance |
| `-g` | Debug symbols | Enable debugging with GDB |
| `-Wall -Wextra` | Enable warnings | Catch bugs early |
| `-fno-stack-protector` | No stack canaries | No runtime support available |
| `-ffreestanding` | Freestanding environment | No standard library |
| `-nostdlib` | Don't link libc | We are the OS |
| `-mcmodel=medany` | PC-relative addressing | Works at 0x80200000 |
| `-Iinclude` | Include directory | Find header files |
| `-Wl,--entry=boot` | Set entry point | Start at boot() |
| `-target riscv64-freestanding` | Cross-compile | RISC-V 64-bit |
| `-T kernel.ld` | Linker script | Control memory layout |
| `-o bin/kernel.elf` | Output file | Final binary |

---

## Running the Kernel

```bash
qemu-system-riscv64 \
    -machine virt \                                # Generic RISC-V virtual machine
    -m 512M \                                      # 512 MB RAM
    -nographic \                                   # No graphical display
    -bios sbi/opensbi-riscv64-generic-fw_dynamic.bin \  # Project firmware
    -kernel bin/kernel.elf \                       # Our kernel
    --no-reboot                                    # Don't reboot on kernel panic
```

Note: You can also use the system-provided firmware with:

```bash
-bios default
```

**Expected Output:**
```
OpenSBI v0.9
   ____                    _____ ____ _____
  / __ \                  / ____|  _ \_   _|
...
Boot HART ID              : 0
Boot HART Domain          : root
...
hello world!
```

**To exit:** Press `Ctrl+A` then `x`, or `Ctrl+C`

---

## RISC-V Privilege Modes

RISC-V defines different privilege levels (modes) for security and isolation. Think of them like security clearance levels - higher privilege can access more hardware resources.

### The Four Privilege Modes

```
Highest Privilege
      ↓
┌─────────────────┐
│   M-Mode        │  Machine Mode (Privilege Level 3)
│   (Machine)     │  Full hardware access, highest privilege
└─────────────────┘  Examples: OpenSBI firmware, bootloader
      ↓
┌─────────────────┐
│   H-Mode        │  Hypervisor Mode (Privilege Level 2)
│   (Hypervisor)  │  Optional: For virtualization
└─────────────────┘  Examples: KVM, Xen hypervisors
      ↓
┌─────────────────┐
│   S-Mode        │  Supervisor Mode (Privilege Level 1)
│   (Supervisor)  │  Operating system kernel
└─────────────────┘  Examples: Linux, your kernel
      ↓
┌─────────────────┐
│   U-Mode        │  User Mode (Privilege Level 0)
│   (User)        │  User applications
└─────────────────┘  Examples: Shell, programs, apps
      ↓
Lowest Privilege
```

---

### 1. M-Mode (Machine Mode) - Privilege Level 3

**Highest privilege level - complete hardware control**

**Purpose:**
- First code that runs after reset
- Hardware initialization
- Provides runtime services to lower privilege levels
- Handles machine-level exceptions

**What it can do:**
- ✅ Access ALL hardware registers
- ✅ Configure interrupts and exceptions
- ✅ Set up memory protection (PMP - Physical Memory Protection)
- ✅ Manage all CSRs (Control and Status Registers)
- ✅ Execute any instruction
- ✅ Access all memory (no restrictions)

**Examples:**
- **OpenSBI** (what we use) - provides SBI services
- **U-Boot** - bootloader
- **Bare-metal firmware**

**In our system:**
```
OpenSBI runs in M-mode
  ↓
Loads kernel at 0x80200000
  ↓
Switches to S-mode
  ↓
Jumps to kernel entry point
```

**M-mode CSRs (examples):**
```c
mstatus  - Machine status register
mtvec    - Machine trap vector
mepc     - Machine exception PC
mcause   - Machine exception cause
mie      - Machine interrupt enable
mip      - Machine interrupt pending
```

---

### 2. S-Mode (Supervisor Mode) - Privilege Level 1

**Operating system privilege level**

**Purpose:**
- Run operating system kernel
- Manage virtual memory (page tables)
- Handle system calls
- Manage processes and scheduling

**What it can do:**
- ✅ Configure virtual memory (SATP register)
- ✅ Handle supervisor-level interrupts/exceptions
- ✅ Execute privileged instructions (subset)
- ✅ Access supervisor CSRs
- ❌ Cannot access M-mode CSRs
- ❌ Cannot configure PMP (physical memory protection)

**Examples:**
- **Linux kernel** (RISC-V)
- **FreeBSD kernel**
- **Your Novix kernel** (this is where your kernel runs!)

**In our system:**
```c
void kernel_main() {  // Runs in S-mode
    puts("hello world!\n");
    for (;;);
}
```

**S-mode CSRs (examples):**
```c
sstatus  - Supervisor status register
stvec    - Supervisor trap vector
sepc     - Supervisor exception PC
scause   - Supervisor exception cause
satp     - Supervisor address translation (page tables)
```

**To call M-mode services from S-mode:**
```c
// Use ECALL instruction (environment call)
// This traps to M-mode (OpenSBI)
void sbi_console_putchar(char ch) {
    register unsigned long a7 asm("a7") = 1;  // SBI function ID
    register unsigned long a0 asm("a0") = ch;
    asm volatile ("ecall" : : "r"(a7), "r"(a0));  // Trap to M-mode
}
```

---

### 3. H-Mode (Hypervisor Mode) - Privilege Level 2

**Optional mode for virtualization**

**Purpose:**
- Run hypervisors (virtual machine monitors)
- Manage multiple guest operating systems
- Provide hardware virtualization support

**What it can do:**
- ✅ Create and manage virtual machines
- ✅ Multiplex hardware between guest OSes
- ✅ Intercept guest OS privileged operations
- ✅ Manage two-stage address translation

**Examples:**
- **KVM** (Kernel Virtual Machine)
- **Xen hypervisor**
- **QEMU with KVM**

**Status:**
- Optional extension (not all RISC-V CPUs have it)
- Ratified in 2021
- Most embedded RISC-V chips don't include it

**Use case:**
```
┌─────────────────────────────────┐
│      Hypervisor (H-mode)        │
├──────────────┬──────────────────┤
│ Guest OS 1   │   Guest OS 2     │  (Both in VS-mode)
│  (Linux)     │   (FreeBSD)      │
├──────────────┼──────────────────┤
│ User App 1   │   User App 2     │  (Both in VU-mode)
└──────────────┴──────────────────┘
```

---

### 4. U-Mode (User Mode) - Privilege Level 0

**Lowest privilege - user applications**

**Purpose:**
- Run untrusted user programs
- Isolate applications from each other
- Protect kernel from user code

**What it can do:**
- ✅ Execute normal instructions
- ✅ Access memory granted by kernel
- ❌ Cannot execute privileged instructions
- ❌ Cannot access CSRs
- ❌ Cannot access other processes' memory
- ❌ Cannot access hardware directly

**To do privileged operations:**
```c
// User program makes system call
// This traps to S-mode kernel
int main() {
    write(1, "Hello\n", 6);  // System call
    //   ↓
    // ECALL instruction
    //   ↓
    // Trap to S-mode kernel
    //   ↓
    // Kernel handles write()
}
```

**Examples:**
- Shell (bash, zsh)
- Text editors
- Web browsers
- Your applications

---

## Mode Transitions

### How to Switch Modes

```
Higher → Lower: Use MRET, SRET instructions
Lower → Higher: Use ECALL, exceptions, interrupts

         M-Mode (OpenSBI)
           ↑        ↓
        ECALL     MRET
           ↓        ↑
         S-Mode (Kernel)
           ↑        ↓
        ECALL     SRET
           ↓        ↑
         U-Mode (User Apps)
```

### Example: Boot Sequence

```c
// 1. CPU starts in M-mode
void opensbi_main() {  // M-mode
    // Initialize hardware
    setup_interrupts();
    setup_pmp();
    
    // Load kernel to 0x80200000
    load_kernel();
    
    // Switch to S-mode
    mstatus &= ~MSTATUS_MPP;  // Clear previous privilege
    mstatus |= MSTATUS_MPP_S; // Set to S-mode
    mepc = 0x80200000;         // Set return address
    mret;                      // Return to S-mode at mepc
}

// 2. Now in S-mode
void boot() {  // S-mode
    // Set up stack
    // Jump to kernel_main
}

void kernel_main() {  // S-mode
    puts("hello world!\n");
    // Create user process
    create_process();
    
    // Switch to U-mode
    sstatus &= ~SSTATUS_SPP;  // Set to U-mode
    sepc = user_program;       // Set return address
    sret;                      // Return to U-mode
}

// 3. Now in U-mode
int user_program() {  // U-mode
    // User code runs here
    write(1, "Hello from user!\n", 17);  // ECALL → S-mode
    return 0;
}
```

---

## Privilege Mode Bits

Modes are encoded in status registers:

**In mstatus (M-mode status):**
```
MPP (Machine Previous Privilege)
  11 = M-mode
  01 = S-mode
  00 = U-mode
```

**In sstatus (S-mode status):**
```
SPP (Supervisor Previous Privilege)
  1 = S-mode
  0 = U-mode
```

---

## Which Instructions Are Privileged?

### Available in ALL modes:
- Arithmetic: `add`, `sub`, `mul`, `div`
- Logic: `and`, `or`, `xor`
- Branches: `beq`, `bne`, `blt`
- Memory: `ld`, `sd`, `lw`, `sw`

### S-mode and above only:
- `sfence.vma` - Flush TLB
- `sret` - Return from S-mode trap
- CSR access to S-mode CSRs

### M-mode only:
- `mret` - Return from M-mode trap
- `wfi` - Wait for interrupt (configurable)
- CSR access to M-mode CSRs

---

## Real-World Example: System Call

```
User Program (U-mode)
  ↓
  printf("Hello\n");
  ↓
  libc converts to write() system call
  ↓
  ECALL instruction  ← Trap to S-mode
  ↓
Kernel (S-mode)
  ↓
  Handle write system call
  ↓
  Need to write to UART hardware
  ↓
  UART is protected, need M-mode
  ↓
  ECALL to SBI  ← Trap to M-mode
  ↓
OpenSBI (M-mode)
  ↓
  Write to UART hardware register
  ↓
  MRET  ← Return to S-mode
  ↓
Kernel (S-mode)
  ↓
  SRET  ← Return to U-mode
  ↓
User Program (U-mode)
  ↓
  Continue execution
```

---

## Privilege Modes Summary Table

| Mode | Level | Purpose | Can Access | Examples |
|------|-------|---------|------------|----------|
| M-mode | 3 | Firmware | Everything | OpenSBI, bootloader |
| H-mode | 2 | Hypervisor | Virtual machines | KVM, Xen (optional) |
| S-mode | 1 | OS Kernel | Virtual memory, processes | Linux, your kernel |
| U-mode | 0 | User apps | Granted memory only | Shell, programs |

---

## In Your Current Kernel

Right now, your kernel runs entirely in **S-mode**:

```c
// OpenSBI (M-mode) loads us and switches to S-mode
void boot(void) {  // S-mode starts here
    // Set stack
    // Jump to kernel_main
}

void kernel_main() {  // S-mode
    puts("hello world!\n");
    for (;;);  // Still in S-mode
}
```

**Future chapters will cover:**
- Creating U-mode processes
- System calls (U-mode → S-mode transitions)
- Using SBI calls (S-mode → M-mode transitions)
- Interrupt handling in different privilege modes

---

## Summary

- kernel.ld defines memory layout and symbols at build time; it does not run at boot.
- QEMU parses and loads the ELF from -kernel into RAM and tells OpenSBI the entry (0x80200000).
- OpenSBI initializes hardware in M-mode, drops to S-mode, and jumps to boot().
- boot() sets SP using __stack_top and jumps to kernel_main(), which prints to UART.
- Memory regions: .text/.rodata/.data/.bss (fixed), Stack (down), Free RAM, Heap (up).
- Build uses Zig as a cross C compiler with -ffreestanding, -nostdlib, -mcmodel=medany, and -Wl,--entry=boot.

---

## References and further reading

- Stephen Marz, “Writing an OS in Rust”: Chapter 1 — https://osblog.stephenmarz.com/ch1.html
- Stephen Marz, “Writing an OS in Rust”: Chapter 2 — https://osblog.stephenmarz.com/ch2.html

These chapters provide an excellent conceptual overview of RISC‑V boot, memory layout, and privilege modes. While our code is in C and uses Zig/Clang for compilation, the architectural explanations align closely.

---

## Next Steps

- Chapter 4: Memory Management
- Chapter 5: Interrupt Handling
- Chapter 6: System Calls and SBI Interface

---

**Author:** Novix Tutorial Series  
**Date:** October 18, 2025  
**Version:** 1.1
