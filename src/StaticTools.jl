module StaticTools

    # External dependencies
    using ManualMemory: MemoryBuffer, load, store!
    using Bumper
    # Import so we can extend
    import Random: rand!, randn!
    import LinearAlgebra: mul!

    # Declare some types we'll use later
    struct FILE end # Plain struct to denote and dispatch on file pointers
    struct DYLIB end # Plain struct to denote and dispatch pointers to dlopen'd shlibs

    # StaticCompiler.@override -able stubs to specify properties of the target system
    @inline target_iswindows() = Sys.iswindows()
    @inline target_isapple() = Sys.isapple()
    @inline target_isbsd() = Sys.isbsd()
    @inline target_isucrt() = HOST_ISUCRT
    function host_isucrt()
        Sys.iswindows() || return false
        try
            address = Base.llvmcall(("""
            declare i32 @fclose(i8*)

            define i8* @main() #0 {
            entry:
              ret i8* bitcast (i32 (i8*)* @fclose to i8*)
            }

            attributes #0 = { alwaysinline nounwind ssp uwtable }
            """, "main"), Ptr{Cvoid}, Tuple{})
            module_handle = Ref{Ptr{Cvoid}}(C_NULL)
            ok = ccall(:GetModuleHandleExA, stdcall, Int32, (UInt32, Ptr{Cvoid}, Ptr{Ptr{Cvoid}}), 0x00000006, address, module_handle)
            ok == 0 && return true
            buffer = zeros(UInt8, 1024)
            n = ccall(:GetModuleFileNameA, stdcall, UInt32, (Ptr{Cvoid}, Ptr{UInt8}, UInt32), module_handle[], buffer, 1024)
            n == 0 && return true
            name = lowercase(String(buffer[1:n]))
            return !occursin("msvcrt", name) || occursin("ucrt", name)
        catch
            return true
        end
    end
    const HOST_ISUCRT = host_isucrt()

    # String handling
    include("abstractstaticstring.jl")  # Shared string infrastructure
    include("unescape.jl")      # You don't want to know
    include("staticstring.jl")  # StaticCompiler-safe stack-allocated strings
    include("mallocstring.jl")  # StaticCompiler-safe heap-allocated strings

    # Arrays backed by malloc'd and alloca'd memory
    include("abstractstaticarray.jl")  # Shared array infrastructure
    include("staticlinearalgebra.jl")  # Shared array infrastructure
    include("stackarray.jl")           # StackArray, StackMatrix, StackVector
    include("mallocarray.jl")          # MallocArray, MallocMatrix, MallocVector
    include("bumper.jl")               # Interop with Bumper.jl for efficient bump allocation

    # Union of things that don't need GC.@protect
    const AbstractMallocdMemory = Union{MallocString, MallocArray}

    # Here there be `llvmcall`s
    include("llvminterop.jl")   # dlopen/sym/close, @ptrcall, @symbolcall, @externload
    include("llvmio.jl")        # Best way to print things? LLVM IR obviously!
    include("llvmlibc.jl")      # strtod, strtol, parse, etc...

    # higher-level printing, parsing, etc.
    include("printformats.jl")
    include("printfvariadic.jl") # printf with a format and any number of arguments
    include("parsedlm.jl")

    # Random number generation
    include("staticrng.jl")
    include("ziggurat.jl")

    # Utilities
    include("static_type.jl")   # Convert types and objects to more static-friendly versions

    # Types
    export StaticString, MallocString, StaticStringView, AbstractStaticString # String types
    export MallocArray, MallocMatrix, MallocVector                              # Heap-allocated array types
    export StackArray, StackMatrix, StackVector                                 # Stack-allocated array types
    export ArrayView
    export SplitMix64, Xoshiro256✴︎✴︎, BoxMuller, MarsagliaPolar, Ziggurat      # RNG types
    export StaticContext, DefaultStaticContext                                  # Context for `static_type`
    export MallocSlabBuffer

    # Macros
    export @c_str, @m_str, @mm_str
    export @ptrcall, @symbolcall, @externptr, @externload
    export @no_escape, @alloc, @alloc_ptr

    # Functions
    export ⅋, malloc, calloc, realloc, free, memset!, memcpy!, memmove!, memcmp  # Memory management
    export mfill, mzeros, mones, meye, mrand, mrandn                            # Other MallocArray functions
    export sfill, szeros, sones, seye, srand, srandn                            # Other StackArray functions
    export stdinp, stdoutp, stderrp                                             # File pointers
    export fopen, fclose, fflush, ungetc, ftell, frewind, fseek, SEEK_SET, SEEK_CUR, SEEK_END # File open, close, flush, unread, seek
    export fileno, isatty, ftruncate, pipe, dup, dup2                           # File descriptors
    export usleep, getenv, getrlimit, RLIMIT_STACK, realtime_ns                 # Other libc utility functions
    export abort, unreachable                                                   # Stopping the program
    export dlerror, dladdr                                                      # Why a library was not found, and where an address is
    export getentropy, gmtime_r, localtime_r                                    # Entropy and time
    export executable_path!, executable_path                                    # Path of the running program
    export parent_directory!, program_directory!                                # Folder of a path, and of the running program
    export newline, putchar, getchar, getc, ungetc, puts, gets!, readline!      # Char & String IO
    export fwrite, fread!                                                       # String and Binary IO
    export unsafe_mallocstring, strlen, strnlen, strcmp, strncmp, strchr, strstr, memchr # String management
    export printf, printdlm, parsedlm, argparse                                 # File parsing and formatting
    export static_rng, splitmix64, xoshiro256✴︎✴︎, rand!, randn!                # RNG functions
    export static_type, static_type_contents                                    # Utilities

end
