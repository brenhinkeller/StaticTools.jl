# The functions of the C library for memory, strings, the environment and the end of the program: a buffer that
# grows, a shift along itself, a search, a variable, what is flushed, and the function that is called at the end
using StaticCompiler
using StaticTools

# (called by the system when the program ends: it has to be made, and is not called by the program)
function say_goodbye()
    puts(c"goodbye")
    return nothing
end

function libc_extras(argc::Int, argv::Ptr{Ptr{UInt8}})
    # a buffer that grows
    p = malloc(4)
    unsafe_store!(p, 0x41)
    p = realloc(p, 100000)
    printf(c"%d\n", Int(unsafe_load(p)))
    free(p)
    # a shift along itself
    a = mfill(1.0, 5)
    for i in 1:5
        a[i] = i
    end
    memmove!(pointer(a) + 8, pointer(a), 4)
    printf(c"%d %d %d %d %d\n", Int(a[1]), Int(a[2]), Int(a[3]), Int(a[4]), Int(a[5]))
    free(a)
    # strings
    s = c"hello world" # (one string: two literals of the same text are one object on some systems, and two on others)
    printf(c"%d %d\n", Int(strstr(s, c"wor") - pointer(s)), Int(strnlen(c"hello", 3)))
    # the environment
    printf(c"%d\n", Int(getenv(c"STATICTOOLS_THIS_IS_NOT_SET") == C_NULL))
    # what the loader says of a library that it does not find (nothing, where the system has no `dlerror`)
    StaticTools.dlopen(c"/nonexistent/StaticToolsNoSuchLibrary.so")
    printf(c"%d\n", Int(StaticTools.dlerror() != Ptr{UInt8}(0)))
    # what is printed is out before the program stops, with `abort`, if it is flushed
    StaticTools.atexit(Ptr{Cvoid}(@externptr say_goodbye::UInt8))
    fflush()
    argc > 1 && StaticTools.abort()
    return 0
end

# Attempt to compile
path = compile_executable(libc_extras, (Int64, Ptr{Ptr{UInt8}}), "./"; also_expose = [(say_goodbye, ())])
