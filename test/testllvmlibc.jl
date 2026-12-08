## --- Malloc and free!

    p = malloc(100)
    @test isa(p, Ptr)
    @test free(p) == 0

    p = malloc(0x10)
    @test isa(p, Ptr)
    @test free(p) == 0

    p = malloc(Int16(100))
    @test isa(p, Ptr)
    @test free(p) == 0

    p = calloc(100*sizeof(Int64))
    @test isa(p, Ptr)
    @test MallocArray{Int64}(p, 10, 10) == fill(0,10,10)
    @test free(p) == 0

## --- memcpy, memcmp, etc.

    a = MallocArray{Float64}(undef, 100)
    @test memcpy!(a, ones(100)) == 0
    @test a == ones(100)

    @test memcmp(a, a, 100) === Int32(0)
    @test memcmp(c"foo", c"foo", 3) === Int32(0)
    @test memcmp(c"foo", "foo", 3) === Int32(0)
    @test memcmp(c"foo", c"bar", 3) != 0

    @test memset!(a, 0) === Int32(0)
    @test a == zeros(100)

    free(a)

## --- Other libc utility functions

    @test usleep(1000) === Int32(0)

    @test isa(StaticTools.time(), Int64)
    @test StaticTools.time() > 10^9

    # memcmp on non-byte pointers must compare, not copy
    a, b = [1.0, 2.0], [1.0, 3.0]
    @test memcmp(pointer(a), pointer(b), 8) == 0
    @test memcmp(pointer(a), pointer(b), 16) != 0
    @test a == [1.0, 2.0] && b == [1.0, 3.0]

@testset "Entropy and time" begin
    # random bytes
    buffer = MallocString(undef, 33)
    memset!(pointer(buffer), 0x00, 33)
    @test getentropy(pointer(buffer), 32) == 0
    @test any(!iszero, (unsafe_load(pointer(buffer), i) for i in 1:32)) # (all zero, once in 2^256)
    @test unsafe_load(pointer(buffer), 33) == 0x00 # (and no more than asked for)
    free(buffer)

    # broken-down time: `struct tm` has ints for the second, minute, hour, day of the month (from 1), month (from 0) and year (from 1900)
    t = Ref(86400 * 400) # (5 February 1971, in UTC)
    tm = MallocString(undef, 128)
    memset!(pointer(tm), 0x00, 128)
    GC.@preserve t begin
        @test gmtime_r(Base.unsafe_convert(Ptr{Int64}, t), pointer(tm)) == pointer(tm)
        fields = ntuple(i -> Int(unsafe_load(Ptr{Int32}(pointer(tm)), i)), 6)
        @test fields == (0, 0, 0, 5, 1, 71)
        @test localtime_r(Base.unsafe_convert(Ptr{Int64}, t), pointer(tm)) == pointer(tm)
        @test Int(unsafe_load(Ptr{Int32}(pointer(tm)), 6)) in (70, 71) # (the day before or the day itself, by the time zone)
    end
    free(tm)
end

# Clocks
@testset "time_ns and realtime_ns" begin
    t1 = StaticTools.time_ns()
    usleep(5000)
    t2 = StaticTools.time_ns()
    @test t2 > t1
    @test t2 - t1 >= 4_000_000 # (at least what was slept: 5 ms, less a little)
    @test t2 - t1 < 10_000_000_000
    @test StaticTools.time_ns() isa UInt64 && StaticTools.realtime_ns() isa UInt64
    @test abs(StaticTools.realtime_ns() / 1e9 - Base.time()) < 5 # (the same time of day as Julia's)
    @test abs(StaticTools.realtime_ns() ÷ 1_000_000_000 - StaticTools.time()) <= 1
end

# Stopping the program: `exit` does not return, and is inferred so
@testset "exit and unreachable" begin
    @test Base.return_types(StaticTools.exit, Tuple{Int32}) == [Union{}]
    @test Base.return_types(StaticTools.exit, Tuple{Int}) == [Union{}]
    @test Base.return_types(StaticTools.unreachable, Tuple{}) == [Union{}]
    # (so that a branch that ends in it does not add a type to the result)
    stops(x::Int) = x > 0 ? x : StaticTools.exit(1)
    @test Base.return_types(stops, Tuple{Int}) == [Int]
end

# Growing and moving memory
@testset "realloc and memmove!" begin
    p = malloc(10)
    unsafe_store!(p, 0x2a)
    q = realloc(p, 100000)
    @test q != C_NULL
    @test unsafe_load(q) == 0x2a # (what was there stays)
    @test realloc(C_NULL, 16) != C_NULL # (`malloc` of a null pointer)
    @test free(q) == 0
    # a pointer to another type, a size that is not an `Int`
    r = realloc(Ptr{Float64}(malloc(8)), 0x20)
    @test r isa Ptr{UInt8} && r != C_NULL
    free(r)

    # shifting the elements of an array along itself, where `memcpy!` would not do
    a = [1, 2, 3, 4, 5]
    @test GC.@preserve(a, memmove!(pointer(a, 2), pointer(a, 1), 4)) == 0
    @test a == [1, 1, 2, 3, 4]
    b = [1, 2, 3, 4, 5]
    GC.@preserve b memmove!(pointer(b, 1), pointer(b, 2), 4)
    @test b == [2, 3, 4, 5, 5]
    @test memmove!(zeros(3), [1.0, 2.0, 3.0]) == 0
end

# Looking in strings and memory
@testset "strcmp, strchr, strstr, memchr, strnlen" begin
    @test strcmp(c"foo", c"foo") == 0
    @test strcmp(c"foo", c"fop") < 0 && strcmp(c"fop", c"foo") > 0
    @test strcmp(c"foo", "foo") == 0
    @test strncmp(c"foobar", c"foobaz", 5) == 0
    @test strncmp(c"foobar", c"foobaz", 6) < 0
    s = c"hello world"
    @test strchr(s, UInt8('o')) - pointer(s) == 4
    @test strchr(s, 'z') == C_NULL
    @test strstr(s, c"wor") - pointer(s) == 6
    @test strstr(s, c"xyz") == C_NULL
    @test memchr(s, UInt8('w'), 11) - pointer(s) == 6
    @test memchr(s, UInt8('w'), 6) == C_NULL # (not in the first 6 bytes)
    @test strnlen(c"hello", 3) == 3
    @test strnlen(c"hello", 100) == 5
    @test strnlen(c"", 10) == 0
end

# The environment, and flushing what was printed
@testset "getenv and fflush" begin
    @test getenv(c"PATH") != C_NULL
    @test strlen(getenv(c"PATH")) > 0
    @test getenv(c"STATICTOOLS_THIS_IS_NOT_SET") == C_NULL
    if !Sys.iswindows()
        withenv("STATICTOOLS_TEST_VARIABLE" => "value") do
            # (the environment that the C library has is that of the process: `withenv` changes it, with `setenv`)
            @test unsafe_string(getenv(c"STATICTOOLS_TEST_VARIABLE")) == "value"
        end
    end
    # (not on Windows: the C library has a copy of the environment of its own, which `withenv` does not change, and the one that `getenv` looks
    # in is not the one of an `_putenv_s` that is called from here, as there can be several C libraries in the process)
    @test fflush(stdoutp()) == 0
    @test fflush(stderrp()) == 0
    @test fflush() == 0
end

# Stopping the program without a return
@testset "abort and atexit" begin
    @test Base.return_types(StaticTools.abort, Tuple{}) == [Union{}]
    @test Base.return_types(StaticTools.atexit, Tuple{Ptr{Cvoid}}) == [Int32]
end

# File descriptors
@testset "fwrite, fread!, pipe, fclose, dup of a descriptor" begin
    r, w = StaticTools.pipe()
    @test r >= 0 && w >= 0 && r != w
    @test StaticTools.fwrite(w, c"hello", 5) == 5
    buf = zeros(UInt8, 8)
    @test fread!(buf, r, 8) == 5
    @test String(buf[1:5]) == "hello"
    @test StaticTools.isatty(r) == false
    Sys.iswindows() || @test StaticTools.isatty(-1) == false # (the C library of Windows stops the program at a descriptor that is not one)
    # a copy of the writing end writes to the same pipe, and `dup2` puts one where another was
    w2 = StaticTools.dup(w)
    @test w2 >= 0 && w2 != w
    @test StaticTools.fwrite(w2, c"abc", 3) == 3
    @test StaticTools.fclose(w2) == 0
    @test fread!(buf, r, 8) == 3
    w3 = StaticTools.dup(w)
    @test StaticTools.dup2(w, w3) == (Sys.iswindows() ? 0 : w3)
    @test StaticTools.fclose(w3) == 0
    # (the end of the file: nothing is written to the pipe any more, once all of the writing ends are closed)
    @test StaticTools.fclose(w) == 0
    @test fread!(buf, r, 8) == 0
    @test StaticTools.fclose(r) == 0
    # (a descriptor that is closed already, or is not one: the C library of Windows stops the program, and does not give the error)
    if !Sys.iswindows()
        @test StaticTools.fclose(r) != 0
        @test StaticTools.fwrite(-1, c"x", 1) < 0
    end
end

@testset "fileno, ftruncate, ungetc" begin
    @test StaticTools.fileno(stdoutp()) == 1 && StaticTools.fileno(stderrp()) == 2
    path = tempname()
    fp = fopen(path, c"w+")
    @test fp != C_NULL
    @test StaticTools.ftruncate(StaticTools.fileno(fp), 10) == 0
    @test fclose(fp) == 0
    @test filesize(path) == 10
    write(path, "abc")
    fp = fopen(path, c"r")
    c = StaticTools.getc(fp)
    @test c == Int32('a')
    @test ungetc(c, fp) == c
    @test StaticTools.getc(fp) == c # (the byte is read again)
    @test StaticTools.getc(fp) == Int32('b')
    @test fclose(fp) == 0
    rm(path)
end

@testset "getpid, getrlimit, dlerror, dladdr" begin
    @test StaticTools.getpid() == Libc.getpid()
    cur, max = StaticTools.getrlimit(StaticTools.RLIMIT_STACK)
    Sys.iswindows() ? (@test (cur, max) == (0, 0)) : (@test cur > 0 && max >= cur)
    if !Sys.iswindows()
        @test StaticTools.dlopen(c"/nonexistent/StaticToolsNoSuchLibrary.so") == C_NULL
        # (what the loader said is not kept for a call from here: Julia's own use of the loader takes it; the program in `scripts/libc_extras.jl` shows it)
        @test StaticTools.dlerror() isa Ptr{UInt8}
        # where a function that the process has is: the file that it is in, which has a name
        symbol = StaticTools.dlsym(StaticTools.RTLD_DEFAULT, c"strlen")
        info = mzeros(UInt, 4)
        @test symbol != C_NULL
        @test StaticTools.dladdr(symbol, pointer(info)) != 0
        @test info[1] != 0 && strlen(Ptr{UInt8}(info[1])) > 0
        free(info)
    end
end
