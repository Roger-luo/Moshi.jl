"""
Up to `limit` patterns, each matching only values in `space`. A position that excludes
variants shows the other variants of their `@data` types. A position that excludes only
literals shows as `_`, which also covers those literals; a `Bool` position that excludes one
literal shows as the other.

A field of an open type parameter reads as the bound of the parameter, often `Any`. When the
excluded values cover one whole type, or come from several types, such a position has no
examples, since the parameter may be that type. A `Union` field names its types, so its
leftover values show as `_`.
"""
function examples(space::Alt, limit::Int)::Vector{Space}
    found = Space[]
    for member in space.alts
        length(found) < limit || break
        append!(found, examples(member, limit - length(found)))
    end
    return found
end
function examples(space::Ctor, limit::Int)::Vector{Space}
    choices = [examples(field, limit) for field in space.fields]
    combos = Iterators.take(Iterators.product(choices...), limit)
    return Space[Ctor(space.variant, collect(Space, combo)) for combo in combos]
end
examples(space::Lit, limit::Int)::Vector{Space} = Space[space]
function examples(space::Wild, limit::Int)::Vector{Space}
    flags = open_flags(space.literals)
    space.type === Bool && length(flags) == 1 && return Space[only(flags)]
    adts = unique(Type[adt(variant) for variant in space.excluded])
    covered = isempty(flags) ? Type[adts; Bool] : adts
    isempty(covered) && return Space[ANY]
    named = space.type isa Union
    length(covered) == 1 || named || return Space[]
    variants = [v for data in adts for v in Data.variants(data) if admits(space, v)]
    isempty(variants) &&
        return named && !(space.type <: Union{covered...}) ? Space[ANY] : Space[]
    return Space[
        Ctor(variant, Space[ANY for _ in 1:Data.variant_nfields(variant)]) for
        variant in first(variants, limit)
    ]
end

"""
Up to `limit` patterns no arm surely matches. Empty unless the arms name variants of
exactly one `@data` type. Throws `OutOfSteps` when `budget` runs out.
"""
function missing_patterns(
    cases::Vector{Pattern.Type}, limit::Int, budget::Budget
)::Vector{Space}
    variants = foldl(top_variants!, cases; init=Type[])
    adts = unique(Type[adt(variant) for variant in variants])
    length(adts) == 1 || return Space[]
    unmatched = alt(budget, (full(variant) for variant in Data.variants(only(adts))))
    for case in cases
        unmatched = minus(budget, unmatched, lower(case, EXHAUST, budget))
    end
    return examples(unmatched, limit)
end

"Path of the `@data` module of `variant`, short when `scope` binds that module by name."
function data_path(variant::Type, scope::Module)::String
    data = parentmodule(adt(variant))
    name = nameof(data)
    isdefined(scope, name) && getfield(scope, name) === data && return string(name)
    return join(fullname(data), ".")
end

"`space` as pattern code that compiles in `scope`."
show_space(::Wild, scope::Module)::String = "_"
show_space(space::Lit, scope::Module)::String = repr(space.value)
function show_space(space::Ctor, scope::Module)::String
    name = string(data_path(space.variant, scope), ".", Data.variant_name(space.variant))
    return string(name, "(", join(show_space.(space.fields, Ref(scope)), ", "), ")")
end
