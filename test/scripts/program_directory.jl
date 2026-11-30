using StaticCompiler
using StaticTools

# Print the folder that the program is in, from the path of the program that the system gives
function program_directory(argc, argv)
    capacity = 4096
    buffer = MallocString(undef, capacity)
    n = program_directory!(buffer, capacity)
    puts(pointer(buffer))
    free(buffer)
    return n > 0 ? 0 : 1
end

# Attempt to compile
path = compile_executable(program_directory, (Int64, Ptr{Ptr{UInt8}}), "./")
