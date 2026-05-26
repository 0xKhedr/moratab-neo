# Database

This database models business data as domain tables backed by a shared entity graph. Domain tables store the resource-specific fields, while `graph.entities` and `graph.closure` provide shared identity, ancestry, authorization scope, and lifecycle behavior across the system.

## Core Idea

Every graph-aware table has an `id` that is also a `graph.entities.id`. This makes rows from different tables addressable through one common entity layer.

The graph layer is used for:

- hierarchical ownership and containment
- inherited permits
- soft-delete retention
- restoring or hard-deleting graph-aware resources
- cross-table authorization checks without table-specific ancestry joins

## Schemas

### `graph`

The `graph` schema stores cross-table structure.

| Table | Purpose |
| --- | --- |
| `graph.entities` | Shared identity table for graph-aware rows. Stores `id` and source table `type`. |
| `graph.closure` | Closure table containing every entity-to-ancestor relationship and its `distance`. |

### `public`

The `public` schema stores application resources, permits, lifecycle helpers, and utility functions.

Current and planned resource tables include:

- `organizations`
- `profiles`
- `clients`
- `folders`
- `properties`
- `units`
- `contracts`
- `schedules`
- `charges`
- `payments`
- `allocations`
- `permits`
- `landfill`

`profiles` are the application-level representation of authenticated users. A profile is tied one-to-one to `auth.users` through `public.profiles.user`.

## Entity Hierarchy

Organizations are the root container for business resources. Users/profiles are graph-aware principals for authentication, audit fields, and permits, but they do not parent organization resources.

Direct descendants of organizations are:

- clients
- folders
- properties
- units

Folders can contain:

- properties
- units

Properties can contain:

- units

Units can contain:

- contracts

Contracts have two parents:

- the unit the contract belongs to
- the client participating in the contract

Contracts can contain:

- schedules
- charges
- payments

Schedules can contain:

- charges

Charges and payments are linked through allocations. This is a many-to-many relationship:

- one charge can be paid by many payments
- one payment can be allocated to many charges
- `allocations` is the join table between them

Conceptually:

```text
organizations
  -> clients
  -> folders
       -> properties
            -> units
                 -> contracts
                      -> schedules
                           -> charges
                      -> charges
                      -> payments
  -> properties
       -> units
            -> contracts
  -> units
       -> contracts

clients -> contracts

profiles/users
  (permission principals, not resource parents)

charges <- allocations -> payments
```

The graph is not a strict single-parent tree. Some entities, such as contracts, intentionally have more than one parent. The closure table makes that multi-parent ancestry queryable in the same way as normal containment.

## `graph.entities`

`graph.entities` is the shared type table for the database.

```sql
CREATE TABLE graph.entities (
    id   UUID PRIMARY KEY,
    type regclass NOT NULL
);
```

Each graph-aware domain row registers itself here before insert through `public.tgfn_register_entity()`.

The domain row owns its business columns. `graph.entities` owns the cross-table identity. Domain rows reference `graph.entities(id)` with cascading update and delete behavior.

## `graph.closure`

`graph.closure` stores ancestor relationships for every graph entity.

```sql
CREATE TABLE graph.closure (
    entity   UUID NOT NULL REFERENCES graph.entities(id) ON DELETE CASCADE,
    ancestor UUID NOT NULL REFERENCES graph.entities(id) ON DELETE CASCADE,
    distance SMALLINT NOT NULL CHECK (distance >= 0),

    PRIMARY KEY (entity, ancestor)
);
```

`distance` describes how far the ancestor is from the entity:

- `0`: self
- `1`: direct parent
- `2+`: higher ancestor

When a new entity is admitted into the graph, `graph.closure_fn_admit_entity(p_entity, p_parents)` inserts:

- all inherited ancestors from the provided parents
- a self-row for the entity at distance `0`

This makes authorization and ancestry checks fast because they read precomputed paths instead of running recursive queries on every request.

Implementation note: the intended model requires self-rows because direct permits depend on them. The current `closure.sql` file includes `CHECK (entity <> ancestor)`, which conflicts with the `distance = 0` self-row inserted by `graph.closure_fn_admit_entity()`. That constraint should be removed or adjusted before the closure procedure is used.

## Permits

Permits are hierarchical.

If a profile has a permit over an ancestor, the same permit applies to that ancestor's descendants. When more than one permit could apply, the closest ancestor or self wins.

`public.permits` stores:

- `profile`: who receives the permit
- `entity`: where the permit applies
- `authority`: the permission level
- `is_active`: whether the permit currently applies

Available authority levels are:

```sql
'absent', 'default', 'sovereign', 'absolute'
```

The lookup function is `public.fn_get_authority(p_profile, p_entity)`. It joins permits against `graph.closure`, filters active permits for the requested profile, and orders by:

1. closest ancestor first through `distance ASC`
2. strongest authority first through `authority DESC`

This means a permit on a unit overrides a permit on its organization for that unit's descendants. A direct permit on the target entity overrides inherited permits.

When an organization is created, `public.organizations_tgfn_register_owner()` creates an active `absolute` permit for the creator.

## Soft Delete and Landfill

Client-facing deletes are soft deletes.

When a graph-aware public table row is deleted, `public.tgfn_soft_delete()` stores the deleted row in `public.landfill`:

```sql
CREATE TABLE public.landfill (
    id         UUID PRIMARY KEY REFERENCES graph.entities(id) ON DELETE CASCADE,
    data       jsonb NOT NULL,
    deleted_by UUID,
    deleted_at timestamptz NOT NULL DEFAULT CURRENT_TIMESTAMP
);
```

`landfill.data` stores the deleted row as JSONB without the `id`. The `id` remains the same graph entity id.

While a row is in `landfill`:

- its `graph.entities` row remains
- its `graph.closure` rows remain
- its graph ancestry and authorization context remain available
- the item can be restored using the preserved graph identity and serialized data

Hard delete happens by deleting from `public.landfill`. The `tg_hard_delete` trigger then deletes the corresponding `graph.entities` row. Because graph tables reference `graph.entities` with `ON DELETE CASCADE`, hard deletion removes the entity and its closure rows.

`graph.entities` also has a hard-delete trigger that sets `app.hard_delete = TRUE`, allowing soft-delete triggers to distinguish intentional hard deletion from normal client-facing deletion.

## Common Triggers

Graph-aware tables follow this trigger pattern:

| Trigger | Timing | Purpose |
| --- | --- | --- |
| `tg_register_entity` | `BEFORE INSERT` | Inserts the row id and table type into `graph.entities`. |
| `tg_update_timestamp` | `BEFORE UPDATE` | Maintains `updated_at` and `updated_by`. |
| `tg_soft_delete` | `AFTER DELETE` | Writes deleted rows into `public.landfill` unless hard delete is active. |

The current SQL applies registration, timestamp, and soft-delete triggers to `organizations`, `profiles`, and `permits`; see the implementation notes below for the timestamp timing adjustment. `contracts` already references `units`, `clients`, and `graph.entities`; its lifecycle triggers should follow the same pattern when completed.

## Current Implementation Status

Implemented in SQL:

- common domains and permit authority enum
- shared trigger functions
- `graph.entities`
- `graph.closure`
- `public.organizations`
- `public.profiles`
- `public.contracts`
- `public.permits`
- `public.landfill`
- `public.fn_get_authority`
- organization owner permit registration

Placeholder files currently exist for:

- `clients`
- `folders`
- `properties`
- `units`
- `schedules`
- `charges`
- `payments`
- `allocations`

Those tables should follow the same graph-aware pattern when filled in: primary key references `graph.entities(id)`, insert registration, closure admission, timestamp maintenance, and landfill soft delete where applicable.

Known implementation notes:

- `graph.closure` needs to allow self-rows at `distance = 0`.
- Timestamp maintenance should run before update if it mutates `NEW.updated_at` and `NEW.updated_by`.

## Design Notes

This design intentionally chooses a closure table over recursive ancestry lookup. Authorization is a hot path, so ancestry is precomputed at write time and read cheaply at permission-check time.

The tradeoff is additional write-time maintenance and more stored rows in `graph.closure`, but the payoff is predictable authorization lookup across heterogeneous tables and multi-parent relationships.

Soft deletion is separated from active resource tables through `public.landfill`. This keeps active tables clean while preserving deleted item data and graph context until a hard delete is explicitly performed.
