using Test
using Moshi.Data:
    @data,
    isa_variant,
    variants,
    variant_fieldtypes,
    variant_getfield,
    variant_fieldnames,
    IllegalDispatch

@data Option{T} begin
    Some(T)
    None()
end

@testset "Option{T}" begin
    @test variants(Option.Type) == (Option.Some, Option.None)
    @test variants(Option.Type{Float64}) == (Option.Some{Float64}, Option.None{Float64})
    @test variant_fieldnames(Option.Some) == (1,)
    @test variant_fieldnames(Option.Some{Float64}) == (1,)
    @test variant_fieldtypes(Option.Some) == (Any,)
    @test variant_fieldtypes(Option.Some{Float64}) == (Float64,)

    @testset "cons" begin
        x = Option.Some(1)
        @test isa_variant(x, Option.Some)
        @test variant_getfield(x, Option.Some, 1) == 1
        @test variant_getfield(x, Option.Some{Int}, 1) == 1
        @test_throws ErrorException variant_getfield(x, Option.Some{Float64}, 1)

        x = Option.Some{Float64}(1)
        @test isa_variant(x, Option.Some{Float64})
        x = Option.None()
        @test isa_variant(x, Option.None)
        @test !isa_variant(Option.None{Float64}(), Option.None{Int})
        @test isa_variant(Option.None{Float64}(), Option.None{Float64})
    end

    function foo(x::Option.Type{Int})::Option.Type{Int}
        if isa_variant(x, Option.Some)
            return Option.None()
        else
            return Option.Some(2)
        end
    end

    @testset "convert" begin
        isa_variant(foo(Option.Some(1)), Option.None{Int})
        isa_variant(foo(Option.Some(1)), Option.None{Float64})
    end

    @testset "reflection" begin
        @test variant_fieldtypes(Option.Some(1)) == (Int,)
        @test variant_fieldtypes(Option.Some{Int}) == (Int,)
    end
end # Option{T}

@data Two{A,B} begin
    One(A)
    Other(B)
end

@testset "partially parametrized variant types" begin
    x = Two.One{String,Int}("a")
    @test isa_variant(x, Two.One{String})
    @test isa_variant(x, Two.One{<:AbstractString})
    @test !isa_variant(x, Two.One{Int})
    @test !isa_variant(x, Two.Other{String})
    @test isa_variant(Option.Some(1), Option.Some{<:Real})
    @test !isa_variant(Option.Some("a"), Option.Some{<:Real})
    @test variant_getfield(x, Two.One{String}, 1) == "a"
    @test_throws ErrorException variant_getfield(x, Two.One{Int}, 1)
end

@data Limits{T<:Real,S} begin
    Bounded(T)
    Free(S)
    Nested(Limits{T,S})
end

@data Sized{N} begin
    Nil()
    Tup(NTuple{N,Int})
end

@testset "field types of a variant with open type parameters" begin
    @test variant_fieldtypes(Limits.Bounded) == (Real,)
    @test variant_fieldtypes(Limits.Free) == (Any,)
    @test variant_fieldtypes(Limits.Nested) == (Limits.Type{T,S} where {T<:Real,S},)
    @test variant_fieldtypes(Sized.Tup) == (NTuple{N,Int} where {N},)
    @test variant_fieldtypes(Limits.Bounded{Int,String}) == (Int,)
end
