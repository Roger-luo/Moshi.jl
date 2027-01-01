@data Result{T,E} begin
    "The success variant of a `Result`. It holds a value of type `T`."
    Ok(T)

    "The failure variant of a `Result`. It holds an error of type `E`."
    Err(E)
end

"""
    Result.Type{T,E}

The return type of a function that can fail: `Result.Ok(success)` or `Result.Err(err)`.

Annotate the return type of the function. Julia converts the result to that type. Before the
conversion, `E` is `Union{}` in `Result.Ok(success)`, and `T` is `Union{}` in `Result.Err(err)`.

```julia
function reciprocal(x::Integer)::Result.Type{Float64,String}
    iszero(x) && return Result.Err("division by zero")
    return Result.Ok(1 / x)
end
```
"""
Result

@data Option{T} begin
    "The variant of an `Option` with a value of type `T`."
    Some(T)

    "The variant of an `Option` without a value."
    None()
end

"""
    Option.Type{T}

An optional value: `Option.Some(content)` or `Option.None()`. Use it in place of `Result` when
a failure needs no explanation.
"""
Option

using .Result: Ok, Err

@static if VERSION > v"1.11-"
    eval(Expr(:public, :Result, :Option, :Ok, :Err))
end

@derive Result[Show, Hash]
@derive Option[Show, Hash]

Result.Ok(success::T) where {T} = Result.Ok{T,Union{}}(success)
Result.Err(err::E) where {E} = Result.Err{Union{},E}(err)

function Base.convert(::Type{Result.Type{T,E}}, x::Result.Type) where {T,E}
    return @match x begin
        Result.Ok(success) => Result.Ok{T,E}(success)
        Result.Err(err) => Result.Err{T,E}(err)
    end
end

function Base.convert(::Type{Option.Type{T}}, x::Option.Type) where {T}
    return @match x begin
        Option.Some(content) => Option.Some{T}(content)
        Option.None() => Option.None{T}()
    end
end

# `@derive` compares only values with equal type parameters. Compare the contents, as
# `Base.Some` does, so that `reciprocal(4) == Result.Ok(0.25)`.
for equal in (:(==), :isequal)
    @eval function Base.$equal(x::Result.Type, y::Result.Type)
        return @match (x, y) begin
            (Result.Ok(a), Result.Ok(b)) => $equal(a, b)
            (Result.Err(a), Result.Err(b)) => $equal(a, b)
            _ => false
        end
    end

    @eval function Base.$equal(x::Option.Type, y::Option.Type)
        return @match (x, y) begin
            (Option.Some(a), Option.Some(b)) => $equal(a, b)
            (Option.None(), Option.None()) => true
            _ => false
        end
    end
end
