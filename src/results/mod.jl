"""
$DEFLIST
"""
module Results

using Jieko: @pub, DEF, DEFLIST
using ..Data: @data, isa_variant
using ..Derive: @derive
using ..Match: @match

include("types.jl")
include("unwrap.jl")

end # Results
