using Test

@testset "data" begin
    include("data/mod.jl")
end

@testset "match" begin
    include("match/mod.jl")
end

@testset "derive" begin
    include("derive/mod.jl")
end

@testset "results" begin
    include("results/mod.jl")
end

@testset "expansion snapshots" begin
    include("snapshot/mod.jl")
end

@testset "perf regression" begin
    include("perf.jl")
end
