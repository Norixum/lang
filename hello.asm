section .data
hello_str db "Hello, World", 10
hello_str.len equ $-hello_str

section .text
global _start
_start:
        mov rax, 1
        mov rdi, 1
        mov rsi, hello_str
        mov rdx, hello_str.len
        syscall

        mov rax, 60
        mov rdi, 0
        syscall

