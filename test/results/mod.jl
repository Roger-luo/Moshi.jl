module TestResults
using Test
using Moshi.Match: @match
using Moshi.Results:
    Results,
    Result,
    Option,
    Ok,
    Err,
    UnwrapError,
    is_error,
    unwrap,
    unwrap_error,
    unwrap_or,
    unwrap_or_else,
    expect,
    @?

function reciprocal(x::Int)::Result.Type{Float64,String}
    iszero(x) && return Result.Err("division by zero")
    return Result.Ok(1 / x)
end

function sum_reciprocals(xs)::Result.Type{Float64,String}
    total = 0.0
    for x in xs
        total += @? reciprocal(x)
    end
    return Result.Ok(total)
end

function first_even(xs)::Option.Type{Int}
    for x in xs
        iseven(x) && return Option.Some(x)
    end
    return Option.None()
end

"Propagate a failure whose value type differs from the value type of this function."
half_first_even(xs)::Option.Type{Float64} = Option.Some(@?(first_even(xs)) / 2)

const SUCCESS = reciprocal(4)
const FAILURE = reciprocal(0)

@testset "construct and convert" begin
    @test Result.Ok(1) isa Result.Type{Int,Union{}}
    @test Result.Err("x") isa Result.Type{Union{},String}
    @test SUCCESS isa Result.Type{Float64,String}
    @test FAILURE isa Result.Type{Float64,String}
    @test first_even([1, 2]) isa Option.Type{Int}
    @test first_even([1]) isa Option.Type{Int}

    # the contents convert too, as for `Base.Some`
    @test unwrap(convert(Result.Type{Float64,String}, Result.Ok(1))) === 1.0
    @test unwrap_error(convert(Result.Type{Int,Float64}, Result.Err(1))) === 1.0
    @test unwrap(convert(Option.Type{Float64}, Option.Some(1))) === 1.0
    @test convert(Option.Type{Float64}, Option.None{Int}()) === Option.None{Float64}()

    for x in (SUCCESS, FAILURE, first_even([2]), first_even([1]), Option.None())
        @test convert(typeof(x), x) === x
    end

    @test_throws MethodError convert(Result.Type{Int,String}, Result.Err(1))
    @test_throws InexactError convert(Result.Type{Int,String}, Result.Ok(1.5))
    @test_throws MethodError convert(Result.Type{Int,String}, 1)
    @test_throws MethodError convert(Result.Type{Int,String}, Option.None())

    nested::Result.Type{Option.Type{Int},String} = Result.Ok(Option.None())
    @test unwrap(nested) === Option.None{Int}()

    results = Result.Type{Int,String}[Result.Ok(1), Result.Err("x")]
    @test is_error.(results) == [false, true]
end

@testset "compare by contents" begin
    for equal in (==, isequal)
        @test equal(SUCCESS, Result.Ok(0.25))
        @test equal(FAILURE, Result.Err("division by zero"))
        @test !equal(SUCCESS, Result.Ok(0.5))
        @test !equal(FAILURE, Result.Err("other"))
        @test !equal(Result.Ok(1), Result.Err(1))
        @test equal(Option.Some{Any}(1), Option.Some(1))
        @test equal(Option.None{Int}(), Option.None())
        @test !equal(Option.Some(1), Option.Some(2))
        @test !equal(Option.Some(1), Option.None())
        @test !equal(Option.None(), Option.Some(1))
        @test !equal(Result.Ok(1), Option.Some(1))
    end
    @test ismissing(Result.Ok(missing) == Result.Ok(1))
    @test isequal(Result.Ok(NaN), Result.Ok(NaN))
    @test Result.Ok(NaN) != Result.Ok(NaN)

    # values that are `isequal` have equal hashes
    @test hash(SUCCESS) == hash(Result.Ok(0.25))
    @test hash(FAILURE) == hash(Result.Err("division by zero"))
    @test hash(Option.None{Int}()) == hash(Option.None())
    @test hash(Result.Ok(1)) != hash(Result.Err(1))
end

@testset "show" begin
    @test repr(SUCCESS) == "Result.Ok{Float64, String}(0.25)"
    @test repr(FAILURE) == "Result.Err{Float64, String}(\"division by zero\")"
    @test repr(first_even([1])) == "Option.None{Int64}()"
end

@testset "match" begin
    describe(x) = @match x begin
        Result.Ok(value) => "got $value"
        Result.Err(err) => "failed: $err"
    end
    @test describe(SUCCESS) == "got 0.25"
    @test describe(FAILURE) == "failed: division by zero"

    bare(x) = @match x begin
        Ok(_) => :ok
        Err(_) => :err
    end
    @test bare(SUCCESS) === :ok
    @test bare(FAILURE) === :err
end

@testset "unwrap" begin
    some, none = first_even([1, 2]), first_even([1])

    @test !is_error(SUCCESS)
    @test is_error(FAILURE)
    @test !is_error(some)
    @test is_error(none)

    @test unwrap(SUCCESS) === 0.25
    @test unwrap(some) === 2
    @test expect(SUCCESS, "unused") === 0.25
    @test unwrap_error(FAILURE) == "division by zero"

    @test unwrap_or(SUCCESS, 0.0) === 0.25
    @test unwrap_or(FAILURE, 0.0) === 0.0
    @test unwrap_or(some, 0) === 2
    @test unwrap_or(none, 0) === 0

    @test unwrap_or_else(length, FAILURE) == length("division by zero")
    @test unwrap_or_else(() -> -1, none) === -1
    @test unwrap_or_else(_ -> error("not called"), SUCCESS) === 0.25
    @test unwrap_or_else(() -> error("not called"), some) === 2

    message(f) =
        try
            f()
        catch err
            sprint(showerror, err::UnwrapError)
        end
    @test message(() -> unwrap(FAILURE)) ==
        "UnwrapError: expected a value (got `Result.Err{Float64, String}(\"division by zero\")`)"
    @test message(() -> unwrap(none)) ==
        "UnwrapError: expected a value (got `Option.None{Int64}()`)"
    @test message(() -> expect(FAILURE, "`x` must not be zero")) ==
        "UnwrapError: `x` must not be zero (got `Result.Err{Float64, String}(\"division by zero\")`)"
    @test message(() -> unwrap_error(SUCCESS)) ==
        "UnwrapError: expected an error (got `Result.Ok{Float64, String}(0.25)`)"

    # `None` holds no error
    @test_throws MethodError unwrap_error(none)
    @test_throws MethodError unwrap(1)
end

@testset "@?" begin
    @test sum_reciprocals([1, 2, 4]) == Result.Ok(1.75)
    @test sum_reciprocals([1, 0, 4]) == FAILURE
    @test half_first_even([1, 4]) == Option.Some(2.0)
    @test half_first_even([1]) === Option.None{Float64}()

    # the macro evaluates its argument once
    calls = Ref(0)
    counted() = (calls[] += 1; SUCCESS)
    once()::Result.Type{Float64,String} = Result.Ok(@? counted())
    @test once() == SUCCESS
    @test calls[] == 1

    not_a_result() = @? 1
    @test_throws MethodError not_a_result()

    # a failure cannot become a failure of the other type
    mixed()::Result.Type{Int,String} = Result.Ok(@? first_even([1]))
    @test_throws MethodError mixed()
end

"A result whose variants are both `isbits`, so that it needs no allocation."
function checked_reciprocal(x::Int)::Result.Type{Float64,Int}
    iszero(x) && return Result.Err(x)
    return Result.Ok(1 / x)
end
function checked_sum(x::Int, y::Int)::Result.Type{Float64,Int}
    return Result.Ok(@?(checked_reciprocal(x)) + @?(checked_reciprocal(y)))
end
checked_value(x::Int, y::Int) = unwrap_or(checked_sum(x, y), 0.0)
allocations(x::Int, y::Int) = @allocated checked_value(x, y)

@testset "type stability and allocations" begin
    @test (@inferred reciprocal(4)) == SUCCESS
    @test (@inferred sum_reciprocals([1, 2])) == Result.Ok(1.5)
    @test (@inferred unwrap(SUCCESS)) === 0.25
    @test (@inferred unwrap_error(FAILURE)) == "division by zero"
    @test (@inferred unwrap_or(FAILURE, 0.0)) === 0.0
    @test (@inferred half_first_even([4])) == Option.Some(2.0)

    @test (@inferred checked_value(1, 2)) === 1.5
    @test checked_value(1, 0) === 0.0
    allocations(1, 2)
    @test allocations(1, 2) == 0
    @test allocations(1, 0) == 0
end

@testset "public names" begin
    @test isempty(detect_ambiguities(Results))
    @static if VERSION >= v"1.11-"
        for name in (
            :Result,
            :Option,
            :Ok,
            :Err,
            :UnwrapError,
            :is_error,
            :unwrap,
            :unwrap_error,
            :unwrap_or,
            :unwrap_or_else,
            :expect,
            Symbol("@?"),
        )
            @test Base.ispublic(Results, name)
        end
        @test !Base.ispublic(Results, :ResultOrOption)
    end
end

end # module TestResults
