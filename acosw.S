.text
.globl acosw
#if defined(__APPLE__)
#else
.type  acosw, @function
#endif
#if defined(__i386__) || defined(__x86_64__)
.intel_syntax noprefix
#endif
acosw:
/*
    extern void acosw(aco_t* from_co, aco_t* to_co);

    struct aco_t {
        void*  reg[X];
        // ...
    }
     
    reference:
        https://github.com/hjl-tools/x86-psABI/wiki/X86-psABI

    pitfall:
        http://man7.org/linux/man-pages/man7/signal.7.html
        http://man7.org/linux/man-pages/man2/sigaltstack.2.html

        > $ man 7 signal
        > ...
        > By default, the signal handler is invoked on the normal process 
        > stack.   It  is  possible  to arrange that the signal handler 
        > uses an alternate stack; see sigaltstack(2) for a discussion of 
        > how to do this and when it might be useful.
        > ...

        This is a BUG example: 
            https://github.com/Tencent/libco/blob/v1.0/coctx_swap.S#L27

    proof of correctness:
        https://github.com/hnes/libaco

    mxcsr & fpu:
        fnstcw * m2byte
            Store FPU control word to m2byte without checking for 
            pending unmasked floating-point exceptions.
        
        fldcw m2byte
            Load FPU control word from m2byte.

        stmxcsr m32
            Store contents of MXCSR register to m32

        ldmxcsr m32
            Load MXCSR register from m32.
*/
/*
    0x00             -->               0xff
    eip esp ebp edi esi ebx fpucw16 mxcsr32
    0   4   8   c   10  14  18      1c
*/
#ifdef __i386__
    mov     eax,DWORD PTR [esp+0x4]     // from_co
    mov     edx,DWORD PTR [esp]         // retaddr
    lea     ecx,[esp+0x4]               // esp
    mov     DWORD PTR [eax+0x8],ebp     //<ebp
    mov     DWORD PTR [eax+0x4],ecx     //<esp
    mov     DWORD PTR [eax+0x0],edx     //<retaddr
    mov     DWORD PTR [eax+0xc],edi     //<edi
    mov     ecx,DWORD PTR [esp+0x8]     // to_co
    mov     DWORD PTR [eax+0x10],esi    //<esi
    mov     DWORD PTR [eax+0x14],ebx    //<ebx
#ifndef ACO_CONFIG_SHARE_FPU_MXCSR_ENV
    fnstcw  WORD  PTR [eax+0x18]        //<fpucw
    stmxcsr DWORD PTR [eax+0x1c]        //<mxcsr
#endif
    mov     edx,DWORD PTR [ecx+0x4]     //>esp
    mov     ebp,DWORD PTR [ecx+0x8]     //>ebp
    mov     eax,DWORD PTR [ecx+0x0]     //>retaddr
    mov     edi,DWORD PTR [ecx+0xc]     //>edi
    mov     esi,DWORD PTR [ecx+0x10]    //>esi
    mov     ebx,DWORD PTR [ecx+0x14]    //>ebx
#ifndef ACO_CONFIG_SHARE_FPU_MXCSR_ENV
    fldcw   WORD  PTR     [ecx+0x18]        //>fpucw
    ldmxcsr DWORD PTR     [ecx+0x1c]        //>mxcsr
#endif
    xor     ecx,ecx
    mov     esp,edx
    xor     edx,edx
    jmp     eax
#elif __x86_64__
/*
    0x00                  -->                  0xff
    r12 r13 r14 r15 rip rsp rbx rbp fpucw16 mxcsr32
    0   8   10  18  20  28  30  38  40      44
*/
    // rdi - from_co | rsi - to_co
    mov     rdx,QWORD PTR [rsp]      // retaddr
    lea     rcx,[rsp+0x8]            // rsp
    mov     QWORD PTR [rdi+0x0], r12
    mov     QWORD PTR [rdi+0x8], r13
    mov     QWORD PTR [rdi+0x10],r14
    mov     QWORD PTR [rdi+0x18],r15
    mov     QWORD PTR [rdi+0x20],rdx // retaddr
    mov     QWORD PTR [rdi+0x28],rcx // rsp
    mov     QWORD PTR [rdi+0x30],rbx
    mov     QWORD PTR [rdi+0x38],rbp
#ifndef ACO_CONFIG_SHARE_FPU_MXCSR_ENV
    fnstcw  WORD PTR  [rdi+0x40]
    stmxcsr DWORD PTR [rdi+0x44]
#endif
    mov     r12,QWORD PTR [rsi+0x0]
    mov     r13,QWORD PTR [rsi+0x8]
    mov     r14,QWORD PTR [rsi+0x10]
    mov     r15,QWORD PTR [rsi+0x18]
    mov     rax,QWORD PTR [rsi+0x20] // retaddr
    mov     rcx,QWORD PTR [rsi+0x28] // rsp
    mov     rbx,QWORD PTR [rsi+0x30]
    mov     rbp,QWORD PTR [rsi+0x38]
#ifndef ACO_CONFIG_SHARE_FPU_MXCSR_ENV
    fldcw   WORD PTR      [rsi+0x40]
    ldmxcsr DWORD PTR     [rsi+0x44]
#endif
    mov     rsp,rcx
    jmp     rax
#elif defined(__riscv) && (__riscv_xlen == 64)
/*
    RISC-V 64-bit context layout:
    ra  sp  s0  s1  s2  s3  s4  s5  s6  s7  s8  s9  s10 s11
    0   8   10  18  20  28  30  38  40  48  50  58  60  68
    fs0 fs1 fs2 fs3 fs4 fs5 fs6 fs7 fs8 fs9 fs10 fs11 fcsr
    70  78  80  88  90  98  a0  a8  b0  b8  c0   c8   d0
*/
    // a0 - from_co | a1 - to_co
    sd   ra,  0x00(a0)
    sd   sp,  0x08(a0)
    sd   s0,  0x10(a0)
    sd   s1,  0x18(a0)
    sd   s2,  0x20(a0)
    sd   s3,  0x28(a0)
    sd   s4,  0x30(a0)
    sd   s5,  0x38(a0)
    sd   s6,  0x40(a0)
    sd   s7,  0x48(a0)
    sd   s8,  0x50(a0)
    sd   s9,  0x58(a0)
    sd   s10, 0x60(a0)
    sd   s11, 0x68(a0)
#ifndef ACO_CONFIG_SHARE_FPU_MXCSR_ENV
    fsd  fs0,  0x70(a0)
    fsd  fs1,  0x78(a0)
    fsd  fs2,  0x80(a0)
    fsd  fs3,  0x88(a0)
    fsd  fs4,  0x90(a0)
    fsd  fs5,  0x98(a0)
    fsd  fs6,  0xa0(a0)
    fsd  fs7,  0xa8(a0)
    fsd  fs8,  0xb0(a0)
    fsd  fs9,  0xb8(a0)
    fsd  fs10, 0xc0(a0)
    fsd  fs11, 0xc8(a0)
    frcsr t0
    sw   t0,   0xd0(a0)
#endif
    ld   ra,  0x00(a1)
    ld   sp,  0x08(a1)
    ld   s0,  0x10(a1)
    ld   s1,  0x18(a1)
    ld   s2,  0x20(a1)
    ld   s3,  0x28(a1)
    ld   s4,  0x30(a1)
    ld   s5,  0x38(a1)
    ld   s6,  0x40(a1)
    ld   s7,  0x48(a1)
    ld   s8,  0x50(a1)
    ld   s9,  0x58(a1)
    ld   s10, 0x60(a1)
    ld   s11, 0x68(a1)
#ifndef ACO_CONFIG_SHARE_FPU_MXCSR_ENV
    fld  fs0,  0x70(a1)
    fld  fs1,  0x78(a1)
    fld  fs2,  0x80(a1)
    fld  fs3,  0x88(a1)
    fld  fs4,  0x90(a1)
    fld  fs5,  0x98(a1)
    fld  fs6,  0xa0(a1)
    fld  fs7,  0xa8(a1)
    fld  fs8,  0xb0(a1)
    fld  fs9,  0xb8(a1)
    fld  fs10, 0xc0(a1)
    fld  fs11, 0xc8(a1)
    lw   t0,   0xd0(a1)
    fscsr t0
#endif
    jr   ra
#else
    #error "platform not support"
#endif

.globl aco_save_fpucw_mxcsr
#if defined(__APPLE__)
#else
.type  aco_save_fpucw_mxcsr, @function
#endif
#if defined(__i386__) || defined(__x86_64__)
.intel_syntax noprefix
#endif
aco_save_fpucw_mxcsr:
#ifdef __i386__
    mov     eax,DWORD PTR [esp+0x4]     // ptr
    fnstcw  WORD PTR  [eax]
    stmxcsr DWORD PTR [eax+0x4] 
    ret
#elif __x86_64__
    fnstcw  WORD PTR  [rdi]
    stmxcsr DWORD PTR [rdi+0x4]
    ret
#elif defined(__riscv) && (__riscv_xlen == 64)
    frcsr a1
    sw   a1, 0(a0)
    ret
#else
    #error "platform not support"
#endif

#if defined(__APPLE__)
.globl _abort
.globl _aco_funcp_protector
#else
.globl abort
.globl aco_funcp_protector
#endif

.globl aco_funcp_protector_asm
#if defined(__APPLE__)
#else
.type  aco_funcp_protector_asm, @function
#endif
#if defined(__i386__) || defined(__x86_64__)
.intel_syntax noprefix
#endif
aco_funcp_protector_asm:
#ifdef __i386__
            and     esp,0xfffffff0
    #if defined(__APPLE__)
            call    _aco_funcp_protector
            call    _abort
    #else
        #if defined(__pic__) || defined(__PIC__)
            call    aco_funcp_protector@PLT
            call    abort@PLT
        #else
            call    aco_funcp_protector
            call    abort
        #endif
    #endif
            ret
#elif __x86_64__
            and     rsp,0xfffffffffffffff0
    #if defined(__APPLE__)
            call    _aco_funcp_protector
            call    _abort
    #else
        #if defined(__pic__) || defined(__PIC__)
            call    aco_funcp_protector@PLT
            call    abort@PLT
        #else
            call    aco_funcp_protector
            call    abort
        #endif
    #endif
            ret
#elif defined(__riscv) && (__riscv_xlen == 64)
            andi    sp, sp, -16
    #if defined(__pic__) || defined(__PIC__)
            call    aco_funcp_protector@plt
            call    abort@plt
    #else
            call    aco_funcp_protector
            call    abort
    #endif
            ret
#else
    #error "platform not support"
#endif
