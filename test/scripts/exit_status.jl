# A branch that ends in `exit` gives the function the type of the other: `check` is `Int`, and the program does not have
# the code that a `Union{Nothing,Int}` or a `throw` would need. It exits with status 3 when it is given an argument.
using StaticCompiler
using StaticTools

check(x::Int) = x > 0 ? x : StaticTools.exit(3)

function exit_status(argc::Int, argv::Ptr{Ptr{UInt8}})
    n = check(2 - 2 * (argc - 1)) # (2 without arguments, 0 with one)
    printf(c"%d\n", n)
    return 0
end

# Attempt to compile
path = compile_executable(exit_status, (Int64, Ptr{Ptr{UInt8}}), "./")
