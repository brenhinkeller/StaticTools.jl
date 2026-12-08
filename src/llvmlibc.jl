## --- Allocating and freeing memory

"""
```julia
malloc(size::Integer)
```
Libc `malloc` function, accessed by direct StaticCompiler-safe `llvmcall`.

Allocate `size` bytes of memory and return a pointer to that memory.

See also: `calloc`, `free`.

## Examples
```julia
julia> p = malloc(500)
Ptr{UInt8} @0x00007ff0e9e74290

julia> free(p)
0
```
"""
@inline malloc(size::Integer) = malloc(size % Int)
@inline malloc(size::Int) = @symbolcall malloc(size::Int)::Ptr{UInt8}
@inline malloc(size::Unsigned) = malloc(size % UInt)
@inline malloc(size::UInt) = @symbolcall malloc(size::UInt)::Ptr{UInt8}

"""
```julia
calloc([n], size::Integer)
```
Libc `calloc` function, accessed by direct StaticCompiler-safe `llvmcall`.

Allocate `size` bytes of zero-initialized memory and return a pointer to that memory.
As `malloc`, but initializes the memory to all zero.

See also: `malloc`, `free`.

## Examples
```julia
julia> p = calloc(100*sizeof(Int64))
Ptr{UInt8} @0x00007fb74ff04360

julia> MallocArray{Int64}(p, 10, 10)
10×10 MallocMatrix{Int64}:
 0  0  0  0  0  0  0  0  0  0
 0  0  0  0  0  0  0  0  0  0
 0  0  0  0  0  0  0  0  0  0
 0  0  0  0  0  0  0  0  0  0
 0  0  0  0  0  0  0  0  0  0
 0  0  0  0  0  0  0  0  0  0
 0  0  0  0  0  0  0  0  0  0
 0  0  0  0  0  0  0  0  0  0
 0  0  0  0  0  0  0  0  0  0
 0  0  0  0  0  0  0  0  0  0

julia> free(p)
0
```
"""
@inline calloc(nbytes::Integer) = calloc(nbytes % Int)
@inline calloc(nbytes::Int) = calloc(1, nbytes)
@inline calloc(n::Int, size::Int) = @symbolcall calloc(n::Int, size::Int)::Ptr{UInt8}

"""
```julia
realloc(ptr::Ptr, size::Integer)
```
Libc `realloc` function, accessed by direct StaticCompiler-safe `llvmcall`.

Change the size of the allocation at `ptr` (from `malloc`, `calloc` or `realloc`) to `size` bytes, and return a pointer to
it: the first bytes are what they were (up to the smaller of the sizes), and the allocation may have moved, so the
pointer that it returns is the one to use from then on (and to `free`). A `ptr` of `C_NULL` is `malloc(size)`. If it fails,
it returns `C_NULL` and what was at `ptr` is still allocated.

See also: `malloc`, `calloc`, `free`.

## Examples
```julia
julia> p = malloc(10);

julia> p = realloc(p, 1000)
Ptr{UInt8} @0x00007ff0e9e74290

julia> free(p)
0
```
"""
@inline realloc(ptr::Ptr, size::Integer) = realloc(Ptr{UInt8}(ptr), size % Int)
@inline realloc(ptr::Ptr{UInt8}, size::Int) = @symbolcall realloc(ptr::Ptr{UInt8}, size::Int)::Ptr{UInt8}

"""
```julia
free(ptr::Ptr)
```
Libc `free` function, accessed by direct StaticCompiler-safe `llvmcall`.

Free memory that has been previously allocated with `malloc`.

See also: `calloc`, `malloc`.

## Examples
```julia
julia> p = malloc(500)
Ptr{UInt8} @0x00007ff0e9e74290

julia> free(p)
0
```
"""
@inline free(ptr::Ptr) = free(Ptr{UInt8}(ptr))
@inline function free(ptr::Ptr{UInt8})
    @assert Int===Int64
    Base.llvmcall(("""
    ; External declaration of the `free` function
    declare void @free(i8*)

    ; Function Attrs: nounwind ssp uwtable
    define i32 @main(i8* %ptr) #0 {
      call void (i8*) @free(i8* %ptr)
      ret i32 0
    }

    attributes #0 = { alwaysinline nounwind ssp uwtable }
    """, "main"), Int32, Tuple{Ptr{UInt8}}, ptr)
end

## --- Setting and moving memory
"""
```julia
memset!(a, char::Integer, nbytes::Integer=sizeof(a))
```
Libc `memset` function, accessed by direct StaticCompiler-safe `llvmcall`.

Set `nbytes` bytes of the array or memory region `a` to the `Char`/`UInt8`
conversion of the integer `char`.

## Examples
```julia
julia> a = rand(5,5)
5×5 Matrix{Float64}:
 0.252808   0.6125    0.947215   0.0966341  0.637651
 0.736149   0.527729  0.928291   0.725644   0.832734
 0.704827   0.990302  0.0380948  0.768337   0.891583
 0.0826808  0.833624  0.364925   0.230345   0.366826
 0.301975   0.113886  0.329196   0.772636   0.0156762

julia> memset!(a, 0)
0

julia> a
5×5 Matrix{Float64}:
 0.0  0.0  0.0  0.0  0.0
 0.0  0.0  0.0  0.0  0.0
 0.0  0.0  0.0  0.0  0.0
 0.0  0.0  0.0  0.0  0.0
 0.0  0.0  0.0  0.0  0.0
```
"""
@inline memset!(a, char, nbytes=sizeof(a)) = GC.@preserve a memset!(pointer(a), char, nbytes)
@inline memset!(a::AbstractMallocdMemory, char, nbytes=sizeof(a)) = memset!(pointer(a), char, nbytes)
@inline memset!(ptr::Ptr, char::Integer, nbytes::Integer) = memset!(Ptr{UInt8}(ptr), char, nbytes)
@inline memset!(ptr::Ptr{UInt8}, char::Integer, nbytes::Integer) = memset!(ptr, Int(char), Int(nbytes))
@inline function memset!(ptr::Ptr{UInt8}, char::Int, nbytes::Int)
    @static if Int===Int64
        Base.llvmcall(("""
        ; External declaration of the `memset` function
        ; Function Attrs: argmemonly nounwind
        declare void @memset(i8* nocapture writeonly, i64, i64) #0

        ; Function Attrs: nounwind ssp uwtable
        define i32 @main(i8* %ptr, i64 %value, i64 %n) #1 {
          call void @memset(i8* %ptr, i64 %value, i64 %n)
          ret i32 0
        }

        attributes #0 = { argmemonly nounwind }
        attributes #1 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Int32, Tuple{Ptr{UInt8}, Int64, Int64}, ptr, char, nbytes)
    else
        Base.llvmcall(("""
        ; External declaration of the `memset` function
        ; Function Attrs: argmemonly nounwind
        declare void @memset(i8* nocapture writeonly, i32, i32) #0

        ; Function Attrs: nounwind ssp uwtable
        define i32 @main(i8* %ptr, i32 %value, i32 %n) #1 {
          call void @memset(i8* %ptr, i32 %value, i32 %n)
          ret i32 0
        }

        attributes #0 = { argmemonly nounwind }
        attributes #1 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Int32, Tuple{Ptr{UInt8}, Int32, Int32}, ptr, char, nbytes)
    end
end


"""
```julia
memcpy!(a, b, n=length(b))
```
Libc `memcpy` function, accessed by direct StaticCompiler-safe `llvmcall`.

Copy `n` elements from array `b` to array `a`.

## Examples
```julia
julia> a = rand(3)
3-element Vector{Float64}:
 0.8559883493421137
 0.4203692766310769
 0.5728354965961716

julia> memcpy!(a, ones(3))
0

julia> a
3-element Vector{Float64}:
 1.0
 1.0
 1.0
```
"""
@inline memcpy!(a, b) = memcpy!(a, b, length(b))
@inline memcpy!(a, b, n::Int64) = GC.@preserve a b memcpy!(pointer(a), pointer(b), n)
@inline memcpy!(dst::Ptr, src::Ptr{T}, n::Int64) where {T} = memcpy!(Ptr{UInt8}(dst), Ptr{UInt8}(src), n*sizeof(T))
@inline function memcpy!(dst::Ptr{UInt8}, src::Ptr{UInt8}, nbytes::Int64)
    @assert Int===Int64
    Base.llvmcall(("""
    ; External declaration of the `memcpy` function
    ; Function Attrs: argmemonly nounwind
    declare void @llvm.memcpy.p0i8.p0i8.i64(i8* nocapture writeonly, i8* nocapture readonly, i64, i1) #0

    ; Function Attrs: nounwind ssp uwtable
    define i32 @main(i8* %dest, i8* %src, i64 %nbytes) #1 {
      call void @llvm.memcpy.p0i8.p0i8.i64(i8* %dest, i8* %src, i64 %nbytes, i1 false)
      ret i32 0
    }

    attributes #0 = { argmemonly nounwind }
    attributes #1 = { alwaysinline nounwind ssp uwtable }
    """, "main"), Int32, Tuple{Ptr{UInt8}, Ptr{UInt8}, Int64}, dst, src, nbytes)
end


"""
```julia
memmove!(dst, src, n::Int64)
```
Libc `memmove` function, accessed by direct StaticCompiler-safe `llvmcall`.

Copy `n` elements from `src` to `dst` as `memcpy!` does, but the places that they are in can overlap (the bytes that are
copied are those that were there before: shifting the elements of an array along itself).

Returns 0.

See also: `memcpy!`, `memset!`.

## Examples
```julia
julia> a = [1, 2, 3, 4, 5];

julia> memmove!(pointer(a, 2), pointer(a, 1), 4)
0

julia> a
5-element Vector{Int64}:
 1
 1
 2
 3
 4
```
"""
@inline memmove!(a, b) = memmove!(a, b, length(b))
@inline memmove!(a, b, n::Int64) = GC.@preserve a b memmove!(pointer(a), pointer(b), n)
@inline memmove!(dst::Ptr, src::Ptr{T}, n::Int64) where {T} = memmove!(Ptr{UInt8}(dst), Ptr{UInt8}(src), n*sizeof(T))
@inline function memmove!(dst::Ptr{UInt8}, src::Ptr{UInt8}, nbytes::Int64)
    @symbolcall memmove(dst::Ptr{UInt8}, src::Ptr{UInt8}, nbytes::Int64)::Ptr{UInt8}
    return Int32(0)
end


"""
```julia
memcmp(a, b, n::Int64)
```
Libc `memcmp` function, accessed by direct StaticCompiler-safe `llvmcall`.

Compare the first `n` bytes of `a` and `b`, returning
* a positive value if the first `n` bytes of `a` are greater than the first `n` bytes of `b`
* a negative value if the first `n` bytes of `a` are less than the first `n` bytes of `b`
* `0` the first `n` bytes of `a` are equal to the first `n` bytes of `b`

## Examples
```julia
julia> memcmp(c"foo", c"foo", 3)
0

julia> memcmp(c"foo", c"bar", 3)
4
```
"""
@inline memcmp(a, b, n::Int64) = GC.@preserve a b memcmp(pointer(a), pointer(b), n)
@inline memcmp(a::Ptr, b::Ptr, n::Int64) = memcmp(Ptr{UInt8}(a), Ptr{UInt8}(b), n)
@inline function memcmp(a::Ptr{UInt8}, b::Ptr{UInt8}, nbytes::Int64)
    @assert Int===Int64
    Base.llvmcall(("""
    ; External declaration of the `memcmp` function
    declare i32 @memcmp(i8*, i8*, i64)

    ; Function Attrs: nounwind ssp uwtable
    define i32 @main(i8* %a, i8* %b, i64 %nbytes) #0 {
      %cmp = call i32 @memcmp(i8* %a, i8* %b, i64 %nbytes)
      ret i32 %cmp
    }

    attributes #0 = { alwaysinline nounwind ssp uwtable }
    """, "main"), Int32, Tuple{Ptr{UInt8}, Ptr{UInt8}, Int64}, a, b, nbytes)
end

## --- Timing

"""
```julia
time()
```
Libc `time` function, accessed by direct StaticCompiler-safe `llvmcall`.

Return, as an `Int64`, the current time in seconds since the beginning of the
current Unix epoch on 00:00:00 UTC, January 1, 1970.

## Examples
```julia
julia> StaticTools.time()
1651105298
```
"""
@inline function time()
    @assert Int===Int64
    Base.llvmcall(("""
    ; External declaration of the `time` function
    declare i64 @time(i64*)

    ; Function Attrs: nounwind ssp uwtable
    define i64 @main() {
      %time = call i64 @time(i64* null)
      ret i64 %time
    }
    """, "main"), Int64, Tuple{})
end


"""
```julia
StaticTools.time_ns() -> UInt64
```
The monotonic clock of the system, in nanoseconds, accessed by direct StaticCompiler-safe `llvmcall`: it counts from some
moment that the system chooses, and never goes back, as `Base.time_ns` does.

It is `clock_gettime` of libc (`CLOCK_MONOTONIC`) and, on Windows, which has no `clock_gettime`, `QueryPerformanceCounter` of
kernel32. (Not exported: it has the name of a function of `Base`.)

See also: `StaticTools.realtime_ns`.

## Examples
```julia
julia> t = StaticTools.time_ns(); usleep(1000); StaticTools.time_ns() - t
0x00000000001215ef
```
"""
@inline function time_ns()
    if target_iswindows()
        counter, frequency = windows_performance_counter(), windows_performance_frequency()
        # (the seconds and the rest apart: the product of the counter and 10^9 does not fit in 64 bits for long)
        seconds, rest = divrem(counter, frequency)
        return UInt64(seconds) * UInt64(1_000_000_000) + UInt64(rest) * UInt64(1_000_000_000) ÷ UInt64(frequency)
    else
        return clock_gettime_ns(target_isapple() ? Int32(6) : target_isbsd() ? Int32(4) : Int32(1))
    end
end
"""
```julia
StaticTools.realtime_ns() -> UInt64
```
The time of day, in nanoseconds since the beginning of the Unix epoch (00:00:00 UTC, January 1, 1970), accessed by direct
StaticCompiler-safe `llvmcall`: more precise than `StaticTools.time`.

It is `clock_gettime` of libc (`CLOCK_REALTIME`) and, on Windows, `GetSystemTimePreciseAsFileTime` of kernel32.

See also: `StaticTools.time_ns`, `StaticTools.time`.

## Examples
```julia
julia> StaticTools.realtime_ns()
0x17e5b3f2d1a4c0e8
```
"""
@inline function realtime_ns()
    if target_iswindows()
        # (the file time of the system is in units of 100 ns since 1601: moved to 1970)
        return UInt64(windows_file_time() - 116444736000000000) * UInt64(100)
    else
        return clock_gettime_ns(Int32(0))
    end
end

# `clock_gettime` of libc for the clock `id`, in nanoseconds
@inline function clock_gettime_ns(id::Int32)
    @assert Int===Int64
    Base.llvmcall(("""
    ; External declaration of the `clock_gettime` function
    declare i32 @clock_gettime(i32, i64*)

    define i64 @main(i32 %id) #0 {
    entry:
      %ts = alloca i64, i32 2
      %status = call i32 (i32, i64*) @clock_gettime(i32 %id, i64* %ts)
      %nsp = getelementptr i64, i64* %ts, i64 1
      %sec = load i64, i64* %ts
      %nsec = load i64, i64* %nsp
      %ns = mul i64 %sec, 1000000000
      %total = add i64 %ns, %nsec
      ret i64 %total
    }

    attributes #0 = { alwaysinline nounwind ssp uwtable }
    """, "main"), UInt64, Tuple{Int32}, id)
end

# The clocks of Windows (kernel32): each takes a pointer to a 64-bit number and fills it
@inline function windows_performance_counter()
    Base.llvmcall(("""
    declare i32 @QueryPerformanceCounter(i64*)
    define i64 @main() #0 {
    entry:
      %value = alloca i64
      %status = call i32 (i64*) @QueryPerformanceCounter(i64* %value)
      %counter = load i64, i64* %value
      ret i64 %counter
    }
    attributes #0 = { alwaysinline nounwind ssp uwtable }
    """, "main"), Int64, Tuple{})
end
@inline function windows_performance_frequency()
    Base.llvmcall(("""
    declare i32 @QueryPerformanceFrequency(i64*)
    define i64 @main() #0 {
    entry:
      %value = alloca i64
      %status = call i32 (i64*) @QueryPerformanceFrequency(i64* %value)
      %frequency = load i64, i64* %value
      ret i64 %frequency
    }
    attributes #0 = { alwaysinline nounwind ssp uwtable }
    """, "main"), Int64, Tuple{})
end
@inline function windows_file_time()
    Base.llvmcall(("""
    declare void @GetSystemTimePreciseAsFileTime(i64*)
    define i64 @main() #0 {
    entry:
      %value = alloca i64
      call void (i64*) @GetSystemTimePreciseAsFileTime(i64* %value)
      %time = load i64, i64* %value
      ret i64 %time
    }
    attributes #0 = { alwaysinline nounwind ssp uwtable }
    """, "main"), Int64, Tuple{})
end


"""
```julia
usleep(μsec::Integer)
```
Libc `usleep` function, accessed by direct StaticCompiler-safe `llvmcall`.

Suspend execution of the calling thread for (at least) μsec microseconds.

## Examples
```julia
julia> usleep(1000000)
0
```
"""
@inline usleep(μsec::Integer) = usleep(Int64(μsec))
@inline function usleep(μsec::Int64)
    @assert Int===Int64
    if target_iswindows()
        # There is no `usleep` on Windows: use `Sleep` of kernel32, which takes a 32-bit number of milliseconds
        # (rounded up, as `usleep` suspends for at least `μsec` microseconds)
        msec = clamp((μsec + 999) ÷ 1000, 0, 0x7fffffff) % Int32
        Base.llvmcall(("""
        ; External declaration of the `Sleep` function
        declare void @Sleep(i32)

        define i32 @main(i32 %msec) #0 {
          call void (i32) @Sleep(i32 %msec)
          ret i32 0
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Int32, Tuple{Int32}, msec)
    else
        Base.llvmcall(("""
        ; External declaration of the `usleep` function
        declare i32 @usleep(i64)

        ; Function Attrs: nounwind ssp uwtable
        define i32 @main(i64 %usec) #0 {
          %status = call i32 (i64) @usleep(i64 %usec)
          ret i32 %status
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Int32, Tuple{Int64}, μsec)
    end
end
@static if Sys.iswindows()
    const sleep_win = usleep # For compatibility with previous implementation
end


## --- System

"""
```julia
system(s)
```
Libc `system` function, accessed by direct StaticCompiler-safe `llvmcall`.

Pass the null-terminated string (or pointer thereto) `s` to the libc `system`
function for evaluation.

Returns `0` on success.

## Examples
```julia
julia> StaticTools.system(c"time echo hello")
hello

real    0m0.001s
user    0m0.000s
sys 0m0.000s
0
```
"""
@inline system(s::AbstractMallocdMemory) = system(pointer(s))
@inline system(s) = GC.@preserve s system(pointer(s))
@inline function system(s::Ptr{UInt8})
    @assert Int===Int64
    Base.llvmcall(("""
    ; External declaration of the `system` function
    declare i32 @system(...)

    ; Function Attrs: nounwind ssp uwtable
    define i32 @main(i8* %str) #0 {
      %status = call i32 (i8*, ...) bitcast (i32 (...)* @system to i32 (i8*, ...)*)(i8* %str)
      ret i32 %status
    }

    attributes #0 = { alwaysinline nounwind ssp uwtable }
    """, "main"), Int32, Tuple{Ptr{UInt8}}, s)
end


"""
```julia
getenv(name)
```
Libc `getenv` function, accessed by direct StaticCompiler-safe `llvmcall`.

The pointer to the value of the environment variable `name` (a zero-ended string), or `C_NULL` if it is not set. The
value belongs to the program's environment: it is not to be freed or changed, and is not there after the variable is
changed (`setenv` and `putenv` of C).

On Windows it is the environment that the C library has, a copy that is taken when the program starts (as in any C
program) and that `_putenv_s` changes: not what `SetEnvironmentVariable` of the system sets after that (Julia's `ENV`
and `withenv` do), which it does not see.

## Examples
```julia
julia> unsafe_string(getenv(c"HOME"))
"/Users/me"

julia> getenv(c"NOT_A_VARIABLE") == C_NULL
true
```
"""
@inline getenv(name) = GC.@preserve name getenv(pointer(name))
@inline getenv(name::Ptr{UInt8}) = @symbolcall getenv(name::Ptr{UInt8})::Ptr{UInt8}

"""
```julia
StaticTools.getpid() -> Int32
```
Libc `getpid` function, accessed by direct StaticCompiler-safe `llvmcall`.

The number of the process that is running the program.

Not exported: it is not `Base.getpid` (that is `Libc.getpid`).

## Examples
```julia
julia> StaticTools.getpid() == Libc.getpid()
true
```
"""
@inline getpid() = target_iswindows() ? @symbolcall(_getpid()::Int32) : @symbolcall(getpid()::Int32)

"""
```julia
StaticTools.getrlimit(resource::Integer) -> (current, maximum)
StaticTools.RLIMIT_STACK
```
Libc `getrlimit` function, accessed by direct StaticCompiler-safe `llvmcall`.

The limit of the system on a resource of the process, as the current one (that the program can raise up to the maximum)
and the maximum, in bytes for `RLIMIT_STACK`, which is the size that the stack of the main thread can grow to. It is
`(0, 0)` if the system did not say, and where the system has no `getrlimit` (Windows).

`RLIMIT_STACK` is the number of the stack's limit, on macOS and Linux.

## Examples
```julia
julia> cur, max = StaticTools.getrlimit(StaticTools.RLIMIT_STACK)
(0x0000000000800000, 0x0000000003ffffff)
```
"""
@inline getrlimit(resource::Integer) = getrlimit(resource % Int32)
@inline function getrlimit(resource::Int32)
    target_iswindows() && return (UInt64(0), UInt64(0))
    limits = Base.RefValue((UInt64(0), UInt64(0)))
    p = Ptr{UInt64}(Base.unsafe_convert(Ptr{Cvoid}, limits))
    status = @symbolcall getrlimit(resource::Int32, p::Ptr{UInt64})::Int32
    status == 0 ? limits[] : (UInt64(0), UInt64(0))
end
const RLIMIT_STACK = Int32(3)
@doc (@doc getrlimit) RLIMIT_STACK

## --- Ending the program

"""
```julia
StaticTools.unreachable() -> Union{}
```
LLVM's `unreachable`. The compiler is told that nothing can ever follow it, 
so a function that ends in it is inferred to be `Union{}` (as `Base.error` is).
    
See also: `StaticTools.exit`.
"""
@inline unreachable() = Base.llvmcall("unreachable", Union{}, Tuple{})

"""
```julia
StaticTools.exit(status::Integer) -> Union{}
```
Libc `exit`, accessed by direct StaticCompiler-safe `llvmcall`, and followed by `unreachable`.
Stops the program with exit code `status`. 

Due to the subsequent `unreachable`, this function does not return,
and is consequently inferred as `Union{}`,
Any code that follows an `exit` is left out of the compiled program.

Not exported; it is not the same as (and not to be confused with) `Base.exit`.

## Examples
```julia
julia> StaticTools.exit(1) # Stop the program, with exit code `1`
```
"""
@inline exit(code::Integer) = exit(code % Int32)
@inline function exit(code::Int32)
    @symbolcall exit(code::Int32)::Nothing
    unreachable()
end


"""
```julia
StaticTools.abort()
```
Libc `abort` function, accessed by direct StaticCompiler-safe `llvmcall`,
and followed by `unreachable`.

Stop the program at once, without flushing what it printed (c.f. `fflush`),
without calling the functions registered with `atexit`, 
and with a failure that the system reports (`SIGABRT`: a core dump, on some systems). 
Like `exit`, it does not return, and is inferred so (`Union{}`).

Unlike `exit` and `atexit`, which are not exported as they have the names of `Base`'s, `abort` is.

See also: `exit`, `atexit`.
"""
@inline function abort()
    @symbolcall abort()::Nothing
    unreachable()
end

"""
```julia
StaticTools.atexit(f::Ptr{Cvoid})
```
Libc `atexit` function, accessed by direct StaticCompiler-safe `llvmcall`.

Register a function of no arguments at the address `f` to be called when the program ends with `exit`,
in the opposite order of the registrations.

The address is that of a function that the compiler must be told to make 
(for an executable, `also_expose` of `compile_executable`), 
as `Ptr{Cvoid}(@externptr cleanup::UInt8)`.

Not exported; it is not the same as (and not to be confused with) `Base.atexit`.

## Examples
```julia
cleanup() = puts(c"goodbye")

function main(argc, argv)
    StaticTools.atexit(Ptr{Cvoid}(@externptr cleanup::UInt8))
    return 0
end

compile_executable(main, (Int64, Ptr{Ptr{UInt8}}), "./"; also_expose = [(cleanup, ())])
```

See also: `exit`, `abort`.
"""
@inline atexit(f::Ptr{Cvoid}) = @symbolcall atexit(f::Ptr{Cvoid})::Int32

## --- String operations

"""
```julia
strlen(s)
```
Libc `strlen` function, accessed by direct StaticCompiler-safe `llvmcall`.

Returns the length in bytes of the null-terminated string `s`, not counting the
terminating null character.

See also: `strnlen`

## Examples
```julia
julia> strlen("foo") # Not documented, but Julia strings are null-terminated in practice every time I've checked
3

julia> strlen(c"foo")
3
```
"""
@inline strlen(s::AbstractMallocdMemory) = strlen(pointer(s))
@inline strlen(s) = GC.@preserve s strlen(pointer(s))
@inline function strlen(s::Ptr{UInt8})
    @assert Int===Int64
    Base.llvmcall(("""
    ; External declaration of the `strlen` function
    declare i64 @strlen(i8*)

    ; Function Attrs: nounwind ssp uwtable
    define i64 @main(i8* %str) #0 {
      %li = call i64 (i8*) @strlen (i8* %str)
      ret i64 %li
    }

    attributes #0 = { alwaysinline nounwind ssp uwtable }
    """, "main"), Int64, Tuple{Ptr{UInt8}}, s)
end


"""
```julia
strnlen(s, maxlen)
```
Libc `strnlen` function, accessed by direct StaticCompiler-safe `llvmcall`.

The length of the zero-ended string `s`, or `maxlen` if it is longer (it does not look beyond that: for what may not
be zero-ended).

See also: `strlen`.

## Examples
```julia
julia> strnlen(c"hello", 3)
3

julia> strnlen(c"hello", 100)
5
```
"""
@inline strnlen(s, maxlen::Integer) = GC.@preserve s strnlen(pointer(s), maxlen % Int)
@inline strnlen(s::Ptr{UInt8}, maxlen::Int) = Int(@symbolcall strnlen(s::Ptr{UInt8}, maxlen::Int)::UInt)


"""
```julia
strcmp(a, b)
```
Libc `strcmp` function, accessed by direct StaticCompiler-safe `llvmcall`.

Compare the zero-ended strings `a` and `b`, returning a negative number if `a` comes before `b`, `0` if they are
equal, and a positive number if it comes after.

See also: `strncmp`, `memcmp`

## Examples
```julia
julia> strcmp(c"foo", c"foo")
0

julia> strcmp(c"foo", c"fop") < 0
true
```
"""
@inline strcmp(a, b) = GC.@preserve a b strcmp(pointer(a), pointer(b))
@inline strcmp(a::Ptr{UInt8}, b::Ptr{UInt8}) = @symbolcall strcmp(a::Ptr{UInt8}, b::Ptr{UInt8})::Int32
"""
```julia
strncmp(a, b, n)
```
Libc `strncmp` function, accessed by direct StaticCompiler-safe `llvmcall`.

Compare the first `n` bytes of the zero-ended strings `a` and `b` as `strcmp` compares them: a negative number if `a`
comes before `b`, `0` if they are equal, and a positive number if it comes after.

See also: `strcmp`, `memcmp`

## Examples
```julia
julia> strncmp(c"foobar", c"foobaz", 5)
0
```
"""
@inline strncmp(a, b, n::Integer) = GC.@preserve a b strncmp(pointer(a), pointer(b), n % Int)
@inline strncmp(a::Ptr{UInt8}, b::Ptr{UInt8}, n::Int) = @symbolcall strncmp(a::Ptr{UInt8}, b::Ptr{UInt8}, n::Int)::Int32

"""
```julia
strchr(s, c)
```
Libc `strchr` function, accessed by direct StaticCompiler-safe `llvmcall`.

The pointer to the first place in the zero-ended string `s` where the byte `c` (or the `Char` of one byte) is, and `C_NULL`
if it is not there. `s` has to stay as it is as long as the pointer is used. The index of the place is the difference of
the pointers, counted from 0: `Int(strchr(s, UInt8('l')) - pointer(s))`.

See also: `strstr`, `memchr`.

## Examples
```julia
julia> s = c"hello world";

julia> strchr(s, UInt8('o')) - pointer(s)
4
```
"""
@inline strchr(s, c::Integer) = GC.@preserve s strchr(pointer(s), c % Int32)
@inline strchr(s::Ptr{UInt8}, c::Int32) = @symbolcall strchr(s::Ptr{UInt8}, c::Int32)::Ptr{UInt8}
@inline strchr(s, c::AbstractChar) = strchr(s, UInt8(c)) # (a character of one byte)
"""
```julia
strstr(s, needle)
```
Libc `strstr` function, accessed by direct StaticCompiler-safe `llvmcall`.

The pointer to the first place in the zero-ended string `s` where the zero-ended string `needle` is, and `C_NULL` if it is
not there. `s` has to stay as it is as long as the pointer is used.

See also: `strchr`, `memchr`.

## Examples
```julia
julia> s = c"hello world";

julia> strstr(s, c"wor") - pointer(s)
6

julia> strstr(s, c"xyz") == C_NULL
true
```
"""
@inline strstr(s, needle) = GC.@preserve s needle strstr(pointer(s), pointer(needle))
@inline strstr(s::Ptr{UInt8}, needle::Ptr{UInt8}) = @symbolcall strstr(s::Ptr{UInt8}, needle::Ptr{UInt8})::Ptr{UInt8}
"""
```julia
memchr(s, c, n)
```
Libc `memchr` function, accessed by direct StaticCompiler-safe `llvmcall`.

The pointer to the first place in the first `n` bytes of `s` where the byte `c` (or the `Char` of one byte) is, and `C_NULL`
if it is not there: for memory that is not zero-ended. `s` has to stay as it is as long as the pointer is used.

See also: `strchr`, `memcmp`.

## Examples
```julia
julia> s = c"hello world";

julia> memchr(s, UInt8('w'), 11) - pointer(s)
6

julia> memchr(s, UInt8('w'), 6) == C_NULL
true
```
"""
@inline memchr(s, c::Integer, n::Integer) = GC.@preserve s memchr(pointer(s), c % Int32, n % Int)
@inline memchr(s::Ptr{UInt8}, c::Int32, n::Int) = @symbolcall memchr(s::Ptr{UInt8}, c::Int32, n::Int)::Ptr{UInt8}
@inline memchr(s, c::AbstractChar, n::Integer) = memchr(s, UInt8(c), n)

## --- String parsing

"""
```julia
strtod(s)
```
Libc `strtod` function, accessed by direct StaticCompiler-safe `llvmcall`.

Returns a `Float64` ("double") containing the number written out in decimal form
in null-terminated string `s`.

## Examples
```julia
julia> num, pbuf = StaticTools.strtod(c"3.1415")
(3.1415, ManualMemory.MemoryBuffer{1, Ptr{UInt8}}((Ptr{UInt8} @0x000000010aeee946,)))

julia> num, pbuf = StaticTools.strtod(c"5")
(5.0, ManualMemory.MemoryBuffer{1, Ptr{UInt8}}((Ptr{UInt8} @0x000000010d8f2bb1,)))
```
"""
@inline strtod(s::AbstractMallocdMemory) = strtod(pointer(s))
@inline strtod(s) = GC.@preserve s strtod(pointer(s))
@inline function strtod(p::Ptr{UInt8})
    pbuf = MemoryBuffer{1,Ptr{UInt8}}(undef)
    num = GC.@preserve pbuf strtod(p, pointer(pbuf))
    return num, pbuf
end
@inline function strtod(s::Ptr{UInt8}, p::Ptr{Ptr{UInt8}})
    @assert Int===Int64
    Base.llvmcall(("""
    ; External declaration of the `strtod` function
    declare double @strtod(i8*, i8**)

    ; Function Attrs: nounwind ssp uwtable
    define double @main(i8* %str, i8* %jlp) #0 {
      %ptr = bitcast i8* %jlp to i8**
      %d = call double (i8*, i8**) @strtod (i8* %str, i8** %ptr)
      ret double %d
    }

    attributes #0 = { alwaysinline nounwind ssp uwtable }
    """, "main"), Float64, Tuple{Ptr{UInt8}, Ptr{Ptr{UInt8}}}, s, p)
end

"""
```julia
strtol(s)
```
Libc `strtoll` function, accessed by direct StaticCompiler-safe `llvmcall`.

Returns an `Int64` ("long") containing the number written out in decimal form in
null-terminated string `s`.

## Examples
```julia
julia> num, pbuf = StaticTools.strtol(c"3.1415")
(3, ManualMemory.MemoryBuffer{1, Ptr{UInt8}}((Ptr{UInt8} @0x000000010dd827f1,)))

julia> num, pbuf = StaticTools.strtol(c"5")
(5, ManualMemory.MemoryBuffer{1, Ptr{UInt8}}((Ptr{UInt8} @0x000000015dbdda41,)))
```
"""
@inline strtol(s::AbstractMallocdMemory) = strtol(pointer(s))
@inline strtol(s) = GC.@preserve s strtol(pointer(s))
@inline function strtol(p::Ptr{UInt8}, base::Int32=Int32(10))
    pbuf = MemoryBuffer{1,Ptr{UInt8}}(undef)
    num = GC.@preserve pbuf strtol(p, pointer(pbuf), base)
    return num, pbuf
end
@inline function strtol(s::Ptr{UInt8}, p::Ptr{Ptr{UInt8}}, base::Int32)
    @assert Int===Int64
    Base.llvmcall(("""
    ; External declaration of the `strtoll` function
    declare i64 @strtoll(i8*, i8**, i32)

    ; Function Attrs: nounwind ssp uwtable
    define i64 @main(i8* %str, i8* %jlp, i32 %base) #0 {
      %ptr = bitcast i8* %jlp to i8**
      %li = call i64 (i8*, i8**, i32) @strtoll (i8* %str, i8** %ptr, i32 %base)
      ret i64 %li
    }

    attributes #0 = { alwaysinline nounwind ssp uwtable }
    """, "main"), Int64, Tuple{Ptr{UInt8}, Ptr{Ptr{UInt8}}, Int32}, s, p, base)
end

"""
```julia
strtoul(s)
```
Libc `strtoull` function, accessed by direct StaticCompiler-safe `llvmcall`.

Returns an `UInt64` ("unsigned long") containing the number written out in decimal
form in null-terminated string `s`.

## Examples
```julia
julia> num, pbuf = StaticTools.strtoul(c"3.1415")
(0x0000000000000003, ManualMemory.MemoryBuffer{1, Ptr{UInt8}}((Ptr{UInt8} @0x000000010d6976a1,)))

julia> num, pbuf = StaticTools.strtoul(c"5")
(0x0000000000000005, ManualMemory.MemoryBuffer{1, Ptr{UInt8}}((Ptr{UInt8} @0x000000015ed45d11,)))
```
"""
@inline strtoul(s::AbstractMallocdMemory) = strtoul(pointer(s))
@inline strtoul(s) = GC.@preserve s strtoul(pointer(s))
@inline function strtoul(p::Ptr{UInt8}, base::Int32=Int32(10))
    pbuf = MemoryBuffer{1,Ptr{UInt8}}(undef)
    num = GC.@preserve pbuf strtoul(p, pointer(pbuf), base)
    return num, pbuf
end
@inline function strtoul(s::Ptr{UInt8}, p::Ptr{Ptr{UInt8}}, base::Int32)
    @assert Int===Int64
    Base.llvmcall(("""
    ; External declaration of the `strtoull` function
    declare i64 @strtoull(i8*, i8**, i32)

    ; Function Attrs: nounwind ssp uwtable
    define i64 @main(i8* %str, i8* %jlp, i32 %base) #0 {
      %ptr = bitcast i8* %jlp to i8**
      %li = call i64 (i8*, i8**, i32) @strtoull (i8* %str, i8** %ptr, i32 %base)
      ret i64 %li
    }

    attributes #0 = { alwaysinline nounwind ssp uwtable }
    """, "main"), UInt64, Tuple{Ptr{UInt8}, Ptr{Ptr{UInt8}}, Int32}, s, p, base)
end

## --- Parse

"""
```julia
parse(::Type{T}, s::Union{StaticString, MallocString})
```
Parse a number from a `StaticString` or `MallocString` `s`.

## Examples
```julia
julia> parse(Float64, c"3.141592")
3.141592

julia> parse(Int64, c"3.141592")
3
```
"""
@inline function Base.parse(::Type{Float64}, s::AbstractStaticString)
    num, pbuf = strtod(s)
    load(pointer(pbuf)) == pointer(s) && return NaN
    return num
end
@inline Base.parse(::Type{T}, s::AbstractStaticString) where {T <: AbstractFloat} = T(parse(Float64, s))

@inline function Base.parse(::Type{Int64}, s::AbstractStaticString)
    num, pbuf = strtol(s)
    return num
end
@inline Base.parse(::Type{T}, s::AbstractStaticString) where {T <: Integer} = T(parse(Int64, s))

@inline function Base.parse(::Type{UInt64}, s::AbstractStaticString)
    num, pbuf = strtoul(s)
    return num
end
@inline Base.parse(::Type{T}, s::AbstractStaticString) where {T <: Unsigned} = T(parse(UInt64, s))

# Convenient parsing for argv
@inline argparse(::Type{T}, argv::Ptr{Ptr{UInt8}}, n::Integer) where {T} = parse(T, MallocString(argv, n))

## --- dlopen

# The flags of `dlopen` that the system has different: `RTLD_LOCAL` and `RTLD_GLOBAL`. The functions are what the code made
# uses (for the system that it is made for, see `target_isapple`), and the constants are those of the host, as before
@inline rtld_local() = target_isapple() ? Int32(0x4) : Int32(0x0)
@inline rtld_global() = target_isapple() ? Int32(0x8) : Int32(0x100)
const RTLD_LAZY = Int32(0x1)
const RTLD_NOW = Int32(0x2)
const RTLD_LOCAL = rtld_local()
const RTLD_GLOBAL = rtld_global()

"""
```julia
dlopen(name::AbstractString, flag=RTLD_LOCAL|RTLD_LAZY)
```
Libc `dlopen` function, accessed by direct `llvmcall`.

On Windows, which has no `dlopen`, `dlopen`, `dlsym` and `dlclose` are `LoadLibraryExA` (with an altered search path, so that the libraries
that a library needs are found where it is), `GetProcAddress` and `FreeLibrary` of kernel32, for a `.dll`: `flag` is not used, `dlclose` returns `0` on success, and `RTLD_DEFAULT` finds nothing.

Returns a handle (pointer) to a `.so`/`.dylib` shared library specified by
`name` opened with the mode or combination of modes specified by `flag`.
Returns `C_NULL` on failure. Valid modes include:

Required:

  `RTLD_LOCAL` (default): Symbols will not be made available for subsequently loaded libraries. The opposite of `RTLD_GLOBAL`.

  `RTLD_GLOBAL`: Symbols will be made available for subsequently loaded libraries. The opposite of `RTLD_LOCAL`.

Optional:

  `RTLD_LAZY` (default): Lazy binding: only resolve symbols as the code that references them is executed. The opposite of `RLTD_NOW`.

  `RTLD_NOW`: Eager binding: resolve all symbols before `dlopen` returns. The opposite of `RTLD_LAZY`

Modes from the two categories can be combined with bitwise `or` (`|`)

See also: `StaticTools.dlsym`, `StaticTools.@ptrcall`, `StaticTools.dlclose`

## Examples
```julia
julia> lib = StaticTools.dlopen(c"libc.dylib") # on macOS
Ptr{StaticTools.DYLIB} @0x000000010bf49b78

julia> fp = StaticTools.dlsym(lib, c"time")
Ptr{Nothing} @0x00007fffa773dfa4

julia> dltime() = @ptrcall fp(C_NULL::Ptr{Nothing})::Int
ctime (generic function with 1 method)

julia> dltime()
1654320146

julia> StaticTools.dlclose(lib)
0
```
"""
@inline function dlopen(name, flag=rtld_local()|RTLD_LAZY)
    dlext = DLEXT()
    namext = name*dlext
    if contains(name, dlext)
        GC.@preserve name dlopen(pointer(name), flag)
    else
        GC.@preserve namext dlopen(pointer(namext), flag)
    end
end
@inline dlopen(name::AbstractMallocdMemory, flag=rtld_local()|RTLD_LAZY) = dlopen(pointer(name), flag)
@inline function dlopen(name::Ptr{UInt8}, flag::Int32)
    @assert Int===Int64
    if target_iswindows()
        # (Windows has `LoadLibraryExA` of kernel32 and not `dlopen`: it has no flags like these, so `flag` is not used. It is
        # called with `LOAD_WITH_ALTERED_SEARCH_PATH` (8), as Julia's own `dlopen` does: for a library given by its path,
        # the libraries that it needs are looked for where it is, and not only where the program is and in the system's folders)
        Base.llvmcall(("""
        ; External declaration of the LoadLibraryExA function
        declare i8* @LoadLibraryExA(i8*, i8*, i32)

        define i8* @main(i8* %name) #0 {
        entry:
          %fp = call i8* (i8*, i8*, i32) @LoadLibraryExA(i8* %name, i8* null, i32 8)
          ret i8* %fp
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Ptr{DYLIB}, Tuple{Ptr{UInt8}}, name)
    else
        Base.llvmcall(("""
        ; External declaration of the dlopen function
        declare i8* @dlopen(i8*, i32)

        define i8* @main(i8* %name, i32 %flag) #0 {
        entry:
          %fp = call i8* (i8*, i32) @dlopen(i8* %name, i32 %flag)
          ret i8* %fp
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Ptr{DYLIB}, Tuple{Ptr{UInt8}, Int32}, name, flag)
    end
end

# Prevent this from getting converted into a bare pointer by making it a function
@inline DLEXT() = target_isapple() ? c".dylib" : target_iswindows() ? c".dll" : c".so"

## --- dylsym

"""
```julia
dlsym(lib::Ptr{DYLIB}, symbol::AbstractString)
```
Libc `dlsym` function, accessed by direct StaticCompiler-safe `llvmcall`.

Takes a handle (`lib`) to a `.so`/`.dylib` shared library previously opened with
`StaticTools.dlopen`, along with a null-terminated symbol name string (`symbol`),
and returns the location in memory of that symbol. Returns `C_NULL` on failure.

Optionally, a constant pseudo-pointer `RTLD_DEFAULT` is  provided which can be
used in place of the library `lib`. This instructs `dlsym` to search for the
next occurrence of the specified `symbol` in the default search path, starting
from the beginning of the search path.

See also: `StaticTools.dlopen`, `StaticTools.@ptrcall`, `StaticTools.dlclose`

## Examples
```julia
julia> lib = StaticTools.dlopen(c"libc.dylib") # on macOS
Ptr{StaticTools.DYLIB} @0x000000010bf49b78

julia> fp = StaticTools.dlsym(lib, c"time")
Ptr{Nothing} @0x00007fffa773dfa4

julia> dltime() = @ptrcall fp(C_NULL::Ptr{Nothing})::Int
dltime (generic function with 1 method)

julia> dltime()
1654320146

julia> StaticTools.dlclose(lib)
0
```
"""
@inline dlsym(handle::Ptr{DYLIB}, symbol::AbstractMallocdMemory) = dlsym(handle, pointer(symbol))
@inline dlsym(handle::Ptr{DYLIB}, symbol) = GC.@preserve symbol dlsym(handle, pointer(symbol))
@inline function dlsym(handle::Ptr{DYLIB}, symbol::Ptr{UInt8})
    @assert Int===Int64
    if target_iswindows()
        # (`GetProcAddress` of kernel32; it has no handle for what the process has loaded already, so `RTLD_DEFAULT` finds nothing there)
        handle == C_NULL && return Ptr{Nothing}(0)
        Base.llvmcall(("""
        ; External declaration of the GetProcAddress function
        declare i8* @GetProcAddress(i8*, i8*)

        define i8* @main(i8* %handle, i8* %symbol) #0 {
        entry:
          %fp = call i8* (i8*, i8*) @GetProcAddress(i8* %handle, i8* %symbol)
          ret i8* %fp
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Ptr{Nothing}, Tuple{Ptr{DYLIB}, Ptr{UInt8}}, handle, symbol)
    else
        Base.llvmcall(("""
        ; External declaration of the dlsym function
        declare i8* @dlsym(i8*, i8*)

        define i8* @main(i8* %handle, i8* %symbol) #0 {
        entry:
          %fp = call i8* (i8*, i8*) @dlsym(i8* %handle, i8* %symbol)
          ret i8* %fp
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Ptr{Nothing}, Tuple{Ptr{DYLIB}, Ptr{UInt8}}, handle, symbol)
    end
end

# Return default handle to what Julia has already dlopened, for interactive use
# const RTLD_NEXT = Ptr{DYLIB}(-1 % UInt)
@inline rtld_default() = target_isapple() ? Ptr{DYLIB}(-2 % UInt) : Ptr{DYLIB}(0)
const RTLD_DEFAULT = rtld_default()



## --- dlclose

"""
```julia
dlclose(lib::Ptr{DYLIB})
```
Libc `dlclose` function, accessed by direct StaticCompiler-safe `llvmcall`.

Close a shared library `lib` given a pointer (handle) previously obtained from
`StaticTools.dlopen`.

See also: `StaticTools.dlopen`, `StaticTools.dlsym`, `StaticTools.@ptrcall`

## Examples
```julia
julia> lib = StaticTools.dlopen(c"libc.dylib") # on macOS
Ptr{StaticTools.DYLIB} @0x000000010bf49b78

julia> fp = StaticTools.dlsym(lib, c"time")
Ptr{Nothing} @0x00007fffa773dfa4

julia> dltime() = @ptrcall fp(C_NULL::Ptr{Nothing})::Int
dltime (generic function with 1 method)

julia> dltime()
1654320146

julia> StaticTools.dlclose(lib)
0
```
"""
@inline function dlclose(handle::Ptr{DYLIB})
    @assert Int===Int64
    if target_iswindows()
        # (`FreeLibrary` of kernel32 returns nonzero for success: `dlclose` returns 0 for it)
        Base.llvmcall(("""
        ; External declaration of the FreeLibrary function
        declare i32 @FreeLibrary(i8*)

        define i32 @main(i8* %handle) #0 {
        entry:
          %ok = call i32 (i8*) @FreeLibrary(i8* %handle)
          %failed = icmp eq i32 %ok, 0
          %status = zext i1 %failed to i32
          ret i32 %status
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Int32, Tuple{Ptr{DYLIB}}, handle)
    else
        Base.llvmcall(("""
        ; External declaration of the dlclose function
        declare i32 @dlclose(i8*)

        define i32 @main(i8* %handle) #0 {
        entry:
          %status = call i32 (i8*) @dlclose(i8* %handle)
          ret i32 %status
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Int32, Tuple{Ptr{DYLIB}}, handle)
    end
end

## --- dlerror and dladdr

"""
```julia
StaticTools.dlerror() -> Ptr{UInt8}
```
Libc `dlerror` function, accessed by direct StaticCompiler-safe `llvmcall`.

The message (a zero-ended string, or `C_NULL` if there is none) of the last failure of `dlopen` or `dlsym`, which says
what the system's loader did not find. Systems that have no `dlerror` (Windows) say `C_NULL`.

See also: `StaticTools.dlopen`, `StaticTools.dlsym`.
"""
@inline dlerror() = target_iswindows() ? Ptr{UInt8}(0) : @symbolcall(dlerror()::Ptr{UInt8})
"""
```julia
StaticTools.dladdr(addr::Ptr, info::Ptr) -> Int32
```
Libc `dladdr` function, accessed by direct StaticCompiler-safe `llvmcall`.

Fill the `info` (four pointers: the path of the file that has `addr`, where it is loaded, and the name and the address
of the symbol that is at `addr`) and return nonzero if it found something. Systems that have no `dladdr` (Windows) say `0`.

See also: `StaticTools.dlsym`, `StaticTools.dlerror`.
"""
@inline dladdr(addr::Ptr, info::Ptr) = dladdr(Ptr{Cvoid}(addr), Ptr{Cvoid}(info))
@inline function dladdr(addr::Ptr{Cvoid}, info::Ptr{Cvoid})
    target_iswindows() ? Int32(0) : @symbolcall(dladdr(addr::Ptr{Cvoid}, info::Ptr{Cvoid})::Int32)
end

## --- Entropy and time

"""
```julia
getentropy(buffer::Ptr{UInt8}, n::Integer)
```
Fill `n` bytes of `buffer` with random bytes from the system, by the libc `getentropy` (at most 256 bytes at a time, as that has
it), or by `SystemFunction036` (`RtlGenRandom`) of advapi32 on Windows, which has no `getentropy`. Returns `0` on success,
and `-1` on failure.
"""
@inline getentropy(buffer::AbstractMallocdMemory, n::Integer) = getentropy(pointer(buffer), n)
@inline getentropy(buffer::Ptr{UInt8}, n::Integer) = getentropy(buffer, Int(n))
@inline function getentropy(buffer::Ptr{UInt8}, n::Int)
    @assert Int===Int64
    if target_iswindows()
        ok = Base.llvmcall(("""
        ; External declaration of the `SystemFunction036` function (`RtlGenRandom`, of advapi32)
        declare i8 @SystemFunction036(i8*, i32)

        define i32 @main(i8* %buffer, i32 %n) #0 {
        entry:
          %ok = call i8 (i8*, i32) @SystemFunction036(i8* %buffer, i32 %n)
          %success = icmp ne i8 %ok, 0
          %status = select i1 %success, i32 0, i32 -1
          ret i32 %status
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Int32, Tuple{Ptr{UInt8}, Int32}, buffer, clamp(n, 0, 0x7fffffff) % Int32)
        return ok
    else
        return Base.llvmcall(("""
        ; External declaration of the `getentropy` function
        declare i32 @getentropy(i8*, i64)

        define i32 @main(i8* %buffer, i64 %n) #0 {
        entry:
          %status = call i32 (i8*, i64) @getentropy(i8* %buffer, i64 %n)
          ret i32 %status
        }

        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Int32, Tuple{Ptr{UInt8}, Int64}, buffer, n)
    end
end

"""
```julia
gmtime_r(timep::Ptr{Int64}, result::Ptr{UInt8})
```
Libc `gmtime_r`: break the time `timep` points to (seconds since the epoch, a `time_t`) into the fields of a `struct tm`
at `result` (with room for it: 56 bytes on 64-bit systems, 36 on Windows), in UTC. Returns `result`, or `C_NULL` on
failure. On Windows, which has no `gmtime_r`, it is `_gmtime64_s`.

See also: `localtime_r`.
"""
@inline gmtime_r(timep::Ptr{Int64}, result::Ptr{UInt8}) = tm_r(timep, result, false)
"""
```julia
localtime_r(timep::Ptr{Int64}, result::Ptr{UInt8})
```
Libc `localtime_r`: break the time `timep` points to (seconds since the epoch, a `time_t`) into the fields of a `struct tm`
at `result` (with room for it: 56 bytes on 64-bit systems, 36 on Windows), in the local time zone. Returns `result`, or
`C_NULL` on failure. On Windows, which has no `localtime_r`, it is `_localtime64_s`.

See also: `gmtime_r`.
"""
@inline localtime_r(timep::Ptr{Int64}, result::Ptr{UInt8}) = tm_r(timep, result, true)
@inline function tm_r(timep::Ptr{Int64}, result::Ptr{UInt8}, local_time::Bool)
    @assert Int===Int64
    if target_iswindows()
        status = if local_time
            Base.llvmcall(("""
            declare i32 @_localtime64_s(i8*, i64*)
            define i32 @main(i8* %result, i64* %timep) #0 {
            entry:
              %status = call i32 (i8*, i64*) @_localtime64_s(i8* %result, i64* %timep)
              ret i32 %status
            }
            attributes #0 = { alwaysinline nounwind ssp uwtable }
            """, "main"), Int32, Tuple{Ptr{UInt8}, Ptr{Int64}}, result, timep)
        else
            Base.llvmcall(("""
            declare i32 @_gmtime64_s(i8*, i64*)
            define i32 @main(i8* %result, i64* %timep) #0 {
            entry:
              %status = call i32 (i8*, i64*) @_gmtime64_s(i8* %result, i64* %timep)
              ret i32 %status
            }
            attributes #0 = { alwaysinline nounwind ssp uwtable }
            """, "main"), Int32, Tuple{Ptr{UInt8}, Ptr{Int64}}, result, timep)
        end
        return status == 0 ? result : Ptr{UInt8}(C_NULL)
    elseif local_time
        return Base.llvmcall(("""
        declare i8* @localtime_r(i64*, i8*)
        define i8* @main(i64* %timep, i8* %result) #0 {
        entry:
          %tm = call i8* (i64*, i8*) @localtime_r(i64* %timep, i8* %result)
          ret i8* %tm
        }
        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Ptr{UInt8}, Tuple{Ptr{Int64}, Ptr{UInt8}}, timep, result)
    else
        return Base.llvmcall(("""
        declare i8* @gmtime_r(i64*, i8*)
        define i8* @main(i64* %timep, i8* %result) #0 {
        entry:
          %tm = call i8* (i64*, i8*) @gmtime_r(i64* %timep, i8* %result)
          ret i8* %tm
        }
        attributes #0 = { alwaysinline nounwind ssp uwtable }
        """, "main"), Ptr{UInt8}, Tuple{Ptr{Int64}, Ptr{UInt8}}, timep, result)
    end
end

## ---
