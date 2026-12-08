## --- File IO primitives

    # Open a file
    """
    ```julia
    fopen(name::AbstractString, mode::AbstractString)
    ```
    Libc `fopen` function, accessed by direct `llvmcall`.

    Returns a file pointer to a file at location specified by `name` opened for
    reading, writing, or both as specified by `mode`. Valid modes include:

      `c"r"`: Read, from an existing file.

      `c"w"`: Write. If the file exists, it will be overwritten.

      `c"a"`: Append, to the end of an existing file.

    as well as `"r+"`, `c"w+"`, and `"a+"`, which enable both reading and writing.

    See also: `fclose`, `fseek`

    ## Examples
    ```julia
    julia> fp = fopen(c"testfile.txt", c"w")
    Ptr{StaticTools.FILE} @0x00007fffc92bd0b0

    julia> printf(fp, c"Here is a string")
    16

    julia> fclose(fp)
    0

    shell> cat testfile.txt
    Here is a string
    ```
    """
    @inline fopen(name::AbstractMallocdMemory, mode::AbstractMallocdMemory) = fopen(pointer(name), pointer(mode))
    @inline fopen(name, mode) = GC.@preserve name mode fopen(pointer(name), pointer(mode))
    @inline function fopen(name::Ptr{UInt8}, mode::Ptr{UInt8})
        Base.llvmcall(("""
        ; External declaration of the fopen function
        declare i8* @fopen(i8*, i8*)

        define i8* @main(i8* %name, i8* %mode) #0 {
        entry:
          %fp = call i8* (i8*, i8*) @fopen(i8* %name, i8* %mode)
          ret i8* %fp
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Ptr{FILE}, Tuple{Ptr{UInt8}, Ptr{UInt8}}, name, mode)
    end

    # Close a file
    """
    ```julia
    fclose(fp::Ptr{FILE})
    ```
    Libc `fclose` function, accessed by direct `llvmcall`.

    Closes a file that has been previously opened by `fopen`, given a file pointer.

    Returns 0 on success.

    See also: `fopen`, `fseek`

    ## Examples
    ```julia
    julia> fp = fopen(c"testfile.txt", c"w")
    Ptr{StaticTools.FILE} @0x00007fffc92bd0b0

    julia> printf(fp, c"Here is a string")
    16

    julia> fclose(fp)
    0

    shell> cat testfile.txt
    Here is a string
    ```
    """
    @inline function fclose(fp::Ptr{FILE})
        if fp == C_NULL
            Int32(-1)
        else
            Base.llvmcall(("""
            ; External declaration of the fclose function
            declare i32 @fclose(i8*)

            define i32 @main(i8* %fp) #0 {
            entry:
              %status = call i32 (i8*) @fclose(i8* %fp)
              ret i32 %status
            }

            attributes #0 = { alwaysinline nounwind ssp uwtable }
            """, "main"), Int32, Tuple{Ptr{FILE}}, fp)
        end
    end

    """
    ```julia
    fclose(fd::Integer)
    ```
    Libc `close` function (`_close` on Windows), accessed by direct StaticCompiler-safe `llvmcall`: the method of `fclose` for the
    descriptor of a file, where the other is for the pointer of a `FILE`.

    Closes the file with the descriptor `fd`. Returns `0` on success.

    See also: `fwrite`, `fread!`, `StaticTools.dup`.
    """
    @inline fclose(fd::Integer) = fclose(fd % Int32)
    @inline function fclose(fd::Int32)
        target_iswindows() ? @symbolcall(_close(fd::Int32)::Int32) : @symbolcall(close(fd::Int32)::Int32)
    end

    # Flush the output of a file
    """
    ```julia
    fflush(fp::Ptr{FILE})
    fflush()
    ```
    Libc `fflush` function, accessed by direct `llvmcall`.

    Writes what is buffered for the file `fp` (or for every output file, with no argument) to it: what a program
    has printed is not out until it is, or the program ends the usual way (not by `abort`, or by a crash).

    Returns 0 on success.

    See also: `fclose`, `stdoutp`, `stderrp`

    ## Examples
    ```julia
    julia> fflush(stdoutp())
    0

    julia> fflush()
    0
    ```
    """
    @inline fflush(fp::Ptr{FILE}) = @symbolcall fflush(fp::Ptr{FILE})::Int32
    @inline fflush() = fflush(Ptr{FILE}(0))

    """
    ```julia
    ftell(fp::Ptr{FILE})
    ```
    Libc `ftell` function, accessed by direct `llvmcall`.

    Return the current position of the file pointer `fp`, in bytes from the start of the file.

    ## Examples
    ```julia
    julia> fp = fopen(c"testfile.txt", c"w")
    Ptr{StaticTools.FILE} @0x00007fffc92bd0b0

    julia> ftell(fp)
    0

    julia> printf(fp, c"Here is a string")
    16

    julia> ftell(fp)
    16

    julia> fclose(fp)
    0
    ```
    """
    @inline function ftell(fp::Ptr{FILE})
        @assert Int===Int64
        if fp == C_NULL
            Int64(-1)
        else
            Base.llvmcall(("""
            ; External declaration of the ftell function
            declare i64 @ftell(i8*)

            define i64 @main(i8* %fp) #0 {
            entry:
              %position = call i64 @ftell(i8* %fp)
              ret i64 %position
            }

            attributes #0 = { alwaysinline nounwind ssp uwtable }
            """, "main"), Int64, Tuple{Ptr{FILE}}, fp)
        end
    end

    # Seek in a file
    @inline frewind(fp::Ptr{FILE}) = fseek(fp, 0, SEEK_SET)

    """
    ```julia
    fseek(fp::Ptr{FILE}, offset::Int64, whence::Int32=SEEK_CUR)
    ```
    Libc `fseek` function, accessed by direct `llvmcall`.

    Move position within a file given a file pointer `fp` obtained from `fopen`.
    The new position will be `offset` bytes (or characters, in the event that all
    characters are non-unicode ASCII characters encoded as `UInt8`s) away from the
    position specified by `whence`.

    The position reference `whence` can take on values of either:

      SEEK_SET = Int32(0)           File start

      SEEK_CUR = Int32(1)           Current position

      SEEK_END = Int32(2)           File end

    where `SEEK_CUR` is the default value.

    Returns 0 on success.

    See also: `fopen`, `fclose`

    ## Examples
    ```julia
    julia> fp = fopen(c"testfile.txt", c"w+")
    Ptr{StaticTools.FILE} @0x00007fffc92bd148

    julia> printf(fp, c"Here is a string!")
    17

    julia> fseek(fp, -2)
    0

    julia> Char(getc(fp))
    'g': ASCII/Unicode U+0067 (category Ll: Letter, lowercase)

    julia> fclose(fp)
    0
    ```
    """
    @inline function fseek(fp::Ptr{FILE}, offset::Int64, whence::Int32=SEEK_CUR)
        @assert Int===Int64
        if fp == C_NULL || whence < 0 || whence > 2
            Int32(-1)
        else
            Base.llvmcall(("""
            ; External declaration of the fseek function
            declare i32 @fseek(i8*, i64, i32)

            define i32 @main(i8* %fp, i64 %offset, i32 %whence) #0 {
            entry:
              %status = call i32 @fseek(i8* %fp, i64 %offset, i32 %whence)
              ret i32 %status
            }

            attributes #0 = { alwaysinline nounwind ssp uwtable }
            """, "main"), Int32, Tuple{Ptr{FILE}, Int64, Int32}, fp, offset, whence)
        end
    end
    const SEEK_SET = Int32(0)
    const SEEK_CUR = Int32(1)
    const SEEK_END = Int32(2)

## --- File descriptors

# What the C library has under the numbers of the files that a program has open (0, 1 and 2 are its standard input, output and
# error): the Unix functions, and where the system has none, those of the C runtime of Windows, which are `_write`, `_read` and so on
# (and take and give the numbers that those do: `Int32` for a descriptor, `UInt32` for a size). The functions that read, write
# and close one are methods of `fread!`, `fwrite` and `fclose`, which take a descriptor (an integer) where those of a file take
# the pointer of a `FILE`.

    """
    ```julia
    StaticTools.dup(fd::Integer) -> Int32
    ```
    Libc `dup` function (`_dup` on Windows), accessed by direct StaticCompiler-safe `llvmcall`.

    A new descriptor for the same file as `fd`, or `-1` if it failed.

    See also: `StaticTools.dup2`, `fclose`.
    """
    @inline dup(fd::Integer) = dup(fd % Int32)
    @inline function dup(fd::Int32)
        target_iswindows() ? @symbolcall(_dup(fd::Int32)::Int32) : @symbolcall(dup(fd::Int32)::Int32)
    end

    """
    ```julia
    StaticTools.dup2(fd::Integer, fd2::Integer)
    ```
    Libc `dup2` function (`_dup2` on Windows), accessed by direct StaticCompiler-safe `llvmcall`.

    Make `fd2` a descriptor of the file of `fd` (closing the file that it was of): what a program does to send its output
    elsewhere, `dup2(file, 1)`, and `dup2(saved, 1)` to put it back. Returns `fd2` on Unix, and `0` on Windows, or `-1` if it
    failed.

    See also: `StaticTools.dup`, `fclose`.
    """
    @inline dup2(fd::Integer, fd2::Integer) = dup2(fd % Int32, fd2 % Int32)
    @inline function dup2(fd::Int32, fd2::Int32)
        target_iswindows() ? @symbolcall(_dup2(fd::Int32, fd2::Int32)::Int32) : @symbolcall(dup2(fd::Int32, fd2::Int32)::Int32)
    end

    """
    ```julia
    StaticTools.pipe() -> (read_fd, write_fd)
    ```
    Libc `pipe` function (`_pipe` on Windows), accessed by direct StaticCompiler-safe `llvmcall`.

    Make a pipe, and give the descriptor that is read from and the one that is written to (`(-1, -1)` if it failed): what is
    written to the second is read from the first.

    See also: `fwrite`, `fread!`, `fclose`.

    ## Examples
    ```julia
    julia> r, w = StaticTools.pipe();

    julia> fwrite(w, c"hi", 2)
    2

    julia> buf = mzeros(UInt8, 2); fread!(buf, r, 2)
    2
    ```
    """
    @inline function pipe()
        fds = Base.RefValue((Int32(-1), Int32(-1)))
        p = Ptr{Int32}(Base.unsafe_convert(Ptr{Cvoid}, fds))
        # (the pipe of Windows is told how much it can hold, and that it is not text: 0x8000 is `_O_BINARY`)
        status = target_iswindows() ? @symbolcall(_pipe(p::Ptr{Int32}, UInt32(65536)::UInt32, Int32(0x8000)::Int32)::Int32) : @symbolcall(pipe(p::Ptr{Int32})::Int32)
        status == 0 ? fds[] : (Int32(-1), Int32(-1))
    end

    """
    ```julia
    StaticTools.isatty(fd::Integer) -> Bool
    ```
    Libc `isatty` function (`_isatty` on Windows), accessed by direct StaticCompiler-safe `llvmcall`.

    Whether the file with the descriptor `fd` is a terminal: what a program asks to see whether it can write colors.

    See also: `StaticTools.fileno`.
    """
    @inline isatty(fd::Integer) = isatty(fd % Int32)
    @inline function isatty(fd::Int32)
        (target_iswindows() ? @symbolcall(_isatty(fd::Int32)::Int32) : @symbolcall(isatty(fd::Int32)::Int32)) != 0
    end

    """
    ```julia
    StaticTools.fileno(fp::Ptr{FILE}) -> Int32
    ```
    Libc `fileno` function (`_fileno` on Windows), accessed by direct StaticCompiler-safe `llvmcall`.

    The descriptor of an open file: `fileno(stdoutp())` is `1`.

    See also: `StaticTools.isatty`, `fopen`.
    """
    @inline function fileno(fp::Ptr{FILE})
        target_iswindows() ? @symbolcall(_fileno(fp::Ptr{FILE})::Int32) : @symbolcall(fileno(fp::Ptr{FILE})::Int32)
    end

    """
    ```julia
    StaticTools.ftruncate(fd::Integer, length::Integer)
    ```
    Libc `ftruncate` function (`_chsize_s` on Windows), accessed by direct StaticCompiler-safe `llvmcall`.

    Make the file `length` bytes long: cuts it, or extends it with zeros. Returns `0` if it did.

    See also: `StaticTools.fileno`, `fopen`.
    """
    @inline ftruncate(fd::Integer, length::Integer) = ftruncate(fd % Int32, length % Int64)
    @inline function ftruncate(fd::Int32, length::Int64)
        # (`_chsize_s` gives the error, and not `-1`, which `ftruncate` does)
        target_iswindows() ? @symbolcall(_chsize_s(fd::Int32, length::Int64)::Int32) : @symbolcall(ftruncate(fd::Int32, length::Int64)::Int32)
    end

## --- Read and write

    # Read binary data from file
    # fread

    # Write binary data to file
    # frwite



## -- stdio pointers

    # Get pointer to stdout
    """
    ```julia
    stdoutp()
    ```
    Zero-argument function which returns a raw pointer to the current standard
    output filestream, `stdout`.

    ## Examples
    ```julia
    julia> stdoutp()
    Ptr{StaticTools.FILE} @0x00007fffc92b91a8

    julia> printf(stdoutp(), c"Hi there!\n")
    Hi there!
    10
    ```
    """
@inline function stdoutp()
    @assert Int===Int64
    if target_isbsd()
        Base.llvmcall(("""
        @__stdoutp = external global i8*

        define i8* @main() #0 {
        entry:
          %ptr = load i8*, i8** @__stdoutp, align 8
          ret i8* %ptr
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Ptr{FILE}, Tuple{})
    elseif target_iswindows()
        if target_isucrt()
            Base.llvmcall(("""
            declare i8* @__acrt_iob_func(i32 noundef)

            define i8* @main() #0 {
            entry:
              %ptr = call i8* @__acrt_iob_func(i32 noundef 1)
              ret i8* %ptr
            }

            attributes #0 = { alwaysinline nounwind ssp uwtable }
            """, "main"), Ptr{FILE}, Tuple{})
        else
            # (`msvcrt`: the streams are the elements of the array that `__iob_func()` gives, of 48 bytes each)
            Base.llvmcall(("""
            declare i8* @__iob_func()

            define i8* @main() #0 {
            entry:
              %base = call i8* @__iob_func()
              %ptr = getelementptr inbounds i8, i8* %base, i64 48
              ret i8* %ptr
            }

            attributes #0 = { alwaysinline nounwind ssp uwtable }
            """, "main"), Ptr{FILE}, Tuple{})
        end
    else
        Base.llvmcall(("""
        @stdout = external global i8*

        define i8* @main() #0 {
        entry:
          %ptr = load i8*, i8** @stdout, align 8
          ret i8* %ptr
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Ptr{FILE}, Tuple{})
    end
end


    # Get pointer to stderr
    """
    ```julia
    stderrp()
    ```
    Zero-argument function which returns a raw pointer to the current standard
    error filestream, `stderr`.

    ## Examples
    ```julia
    julia> stderrp()
    Ptr{StaticTools.FILE} @0x00007fffc92b9240

    julia> printf(stderrp(), c"Hi there!\n")
    Hi there!
    10
    ```
    """
@inline function stderrp()
    @assert Int===Int64
    if target_isbsd()
        Base.llvmcall(("""
        @__stderrp = external global i8*

        define i8* @main() #0 {
        entry:
          %ptr = load i8*, i8** @__stderrp, align 8
          ret i8* %ptr
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Ptr{FILE}, Tuple{})
    elseif target_iswindows()
        if target_isucrt()
            Base.llvmcall(("""
            declare i8* @__acrt_iob_func(i32 noundef)

            define i8* @main() #0 {
            entry:
              %ptr = call i8* @__acrt_iob_func(i32 noundef 2)
              ret i8* %ptr
            }

            attributes #0 = { alwaysinline nounwind ssp uwtable }
            """, "main"), Ptr{FILE}, Tuple{})
        else
            # (`msvcrt`: the streams are the elements of the array that `__iob_func()` gives, of 48 bytes each)
            Base.llvmcall(("""
            declare i8* @__iob_func()

            define i8* @main() #0 {
            entry:
              %base = call i8* @__iob_func()
              %ptr = getelementptr inbounds i8, i8* %base, i64 96
              ret i8* %ptr
            }

            attributes #0 = { alwaysinline nounwind ssp uwtable }
            """, "main"), Ptr{FILE}, Tuple{})
        end
    else
        Base.llvmcall(("""
        @stderr = external global i8*

        define i8* @main() #0 {
        entry:
          %ptr = load i8*, i8** @stderr, align 8
          ret i8* %ptr
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Ptr{FILE}, Tuple{})
    end
end


    # Get pointer to stdin
    """
    ```julia
    stdinp()
    ```
    Zero-argument function which returns a raw pointer to the current standard
    input filestream, `stdin`.

    ## Examples
    ```julia
    julia> stdinp()
    Ptr{StaticTools.FILE} @0x00007fffc92b9110
    ```
    """
@inline function stdinp()
    @assert Int===Int64
    if target_isbsd()
        Base.llvmcall(("""
        @__stdinp = external global i8*

        define i8* @main() #0 {
        entry:
          %ptr = load i8*, i8** @__stdinp, align 8
          ret i8* %ptr
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Ptr{FILE}, Tuple{})
    elseif target_iswindows()
        if target_isucrt()
            Base.llvmcall(("""
            declare i8* @__acrt_iob_func(i32 noundef)

            define i8* @main() #0 {
            entry:
              %ptr = call i8* @__acrt_iob_func(i32 noundef 0)
              ret i8* %ptr
            }

            attributes #0 = { alwaysinline nounwind ssp uwtable }
            """, "main"), Ptr{FILE}, Tuple{})
        else
            # (`msvcrt`: the streams are the elements of the array that `__iob_func()` gives, of 48 bytes each)
            Base.llvmcall(("""
            declare i8* @__iob_func()

            define i8* @main() #0 {
            entry:
              %base = call i8* @__iob_func()
              %ptr = getelementptr inbounds i8, i8* %base, i64 0
              ret i8* %ptr
            }

            attributes #0 = { alwaysinline nounwind ssp uwtable }
            """, "main"), Ptr{FILE}, Tuple{})
        end
    else
        Base.llvmcall(("""
        @stdin = external global i8*

        define i8* @main() #0 {
        entry:
          %ptr = load i8*, i8** @stdin, align 8
          ret i8* %ptr
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Ptr{FILE}, Tuple{})
    end
end


## --- The basics of basics: putchar/fputc

    """
    ```julia
    putchar([fp::Ptr{FILE}], c::Union{Char,UInt8})
    ```
    Libc `putchar` / `fputc` function, accessed by direct `llvmcall`.

    Prints a single character `c` (either a `Char` or a raw `UInt8`) to a file
    pointer `fp`, defaulting to the current standard output `stdout` if not
    specified.

    Returns `0` on success.

    ## Examples
    ```julia
    julia> putchar('C')
    0

    julia> putchar(0x63)
    0

    julia> putchar('\n') # Newline, flushes stdout
    Cc
    0
    ```
    """
    @inline putchar(c::Char) = putchar(UInt8(c))
    @inline function putchar(c::UInt8)
        Base.llvmcall(("""
        ; External declaration of the putchar function
        declare i32 @putchar(i8) nounwind

        define i32 @main(i8 %c) #0 {
        entry:
          %status = call i32 (i8) @putchar(i8 %c)
          ret i32 0
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Int32, Tuple{UInt8}, c)
    end
    @inline putchar(fp::Ptr{FILE}, c::Char) = putchar(fp, UInt8(c))
    @inline function putchar(fp::Ptr{FILE}, c::UInt8)
        @assert Int===Int64
        if fp == C_NULL
            Int32(-1)
        else
            Base.llvmcall(("""
            ; External declaration of the fputc function
            declare i32 @fputc(i32, i8*) nounwind

            define i32 @main(i8* %fp, i32 %c) #0 {
            entry:
              %status = call i32 (i32, i8*) @fputc(i32 %c, i8* %fp)
              ret i32 0
            }

            attributes #0 = { alwaysinline nounwind ssp uwtable }
            """, "main"), Int32, Tuple{Ptr{FILE}, Int32}, fp, c % Int32)
        end
    end


    """
    ```julia
    newline([fp::Ptr{FILE}])
    ```
    Prints a single newline (`\n`) to a file pointer `fp`, defaulting  to `stdout`
    if not specified.

    Returns `0` on success.

    ## Examples
    ```julia
    julia> putchar('C')
    0

    julia> newline() # flushes stdout
    C
    0
    ```
    """
    @inline newline() = putchar(0x0a)
    @inline newline(fp::Ptr{FILE}) = putchar(fp, 0x0a)

## --- getchar / getc


    """
    ```julia
    getchar()
    ```
    Libc `getchar` function, accessed by direct `llvmcall`.

    Reads a single character from standard input `stdin`, returning as `UInt8`.

    ## Examples
    ```julia
    julia> getchar()
    c
    0x63
    ```
    """
    @inline function getchar()
        Base.llvmcall(("""
        ; External declaration of the getchar function
        declare i32 @getchar()

        define i8 @main() #0 {
        entry:
          %result = call i32 @getchar()
          %c = trunc i32 %result to i8
          ret i8 %c
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), UInt8, Tuple{})
    end


    """
    ```julia
    getc(fp::Ptr{FILE})
    ```
    Libc `getc` function, accessed by direct `llvmcall`.

    Reads a single character from file pointer `fp`, returning as `Int32`
    (`-1` on EOF).

    ## Examples
    ```julia
    julia> getc(stdinp())
    c
    99
    ```
    """
    @inline function getc(fp::Ptr{FILE})
        @assert Int===Int64
        if fp == C_NULL
            Int32(-1)
        else
            Base.llvmcall(("""
            ; External declaration of the fgetc function
            declare i32 @fgetc(i8*)

            define i32 @main(i8* %fp) #0 {
            entry:
              %c = call i32 (i8*) @fgetc(i8* %fp)
              ret i32 %c
            }

            attributes #0 = { alwaysinline nounwind ssp uwtable }
            """, "main"), Int32, Tuple{Ptr{FILE}}, fp)
        end
    end
    const EOF = Int32(-1)

    """
    ```julia
    ungetc(c::Integer, fp::Ptr{FILE})
    ```
    Libc `ungetc` function, accessed by direct StaticCompiler-safe `llvmcall`.

    Push the byte `c` back onto the input of the file `fp`, so that the next read gets it (what a parser does to look at a
    byte without taking it). Returns `c`, or `-1` (`EOF`) if it could not.

    See also: `StaticTools.getc`, `fopen`.
    """
    @inline ungetc(c::Integer, fp::Ptr{FILE}) = @symbolcall ungetc((c % Int32)::Int32, fp::Ptr{FILE})::Int32


## --- The old reliable: puts/fputs

    """
    ```julia
    puts([fp::Ptr{FILE}], s::AbstractString)
    ```
    Libc `puts`/`fputs` function, accessed by direct `llvmcall`.

    Prints a string `s` (specified either as a raw `Ptr{UInt8}` to a valid
    null-terminated string in memory or elseor else a string type such as
    `StaticString` or `MallocString` for which a valid pointer can be obtained)
    followed by a newline (`\n`) to a filestream specified by the file pointer
    `fp`, defaulting to the current standard output `stdout` if not specified.

    Returns `0` on success.

    ## Examples
    ```julia
    julia> puts(c"Hello there!")
    Hello there!
    0
    ```
    """
    @inline puts(s::AbstractMallocdMemory) = puts(pointer(s))
    @inline puts(s) = GC.@preserve s puts(pointer(s))
    @inline function puts(s::Ptr{UInt8})
        @assert Int===Int64
        Base.llvmcall(("""
        ; External declaration of the puts function
        declare i32 @puts(i8* nocapture) nounwind

        define i32 @main(i8* %str) #0 {
        entry:
          %status = call i32 (i8*) @puts(i8* %str)
          ret i32 0
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Int32, Tuple{Ptr{UInt8}}, s)
    end

    @inline puts(fp::Ptr{FILE}, s::AbstractMallocdMemory) = puts(fp, pointer(s))
    @inline puts(fp::Ptr{FILE}, s) = GC.@preserve s puts(fp, pointer(s))
    @inline function puts(fp::Ptr{FILE}, s::Ptr{UInt8})
        @assert Int===Int64
        if fp == C_NULL
            Int32(-1)
        else
            Base.llvmcall(("""
            ; External declaration of the puts function
            declare i32 @fputs(i8*, i8*) nounwind

            define i32 @main(i8* %fp, i8* %str) #0 {
            entry:
              %status = call i32 (i8*, i8*) @fputs(i8* %str, i8* %fp)
              ret i32 0
            }

            attributes #0 = { alwaysinline nounwind ssp uwtable }
            """, "main"), Int32, Tuple{Ptr{FILE}, Ptr{UInt8}}, fp, s)
            newline(fp) # puts appends `\n`, but fputs doesn't (!)
        end
    end
    @inline puts(s::StaticStringView) = (printf(s); newline())
    @inline puts(fp::Ptr{FILE}, s::StaticStringView) = (printf(fp, s); newline(fp))

## --- gets/fgets

    """
    ```julia
    gets!(s::MallocString, fp::Ptr{FILE}, n::Integer=length(s)-1)
    ```
    Libc `fgets` function, accessed by direct `llvmcall`.

    Read up to `n` characters from the filestream specified by file pointer `fp`
    to the MallocString `s`. Stops when a newline is encountered, end-of-file
    is reached, or `n` characters have been read (whichever comes first).

    ## Examples
    ```julia
    julia> s = MallocString(undef, 100)
    m""

    julia> gets!(s, stdinp(), 3)
    Ptr{UInt8} @0x00007fb15afce550

    julia> s
    m"\n"
    ```
    """
    @inline function gets!(s::MallocString, fp::Ptr{FILE}, n::Integer=length(s)-1)
        @assert Int===Int64
        fp == C_NULL && return Ptr{UInt8}(C_NULL)
        Base.llvmcall(("""
        ; External declaration of the gets function
        declare i8* @fgets(i8*, i32, i8*)

        define i8* @main(i8* %str, i8* %fp, i32 %n) #0 {
        entry:
          %stp = call i8* (i8*, i32, i8*) @fgets(i8* %str, i32 %n, i8* %fp)
          ret i8* %stp
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Ptr{UInt8}, Tuple{Ptr{UInt8}, Ptr{FILE}, Int32}, pointer(s), fp, n % Int32 + Int32(1))
    end
    const readline! = gets!


    """
    ```julia
    readline(fp::Ptr{FILE})
    ```
    Read characters from file pointer `fp` until a unix newline (\n) is encountered
    and copy the results to a `MallocString`

    See also `readline!` / `gets!` for a more efficient in-place version.

    ## Examples
    ```julia
    julia> fp = fopen(c"testfile.txt", c"w+")
    Ptr{FILE} @0x00007fffb05f1148

    julia> printf(fp, c"Here is a line of text!")
    23

    julia> frewind(fp)
    0

    julia> readline(fp)
    m"Here is a line of text!"
    ```
    """
    @inline function Base.readline(fp::Ptr{FILE})
        # N.B.: only absolute seeks (to positions obtained from `ftell`) are used here,
        # since relative seeks are unreliable on text-mode streams (e.g. on Windows)
        start = ftell(fp)
        linelen = 0
        c = getc(fp)
        while c > 0 && c != 0x0d && c != 0x0a
            linelen += 1
            c = getc(fp)
        end
        fseek(fp, start, SEEK_SET)
        str = MallocString(undef, linelen + 1) # str[end] == 0x00
        if linelen > 0
            gets!(str, fp, linelen)
        else
            str[1] = 0x00
        end
        # Consume the line terminator, if any (`\n`, `\r`, or `\r\n`)
        if c >= 0
            getc(fp) # Skip the terminator we already know is there
            if c == 0x0d
                pos = ftell(fp)
                getc(fp) != 0x0a && fseek(fp, pos, SEEK_SET)
            end
        end
        return str
    end

## --- fread / fwrite

    """
    ```julia
    fread!(buffer::MallocString, fp::Ptr{FILE}, [n=length(buffer)])
    fread!(buffer::MallocArray{T}, fp::Ptr{FILE}, [n=length(buffer)])
    fread!(buffer, size::Int64, n::Int64, fp::Ptr{FILE})
    ```
    Libc `fread` function, accessed by direct `llvmcall`.

    Read `n` elements of `size` bytes each from the filestream specified by
    file pointer `fp` to the buffer specified as the first argument.

    When not otherwise specified, a `size` equal to `sizeof(eltype(b))` is used,
    or `sizeof(UInt8) == 1` for strings.

    See also: `fwrite`

    ## Examples
    ```julia
    julia> fp = fopen(c"testfile.b", c"rwb")
    Ptr{StaticTools.FILE} @0x00007fffa35730c8

    julia> fwrite(fp, (1:5)*(1:5)'); frewind(fp)
    0

    julia> a = szeros(Int,5,5);

    julia> fread!(a, fp); a
    5×5 StackMatrix{Int64, 25, (5, 5)}:
     1   2   3   4   5
     2   4   6   8  10
     3   6   9  12  15
     4   8  12  16  20
     5  10  15  20  25

    julia> fclose(fp)
    0
    ```
    """
    @inline function fread!(buffer, filepath::AbstractString, args...)
        fp = fopen(filepath, c"rb")
        fread!(buffer, fp, args...)
        fclose(fp)
        buffer
    end
    @inline fread!(buffer::AbstractString, fp::Ptr{FILE}, n=length(buffer)) = fread!(buffer, fp, 1, n)
    @inline fread!(buffer::DenseArray{T}, fp::Ptr{FILE}, n=length(buffer)) where {T} = fread!(buffer, fp, sizeof(T), n)
    @inline fread!(buffer::AbstractMallocdMemory, fp::Ptr{FILE}, size, n) = (fread!(Ptr{UInt8}(pointer(buffer)), fp, size, n); buffer)
    @inline fread!(buffer, fp::Ptr{FILE}, size, n) = (GC.@preserve buffer fread!(Ptr{UInt8}(pointer(buffer)), fp, size, n); buffer)
    @inline function fread!(bp::Ptr{UInt8}, fp::Ptr{FILE}, size::Int64, n::Int64)
        @assert Int===Int64
        fp == C_NULL && return Int64(0)
        Base.llvmcall(("""
        ; External declaration of the fread function
        declare i64 @fread(i8*, i64, i64, i8*)

        define i64 @main(i8* %str, i64 %size, i64 %n, i8* %fp) #0 {
        entry:
          %status = call i64 (i8*, i64, i64, i8*) @fread(i8* %str, i64 %size, i64 %n, i8* %fp)
          ret i64 %status
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Int64, Tuple{Ptr{UInt8}, Int64, Int64, Ptr{FILE}}, bp, size, n, fp)
    end


    """
    ```julia
    fread!(buffer, fd::Integer, n::Integer) -> Int
    ```
    Libc `read` function (`_read` on Windows), accessed by direct StaticCompiler-safe `llvmcall`: the method of `fread!` for the
    descriptor of a file, where the others are for the pointer of a `FILE`.

    Read up to `n` bytes from the file into `buffer` (a pointer, or what has one). Returns the number of bytes that were read
    (`0` at the end of the file), or a negative number if it failed; and not the `buffer`, as the methods for a `FILE` do. It
    is not buffered, and can read fewer than `n`.

    See also: `fwrite`, `fclose`, `StaticTools.pipe`.

    ## Examples
    ```julia
    julia> r, w = StaticTools.pipe();

    julia> fwrite(w, c"hi", 2);

    julia> buf = mzeros(UInt8, 2); fread!(buf, r, 2)
    2
    ```
    """
    @inline fread!(buffer, fd::Integer, n::Integer) = GC.@preserve buffer fread!(Ptr{UInt8}(pointer(buffer)), fd % Int32, n % Int)
    @inline function fread!(buffer::Ptr{UInt8}, fd::Int32, n::Int)
        if target_iswindows()
            Int(@symbolcall _read(fd::Int32, buffer::Ptr{UInt8}, UInt32(n)::UInt32)::Int32)
        else
            @symbolcall read(fd::Int32, buffer::Ptr{UInt8}, n::Int)::Int
        end
    end

    """
    ```julia
    fwrite(filepath::AbstractString, data...)
    fwrite(fp::Ptr{FILE}, data::AbstractString)
    fwrite(fp::Ptr{FILE}, data::AbstractArray{T})
    fwrite(fp::Ptr{FILE}, data, size::Int64, n::Int64)
    ```
    Libc `fwrite` function, accessed by direct `llvmcall`.

    Write `n` elements of `size` bytes each to the filestream specified by
    file pointer `fp` or name `filepath` from the string or array `data`.
    Where not otherwise specified, a `size` equal to `sizeof(eltype(data))` is used,
    or `sizeof(UInt8) == 1` for strings.

    See also: `fread!`

    ## Examples
    ```julia
    julia> fp = fopen(c"testfile.b", c"rwb")
    Ptr{StaticTools.FILE} @0x00007fffa35730c8

    julia> fwrite(fp, (1:5)*(1:5)'); frewind(fp)
    0

    julia> a = szeros(Int,5,5);

    julia> fread!(a, fp); a
    5×5 StackMatrix{Int64, 25, (5, 5)}:
     1   2   3   4   5
     2   4   6   8  10
     3   6   9  12  15
     4   8  12  16  20
     5  10  15  20  25

    julia> fclose(fp)
    0
    ```
    """
    @inline function fwrite(filepath::AbstractString, data...)
        fp = fopen(filepath, c"wb")
        written = fwrite(fp, data...)
        fclose(fp)
        written
    end
    @inline fwrite(fp::Ptr{FILE}, data::AbstractString) = fwrite(fp, data, 1, length(data))
    @inline fwrite(fp::Ptr{FILE}, data::AbstractArray{T}) where {T} = fwrite(fp, data, sizeof(T), length(data))
    @inline fwrite(fp::Ptr{FILE}, data::AbstractMallocdMemory, size::Int64, n::Int64) = fwrite(fp, Ptr{UInt8}(pointer(data)), size, n)
    @inline fwrite(fp::Ptr{FILE}, data, size::Int64, n::Int64) = GC.@preserve data fwrite(fp, Ptr{UInt8}(pointer(data)), size, n)
    @inline function fwrite(fp::Ptr{FILE}, dp::Ptr{UInt8}, size::Int64, n::Int64)
        @assert Int===Int64
        fp == C_NULL && return Int64(0)
        Base.llvmcall(("""
        ; External declaration of the fwrite function
        declare i64 @fwrite(i8*, i64, i64, i8*)

        define i64 @main(i8* %str, i64 %size, i64 %n, i8* %fp) #0 {
        entry:
          %status = call i64 (i8*, i64, i64, i8*) @fwrite(i8* %str, i64 %size, i64 %n, i8* %fp)
          ret i64 %status
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Int64, Tuple{Ptr{UInt8}, Int64, Int64, Ptr{FILE}}, dp, size, n, fp)
    end

    """
    ```julia
    fwrite(fd::Integer, buf, n::Integer) -> Int
    ```
    Libc `write` function (`_write` on Windows), accessed by direct StaticCompiler-safe `llvmcall`: the method of `fwrite` for the
    descriptor of a file (`1` is the standard output, `2` the standard error), where the others are for the pointer of a `FILE`.

    Write the first `n` bytes at `buf` (a pointer, or what has one) to the file. Returns the number of bytes that were written, or
    a negative number if it failed. It is not buffered, as `fwrite` of a `FILE` is, and can write fewer than `n`. On Unix, a `buf`
    that is not memory of the program is an error that the system gives, and not a crash: what a probe of a pointer is made of.

    See also: `fread!`, `fclose`, `StaticTools.pipe`.

    ## Examples
    ```julia
    julia> fwrite(1, c"hello\n", 6)
    hello
    6
    ```
    """
    @inline fwrite(fd::Integer, buf, n::Integer) = GC.@preserve buf fwrite(fd % Int32, Ptr{UInt8}(pointer(buf)), n % Int)
    @inline function fwrite(fd::Int32, buf::Ptr{UInt8}, n::Int)
        if target_iswindows()
            Int(@symbolcall _write(fd::Int32, buf::Ptr{UInt8}, UInt32(n)::UInt32)::Int32)
        else
            @symbolcall write(fd::Int32, buf::Ptr{UInt8}, n::Int)::Int
        end
    end

## --- Base.read / Base.write

    """
    ```julia
    read(fp::Ptr{FILE}, UInt8)
    ```
    Read a single byte (as a single `UInt8`) from file pointer `fp`.
    """
    @inline Base.read(fp::Ptr{FILE}, ::Type{UInt8}) = getc(fp::Ptr{FILE}) % UInt8

    """
    ```julia
    read(filename::AbstractStaticString, MallocString)
    read(filename::AbstractStaticString, MallocArray{T})
    ```
    Read `filename` in its entirety to a `MallocString` or `MallocArray{T}` with
    eltype `T`.
    """
    @inline function Base.read(filename::AbstractStaticString, T::Type{<:Union{MallocString, MallocArray}})
        fp = fopen(filename, c"rb")
        buffer = read(fp, T)
        fclose(fp)
        return buffer
    end

    """
    ```julia
    read(fp::Ptr{FILE}, MallocString)
    read(fp::Ptr{FILE}, MallocArray{T})
    ```
    Read `fp` in its entirety to a `MallocString` or `MallocArray{T}` with
    eltype `T`.
    """
    @inline function Base.read(fp::Ptr{FILE}, ::Type{MallocString})
        fp == C_NULL && return MallocString(undef, 1) # Missing file: empty string
        fseek(fp, 0, SEEK_END)
        len = ftell(fp)
        frewind(fp)
        str = MallocString(undef, len+1)
        fread!(str, fp, len)
        str[end] = 0x00
        return str
    end
    @inline function Base.read(fp::Ptr{FILE}, ::Type{MallocArray{T}}) where T
        fp == C_NULL && return MallocArray{T}(undef, 0) # Missing file: empty array
        fseek(fp, 0, SEEK_END)
        nbytes = ftell(fp)
        len = nbytes ÷ sizeof(T)
        frewind(fp)
        A = MallocArray{T}(undef, len)
        fread!(A, fp, len)
        return A
    end


    @inline Base.write(location::Union{AbstractStaticString, Ptr{FILE}}, data::DenseStaticArray) = fwrite(location, data)
    @inline Base.write(location::Union{AbstractStaticString, Ptr{FILE}}, data::AbstractStaticString) = fwrite(location, data)


## --- printf/fprintf, just a string

    """
    ```julia
    printf ([fp::Ptr{FILE}], s)
    ```
    Libc `printf` function, accessed by direct `llvmcall`.

    Prints a string `s` (specified either as a raw `Ptr{UInt8}` to a valid
    null-terminated string in memory or else a string type such as `StaticString`
    or `MallocString` for which a valid pointer can be obtained) to a filestream
    specified by the file pointer `fp`, defaulting to the current standard output
    `stdout` if not specified.

    To use `s` as a C-style format with arguments, `printf([fp], fmt, a, b, ...)`: see below.

    Returns the number of characters printed on success.

    ## Examples
    ```julia
    julia> printf(c"Hello there!\n")
    Hello there!
    13
    ```
    """
    @inline printf(s::MallocString) = printf(pointer(s))
    @inline printf(s) = GC.@preserve s printf(pointer(s))
    @inline printf(fp::Ptr{FILE}, s::MallocString) = printf(fp, pointer(s))
    @inline printf(fp::Ptr{FILE}, s) = GC.@preserve s printf(fp, pointer(s))
    # (`printf` is not available in the C runtime of Windows that provides the rest of the file IO: see `printfvariadic.jl`)
    @inline function printf(s::Ptr{UInt8})
        @assert Int===Int64
        if target_iswindows()
            printf_c(s)
        else
            Base.llvmcall(("""
            ; External declaration of the printf function
            declare i32 @printf(i8* noalias nocapture, ...)

            define i32 @main(i8* %str) #0 {
            entry:
              %status = call i32 (i8*, ...) @printf(i8* %str)
              ret i32 %status
            }

            attributes #0 = { alwaysinline nounwind ssp uwtable }
            """, "main"), Int32, Tuple{Ptr{UInt8}}, s)
        end
    end
    @inline function printf(fp::Ptr{FILE}, s::Ptr{UInt8})
        @assert Int===Int64
        fp == C_NULL && return Int32(-1)
        if target_iswindows()
            fprintf_c(fp, s)
        else
            Base.llvmcall(("""
            ; External declaration of the fprintf function
            declare i32 @fprintf(i8* noalias nocapture, i8*, ...)

            define i32 @main(i8* %fp, i8* %str) #0 {
            entry:
              %status = call i32 (i8*, i8*, ...) @fprintf(i8* %fp, i8* %str)
              ret i32 %status
            }

            attributes #0 = { alwaysinline nounwind ssp uwtable }
            """, "main"), Int32, Tuple{Ptr{FILE}, Ptr{UInt8}}, fp, s)
        end
    end
    @inline function printf(s::StaticStringView)
        for i ∈ eachindex(s)
            putchar(s[i])
        end
        return length(s) % Int32
    end
    @inline function printf(fp::Ptr{FILE}, s::StaticStringView)
        for i ∈ eachindex(s)
            putchar(fp, s[i])
        end
        return length(s) % Int32
    end

## --- Paths: the folder of the running program

"""
```julia
parent_directory!(buffer::Ptr{UInt8}, n::Integer)
```
Cut the path of `n` bytes in `buffer` up to its last separator (`/`, and `\\` on Windows), in place: the separator is replaced by the
end of the string, and the length of what is left is returned. Does not allocate. For a path that is only a root (`/x`), the
result is `/`; for one with no separator (`x`), it is `.`.

See also: `executable_path!`, `program_directory!`
"""
@inline parent_directory!(buffer::AbstractMallocdMemory, n::Integer) = parent_directory!(pointer(buffer), n)
@inline parent_directory!(buffer::Ptr{UInt8}, n::Integer) = parent_directory!(buffer, Int(n))
@inline function parent_directory!(buffer::Ptr{UInt8}, n::Int)
    k = n
    while k > 0
        b = unsafe_load(buffer, k)
        (b == UInt8('/') || (target_iswindows() && b == UInt8('\\'))) && break
        k -= 1
    end
    if k > 1
        unsafe_store!(buffer, 0x00, k)
        return k - 1
    elseif k == 1
        unsafe_store!(buffer, 0x00, 2)
        return 1
    else
        unsafe_store!(buffer, UInt8('.'), 1)
        unsafe_store!(buffer, 0x00, 2)
        return 1
    end
end

"""
```julia
program_directory!(buffer::Ptr{UInt8}, capacity::Integer)
```
Write the folder of the running program to `buffer` as a null-terminated string and return its length, or `0` if the path
of the program is not known (see `executable_path!` and `parent_directory!`). Does not allocate.
"""
@inline program_directory!(buffer::AbstractMallocdMemory, capacity::Integer) = program_directory!(pointer(buffer), capacity)
@inline function program_directory!(buffer::Ptr{UInt8}, capacity::Integer)
    n = executable_path!(buffer, capacity)
    return n == 0 ? 0 : parent_directory!(buffer, n)
end

## --- End of File
