package lang

import "core:fmt"
import "core:os"
import "core:strings"
import "core:mem"
import "core:unicode"

ELF_magic :: [4]u8 {0x7f, 'E', 'L', 'F'}
ELF_version :: 1

Bitness :: enum u8 {
    x32 = 1,
    x64 = 2,
}

Endianness :: enum u8 {
    Little = 1,
    Big    = 2,
}

OS_ABI :: enum u8 {
    System_V,
    HP_UX,
    NetBSD,
    Linux,
    GNU_Hurd,
    Solaris,
    AIX,
    IRIX,
    FreeBSD,
    Tru64,
    Novell_Modesto,
    OpenBsd,
    OpenVMS,
    NonStop_Kernel,
    AROS,
    FenixOS,
    Nuxi_CloudABI,
    Stratus_Technologies_OpenVOS,
}

Object_File_Type :: enum u16 {
    None,
    Rel,
    Exec,
    Dyn,
    Core,
    // There was some reserved ranges
}

ISA :: enum u16 {
    AMD_x86_64 = 0x3e,
}

ELF_Header :: struct #packed {
    magic: [4]u8,
    bitness: Bitness,
    endianness: Endianness,
    ei_version: u8,
    os_abi: OS_ABI,
    // abi_version - Linux kernel after at least 2.6
    // has no definition of it so it is ignored for
    // statically linked executables.
    _: [8]u8,
    type: Object_File_Type,
    machine: ISA,
    e_version: u32,
    entry: u64,
    phoff: u64,
    shoff: u64,
    flags: u32,
    ehsize: u16,
    phentsize: u16,
    phnum: u16,
    shentsize: u16,
    shnum: u16,
    shstrndx: u16,
}

create_elf_header :: proc() -> ELF_Header {
    return {
        magic = ELF_magic,
        bitness = .x64,
        endianness = .Little,
        ei_version = ELF_version,
        os_abi = .System_V,
        type = .Exec,
        machine = .AMD_x86_64,
        e_version = ELF_version,
        entry = 0x401000,
        phoff = size_of(ELF_Header),
        shoff = 0,
        flags = 0,
        ehsize = size_of(ELF_Header),
        phentsize = size_of(Program_Header),
        phnum = 1,
        shentsize = size_of(Section_Header),
        shnum = 0,
        shstrndx = 0,
    }
}

Segment_Type :: enum u32 {
    Null,
    Load,
    Dynamic,
    Interp,
    Note,
    Shlib,
    Phdr,
    Tls,
    // There was some reserved stuff
}

Segment_Flag :: enum u32 {
    Exec,
    Write,
    Read,
}

Program_Header :: struct #packed {
    type: Segment_Type,
    flags: bit_set[Segment_Flag; u32],
    offset: u64,
    vaddr: u64,
    paddr: u64,
    filesz: u64,
    memsz: u64,
    align: u64,
}

Section_Type :: enum u32 {
    Null,
    Progbits,
    Symtab,
    Strtab,
    Rela,
    Hash,
    Dynamic,
    Note,
    Nobits,
    Rel,
    Shlib,
    Dynsym,
    Init_Array,
    Fini_Array,
    Group,
    Symtab_Shndx,
    Num,
    // ...
}

Section_Flag :: enum u64 {
    Write,
    Alloc,
    Execinstr,
    Merge,
    Strings,
    Info_Link,
    Link_Order,
    OS_Nonconforming,
    Group,
    Tls,
    // ...
}

Section_Header :: struct #packed {
    name: u32,
    type: Section_Type,
    flags: bit_set[Section_Flag; u64],
    addr: u64,
    offset: u64,
    size: u64,
    link: u32,
    info: u32,
    addralign: u64,
    entsize: u64,
}

elf_hello_test :: proc() {
    file, err := os.open("test", {.Write, .Trunc, .Create})
    if err != nil {
        fmt.printfln("Can't create file: %v", err)
        os.exit(1)
    }
    defer os.close(file)

    header := create_elf_header()
    if _, err := os.write(file, mem.ptr_to_bytes(&header)); err != nil {
        fmt.printfln("Can't write to file: %v", err)
        os.exit(1)
    }

    text_header := Program_Header {
        type = .Load,
        flags = {.Exec, .Read},
        offset = 0x1000,
        vaddr = 0x401000,
        paddr = 0x401000,
        filesz = 44,
        memsz = 44,
        align = 0x1000,
    }

    if _, err := os.write(file, mem.ptr_to_bytes(&text_header)); err != nil {
        fmt.printfln("Can't write to file: %v", err)
        os.exit(1)
    }

    for _ in size_of(ELF_Header) + size_of(Program_Header)..<0x1000 {
        os.write(file, {0x00})
    }

    os.write(file, {0xb8, 0x01, 0x00, 0x00, 0x00}) // mov eax, 0x01
    os.write(file, {0xbf, 0x01, 0x00, 0x00, 0x00}) // mov edi, 0x01
    os.write(file, {0x48, 0xbe, 0x27, 0x10, 0x40, 0x00, 0x00, 0x00, 0x00, 0x00}) // movabs rsi, hello
    os.write(file, {0xba, 0x05, 0x00, 0x00, 0x00}) // mov edx, 0x05
    os.write(file, {0x0f, 0x05}) // syscall

    os.write(file, {0xb8, 0x3c, 0x00, 0x00, 0x00}) // mov eax, 0x3c
    os.write(file, {0xbf, 0x00, 0x00, 0x00, 0x00}) // mov edi, 0x00
    os.write(file, {0x0f, 0x05}) // syscall

    os.write(file, transmute([]u8)string("Hello"))

    // NOTE: Section headers needed only for linking

    // os.write(file, transmute([]u8)string(".text\x00"))
    // os.write(file, transmute([]u8)string(".shstrtab\x00"))

    // text_section_header := Section_Header {
    //     name = 0,
    //     type = .Progbits,
    //     flags = {.Alloc, .Execinstr},
    //     addr = 0x401000,
    //     offset = 0x1000,
    //     size = 44,
    //     link = 0,
    //     info = 0,
    //     addralign = 16, // why?
    //     entsize = 0,
    // }

    // if _, err := os.write(file, mem.ptr_to_bytes(&text_section_header)); err != nil {
    //     fmt.printfln("Can't write to file: %v", err)
    //     os.exit(1)
    // }

    // shstrtab_section_header := Section_Header {
    //     name = 6,
    //     type = .Strtab,
    //     flags = {},
    //     addr = 0,
    //     offset = 0x1000 + 44,
    //     size = 16,
    //     link = 0,
    //     info = 0,
    //     addralign = 1, // why?
    //     entsize = 0,
    // }

    // if _, err := os.write(file, mem.ptr_to_bytes(&shstrtab_section_header)); err != nil {
    //     fmt.printfln("Can't write to file: %v", err)
    //     os.exit(1)
    // }
}

print_usage :: proc() {
    fmt.println("Usage: lang <file>")
}

Token_Tag :: enum {
    Num,
    Add,
    Dot,
}

Token :: struct {
    tag: Token_Tag,
    as: struct #raw_union {
        num: int
    }
}

Lexer :: struct {
    content: string,
    next: int,
}

lexer_next :: proc(lexer: ^Lexer) -> (next: u8, ok: bool) {
    if lexer.next >= len(lexer.content) do return
    next = lexer.content[lexer.next]
    lexer.next += 1
    return next, true
}

lexer_peek :: proc(lexer: ^Lexer) -> (next: u8, ok: bool) {
    if lexer.next >= len(lexer.content) do return
    return lexer.content[lexer.next], true
}

lex_number :: proc(lexer: ^Lexer) -> (token: Token, ok: bool) {
    number: int
    for c in lexer_next(lexer) {
        if unicode.is_space(rune(c)) do break
        if !unicode.is_digit(rune(c)) do return

        number *= 10
        number += int(c - '0')
    }
    return {.Num, {num = number}}, true
}

lex :: proc(source: string) -> (tokens: [dynamic]Token, ok: bool) {
    lexer := Lexer {source, 0}
    for c in lexer_peek(&lexer) {
        if unicode.is_space(rune(c)) {
            _ = lexer_next(&lexer) or_else unreachable()
            continue
        }
        if unicode.is_digit(rune(c)) {
            token := lex_number(&lexer) or_return
            append(&tokens, token)
            continue
        }
        if c == '+' {
            _ = lexer_next(&lexer) or_else unreachable()
            append(&tokens, Token {.Add, {}})
            continue
        }
        if c == '.' {
            _ = lexer_next(&lexer) or_else unreachable()
            append(&tokens, Token {.Dot, {}})
            continue
        }

        fmt.printfln("Unknown symbol '%v'", rune(c))
        return
    }
    return tokens, true
}

load_source :: proc() -> (source: []u8, ok: bool) {
    if len(os.args) < 2 {
        print_usage()
        return
    }
    file_path := os.args[1]
    
    err: os.Error
    source, err = os.read_entire_file_from_path(file_path, context.allocator)
    if err != nil {
        fmt.printfln("Can't read file: %v", err)
        return
    }

    return source, true
}

Pop_r64_16 :: 0x58
Push_i8    :: 0x6a

RAX :: 0
RCX :: 1
RDX :: 2
RBX :: 3
RSP :: 4
RBP :: 5
RSI :: 6
RDI :: 7

generate_opcodes :: proc(tokens: []Token) -> [dynamic]u8 {
    opcodes: [dynamic]u8
    for token in tokens {
        switch token.tag {
        case .Num:
            assert(token.as.num < 256)
            append(&opcodes, Push_i8, u8(token.as.num))
        case .Add:
            append(&opcodes, Pop_r64_16 + RAX)
            append(&opcodes, Pop_r64_16 + RBX)
            rex_w :: u8(0x48)
            r: u8 = 0b11 << 6
            r |= RBX << 3
            r |= RAX
            // add rax, rbx
            append(&opcodes, rex_w, 0x01, r)
        case .Dot: unimplemented()
        case: unreachable()
        }
    }
    return opcodes
}

write_elf_file :: proc(opcodes: []u8) {
    file, err := os.open("output", {.Write, .Trunc, .Create})
    if err != nil {
        fmt.printfln("Can't create file: %v", err)
        os.exit(1)
    }
    defer os.close(file)

    header := ELF_Header {
        magic = ELF_magic,
        bitness = .x64,
        endianness = .Little,
        ei_version = ELF_version,
        os_abi = .System_V,
        type = .Exec,
        machine = .AMD_x86_64,
        e_version = ELF_version,
        entry = 0x401000,
        phoff = size_of(ELF_Header),
        shoff = 0,
        flags = 0,
        ehsize = size_of(ELF_Header),
        phentsize = size_of(Program_Header),
        phnum = 1,
        shentsize = size_of(Section_Header),
        shnum = 0,
        shstrndx = 0,
    }

    if _, err := os.write(file, mem.ptr_to_bytes(&header)); err != nil {
        fmt.printfln("Can't write to file: %v", err)
        os.exit(1)
    }

    text_header := Program_Header {
        type = .Load,
        flags = {.Exec, .Read},
        offset = 0x1000,
        vaddr = 0x401000,
        paddr = 0x401000,
        filesz = u64(len(opcodes)) + 12,
        memsz = u64(len(opcodes)) + 12,
        align = 0x1000,
    }

    if _, err := os.write(file, mem.ptr_to_bytes(&text_header)); err != nil {
        fmt.printfln("Can't write to file: %v", err)
        os.exit(1)
    }

    for _ in size_of(ELF_Header) + size_of(Program_Header)..<0x1000 {
        os.write(file, {0x00})
    }

    os.write(file, opcodes)

    os.write(file, {0xb8, 0x3c, 0x00, 0x00, 0x00}) // mov eax, 0x3c
    os.write(file, {0xbf, 0x00, 0x00, 0x00, 0x00}) // mov edi, 0x00
    os.write(file, {0x0f, 0x05}) // syscall
}

run :: proc() -> (ok: bool) {
    source := load_source() or_return
    tokens := lex(string(source)) or_return
    opcodes := generate_opcodes(tokens[:])
    write_elf_file(opcodes[:])
    return true
}

main :: proc() {
    exit_code := run() ? 0 : 1
    os.exit(exit_code)
}
