---
title: Result and Option Types
description: Return expected failures as values with Moshi.Results.
---

Some failures are expected, such as bad user input. Return these failures as values. The return
type then tells the caller about them. Keep exceptions for bugs.

`Moshi.Results` provides two types for this, as Rust does:

- `Result.Type{T,E}` is `Result.Ok(success)` or `Result.Err(err)`.
- `Option.Type{T}` is `Option.Some(content)` or `Option.None()`.

Both are ordinary [`@data`](/start/algebra-data-type) types.

## Return a Result

```julia
using Moshi.Match: @match
using Moshi.Results: Result, Option, is_error, unwrap, unwrap_error, unwrap_or, @?

function reciprocal(x::Integer)::Result.Type{Float64,String}
    iszero(x) && return Result.Err("division by zero")
    return Result.Ok(1 / x)
end
```

```julia
julia> reciprocal(4)
Result.Ok{Float64, String}(0.25)

julia> reciprocal(0)
Result.Err{Float64, String}("division by zero")
```

Always annotate the return type. Julia converts the result to that type. Before the conversion,
`Result.Ok(0.25)` has the type `Result.Type{Float64,Union{}}`.

## Read a Result

Use `@match` to handle both variants:

```julia
describe(x) = @match reciprocal(x) begin
    Result.Ok(inverse) => "got $inverse"
    Result.Err(err) => "failed: $err"
end
```

An arm can also leave the enclosing loop or function:

```julia
function sum_valid(xs)
    total = 0.0
    for x in xs
        total += @match reciprocal(x) begin
            Result.Ok(inverse) => inverse
            Result.Err(_) => continue
        end
    end
    return total
end
```

Use a function for the common cases:

| Function | `Ok(value)` or `Some(value)` | `Err(err)` | `None()` |
|----------|------------------------------|------------|----------|
| `is_error(x)` | `false` | `true` | `true` |
| `unwrap(x)` | `value` | throws | throws |
| `expect(x, message)` | `value` | throws with `message` | throws with `message` |
| `unwrap_or(x, default)` | `value` | `default` | `default` |
| `unwrap_or_else(f, x)` | `value` | `f(err)` | `f()` |
| `unwrap_error(x)` | throws (`Ok` only) | `err` | no method |

The functions throw `UnwrapError`. Its message shows the failure:

```julia
julia> unwrap(reciprocal(0))
ERROR: UnwrapError: expected a value (got `Result.Err{Float64, String}("division by zero")`)
```

## Pass a failure to the caller

`@?` returns the value, or returns the failure from the enclosing function:

```julia
function sum_reciprocals(x::Integer, y::Integer)::Result.Type{Float64,String}
    return Result.Ok(@?(reciprocal(x)) + @?(reciprocal(y)))
end
```

```julia
julia> sum_reciprocals(1, 2)
Result.Ok{Float64, String}(1.5)

julia> sum_reciprocals(1, 0)
Result.Err{Float64, String}("division by zero")
```

In a closure or a `do` block, `@?` returns from that closure. `foreach` then discards the failure.
Use a `for` loop to return from the outer function:

```julia
function sum_all(xs)::Result.Type{Float64,String}
    total = 0.0
    for x in xs
        total += @? reciprocal(x)
    end
    return Result.Ok(total)
end
```

## Compare results

`==` and `isequal` compare the contents, as they do for `Base.Some`. The type parameters can
differ:

```julia
julia> reciprocal(4) == Result.Ok(0.25)
true
```

## Move from ErrorTypes.jl

[ErrorTypes.jl](https://github.com/jakobnissen/ErrorTypes.jl) inspired this module. These names
differ:

| ErrorTypes.jl | Moshi |
|---------------|-------|
| `Result{T,E}` | `Result.Type{T,E}` |
| `Ok(x)`, `Err(e)` | the same, after `using Moshi.Results: Ok, Err` |
| `Option{T}` | `Option.Type{T}` |
| `some(x)`, `none`, `none(T)` | `Option.Some(x)`, `Option.None()`, `Option.None{T}()` |
| `@unwrap_or`, `map_or`, `and_then`, `flatten` | `@match` |

These behaviors differ:

- `Option` is a separate type. Use `@match` to change a `Result.Err` into an `Option.None`.
- `unwrap_or_else(f, x)` calls `f()` for `Option.None()`.
- `unwrap_error` accepts only a `Result`.
- The contents convert to the annotated types. A function annotated with
  `Result.Type{Float64,String}` can return `Result.Ok(1)`.
