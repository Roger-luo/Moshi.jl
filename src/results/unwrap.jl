const ResultOrOption = Union{Result.Type,Option.Type}

"""
$DEF

`unwrap`, `expect` and `unwrap_error` throw this error when `result` is the other variant.
"""
@pub struct UnwrapError <: Exception
    message::String
    result::ResultOrOption
end

function Base.showerror(io::IO, err::UnwrapError)
    return print(io, "UnwrapError: ", err.message, " (got `", err.result, "`)")
end

"""
$DEF

Return `true` if `x` is `Result.Err` or `Option.None`.
"""
@pub function is_error(x::ResultOrOption)::Bool
    return isa_variant(x, Result.Err) || isa_variant(x, Option.None)
end

"""
$DEF

Return the value in `x`. If `x` has no value, return `f(err)` for `Result.Err(err)`, or
`f()` for `Option.None()`.
"""
@pub function unwrap_or_else(f, x::ResultOrOption)
    return @match x begin
        Result.Ok(success) || Option.Some(success) => success
        Result.Err(err) => f(err)
        Option.None() => f()
    end
end

"""
$DEF

Return the value in `x`, or `default` if `x` has no value.
"""
@pub unwrap_or(x::ResultOrOption, default) = unwrap_or_else(Returns(default), x)

"""
$DEF

Return the value in `x`. Throw an `UnwrapError` with `message` if `x` has no value.
"""
@pub function expect(x::ResultOrOption, message::AbstractString)
    return unwrap_or_else((_...) -> throw(UnwrapError(message, x)), x)
end

"""
$DEF

Return the value in `x`. Throw an `UnwrapError` if `x` has no value.
"""
@pub unwrap(x::ResultOrOption) = expect(x, "expected a value")

"""
$DEF

Return the error in `x`. Throw an `UnwrapError` if `x` is `Result.Ok`.
"""
@pub function unwrap_error(x::Result.Type)
    return @match x begin
        Result.Ok(_) => throw(UnwrapError("expected an error", x))
        Result.Err(err) => err
    end
end

"""
    @? expr

Return the value in the `Result` or `Option` that `expr` gives. If it has no value, return it
from the enclosing function, as `?` does in Rust.

Annotate the return type of the enclosing function. Julia converts the failure to that type.
In a closure or a `do` block, the enclosing function is that closure.

```julia
function sum_reciprocals(x::Integer, y::Integer)::Result.Type{Float64,String}
    return Result.Ok(@?(reciprocal(x)) + @?(reciprocal(y)))
end
```
"""
@pub macro var"?"(expr)
    return quote
        local x = $(esc(expr))
        is_error(x) && return x
        unwrap(x)
    end
end
