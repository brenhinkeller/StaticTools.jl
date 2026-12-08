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
