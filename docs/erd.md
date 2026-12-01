# Conceptual ERD

This is a conceptual model for the full product, not a Phase 0 migration. Phase 0 only
creates `app_metadata`.

```mermaid
erDiagram
    USER ||--o{ SESSION : authenticates
    USER ||--o{ RECOVERY_CODE : owns
    USER ||--o{ HOUSEHOLD_MEMBERSHIP : joins
    USER ||--o{ RECIPE_RATING : rates
    USER ||--o{ SHOPPING_LIST : creates
    USER ||--o{ PLANNED_MEAL : plans

    HOUSEHOLD ||--|| HOUSEHOLD_SETTINGS : configures
    HOUSEHOLD ||--o{ HOUSEHOLD_MEMBERSHIP : has
    HOUSEHOLD ||--o{ INVITATION : issues
    HOUSEHOLD ||--o{ RECIPE : owns
    HOUSEHOLD ||--o{ MEAL_PLAN : owns
    HOUSEHOLD ||--o{ SHOPPING_LIST : owns
    HOUSEHOLD ||--o{ INVENTORY_LOCATION : defines
    HOUSEHOLD ||--o{ INVENTORY_BATCH : owns
    HOUSEHOLD ||--o{ HOUSEHOLD_STAPLE : tracks
    HOUSEHOLD ||--o{ AUDIT_EVENT : records
    HOUSEHOLD ||--o{ CHANGE_LOG : emits
    HOUSEHOLD ||--o{ MEMBER_DIETARY_RESTRICTION : configures

    HOUSEHOLD_MEMBERSHIP }o--|| HOUSEHOLD : belongs_to
    HOUSEHOLD_MEMBERSHIP }o--|| USER : belongs_to
    INVITATION }o--|| HOUSEHOLD : grants_access_to
    INVITATION }o--|| USER : created_by
    INVITATION }o--|| USER : accepted_by

    INGREDIENT ||--o{ INGREDIENT_ALIAS : has
    INGREDIENT }o--|| INGREDIENT_CATEGORY : categorized_as
    INGREDIENT ||--o{ INGREDIENT_ALLERGEN : contains
    ALLERGEN ||--o{ INGREDIENT_ALLERGEN : applies_to
    UNIT }o--|| UNIT_DIMENSION : measured_in
    INGREDIENT }o--|| UNIT : default_unit

    RECIPE ||--o{ RECIPE_VERSION : versions
    RECIPE }o--|| RECIPE_VERSION : current_version
    RECIPE }o--|| CUISINE : cuisine
    RECIPE ||--o{ RECIPE_MEAL_FAMILY : suitable_for
    MEAL_FAMILY ||--o{ RECIPE_MEAL_FAMILY : includes
    RECIPE ||--o{ RECIPE_DIETARY_TAG : compatible_with
    DIETARY_TAG ||--o{ RECIPE_DIETARY_TAG : tags
    RECIPE ||--o{ RECIPE_TAG_LINK : tagged_with
    RECIPE_TAG ||--o{ RECIPE_TAG_LINK : labels
    RECIPE ||--o{ RECIPE_RATING : receives

    RECIPE_VERSION ||--o{ RECIPE_INGREDIENT : contains
    INGREDIENT ||--o{ RECIPE_INGREDIENT : used_in
    UNIT ||--o{ RECIPE_INGREDIENT : measured_in
    RECIPE_VERSION ||--o{ RECIPE_STEP : contains
    RECIPE_VERSION ||--o{ RECIPE_ALLERGEN : declares_may_contain
    ALLERGEN ||--o{ RECIPE_ALLERGEN : applies_to
    RECIPE_VERSION ||--o{ PLANNED_MEAL : cooked_as
    RECIPE_VERSION ||--o{ PREPARED_MEAL : prepared_as

    MEAL_PLAN ||--o{ PLANNED_MEAL : contains
    PLANNED_MEAL ||--o| PREPARED_MEAL : becomes
    PREPARED_MEAL ||--o{ LEFTOVER : produces
    PLANNED_MEAL }o--|| MEAL_FAMILY : meal_family

    SHOPPING_LIST ||--o{ SHOPPING_ITEM : contains
    SHOPPING_ITEM }o--o| INGREDIENT : references
    SHOPPING_ITEM }o--o| UNIT : measured_in
    SHOPPING_ITEM }o--o| RECIPE_VERSION : sourced_from_recipe
    SHOPPING_ITEM }o--o| PLANNED_MEAL : sourced_from_meal
    SHOPPING_LIST }o--o| USER : completed_by

    HOUSEHOLD_STAPLE }o--|| INGREDIENT : refers_to
    INVENTORY_LOCATION ||--o{ INVENTORY_BATCH : stores
    INVENTORY_BATCH }o--|| INGREDIENT : contains
    INVENTORY_BATCH }o--|| UNIT : measured_in
    INVENTORY_BATCH ||--o{ INVENTORY_TRANSACTION : changes
    INVENTORY_TRANSACTION }o--o| PREPARED_MEAL : consumed_by
    INVENTORY_TRANSACTION }o--o| LEFTOVER : relates_to

    MEMBER_DIETARY_RESTRICTION }o--|| USER : belongs_to
    MEMBER_DIETARY_RESTRICTION }o--|| DIETARY_TAG : restricts

    SYNC_OPERATION }o--|| HOUSEHOLD : scoped_to
    SYNC_OPERATION }o--|| USER : submitted_by
    CHANGE_LOG }o--|| HOUSEHOLD : scoped_to
    AUDIT_EVENT }o--|| USER : actor

    USER {
        uuid id PK
        text email UK
        text password_hash
        text display_name
        text status
        timestamptz created_at
    }
    SESSION {
        uuid id PK
        uuid user_id FK
        bytea refresh_token_hash
        timestamptz expires_at
        timestamptz revoked_at
    }
    RECOVERY_CODE {
        uuid id PK
        uuid user_id FK
        bytea code_hash
        timestamptz used_at
    }
    HOUSEHOLD {
        uuid id PK
        text name
        text timezone
        text locale
        text measurement_system
        text tracking_mode
    }
    HOUSEHOLD_SETTINGS {
        uuid household_id PK
        text week_start
        text currency
        int default_servings
    }
    HOUSEHOLD_MEMBERSHIP {
        uuid household_id PK
        uuid user_id PK
        text role
        timestamptz joined_at
    }
    INVITATION {
        uuid id PK
        uuid household_id FK
        text role
        bytea token_hash
        text status
        timestamptz expires_at
    }
    INGREDIENT {
        uuid id PK
        text canonical_name
        uuid default_unit_id FK
        uuid category_id FK
    }
    INGREDIENT_ALIAS {
        uuid id PK
        uuid ingredient_id FK
        text locale
        text alias
    }
    INGREDIENT_ALLERGEN {
        uuid ingredient_id PK
        uuid allergen_id PK
        boolean may_contain
    }
    ALLERGEN {
        uuid id PK
        text code UK
        text name
    }
    UNIT {
        uuid id PK
        text code UK
        uuid dimension_id FK
        numeric to_base_factor
    }
    UNIT_DIMENSION {
        uuid id PK
        text code UK
    }
    RECIPE {
        uuid id PK
        uuid household_id FK
        text title
        uuid current_version_id FK
        text status
    }
    RECIPE_VERSION {
        uuid id PK
        uuid recipe_id FK
        int version_number
        int servings
        timestamptz created_at
    }
    RECIPE_INGREDIENT {
        uuid id PK
        uuid recipe_version_id FK
        uuid ingredient_id FK
        numeric quantity
        uuid unit_id FK
        boolean optional
    }
    RECIPE_STEP {
        uuid id PK
        uuid recipe_version_id FK
        int step_number
        text instruction
    }
    RECIPE_ALLERGEN {
        uuid recipe_version_id PK
        uuid allergen_id PK
        text declaration
    }
    RECIPE_RATING {
        uuid id PK
        uuid user_id FK
        uuid recipe_id FK
        int score
        text note
    }
    MEAL_PLAN {
        uuid id PK
        uuid household_id FK
        date start_date
        date end_date
        text timezone
    }
    PLANNED_MEAL {
        uuid id PK
        uuid meal_plan_id FK
        date meal_date
        uuid meal_family_id FK
        uuid recipe_version_id FK
        int servings
        text status
    }
    PREPARED_MEAL {
        uuid id PK
        uuid household_id FK
        uuid planned_meal_id FK
        uuid recipe_version_id FK
        text title
        int cooked_servings
        timestamptz cooked_at
    }
    LEFTOVER {
        uuid id PK
        uuid prepared_meal_id FK
        numeric portions
        text storage_location
        date use_by
        text status
    }
    SHOPPING_LIST {
        uuid id PK
        uuid household_id FK
        text status
        timestamptz completed_at
    }
    SHOPPING_ITEM {
        uuid id PK
        uuid shopping_list_id FK
        uuid ingredient_id FK
        numeric quantity
        uuid unit_id FK
        text source
        boolean checked
    }
    INVENTORY_LOCATION {
        uuid id PK
        uuid household_id FK
        text name
    }
    INVENTORY_BATCH {
        uuid id PK
        uuid household_id FK
        uuid ingredient_id FK
        numeric quantity
        uuid unit_id FK
        uuid location_id FK
        date best_before
        date use_by
        text status
    }
    INVENTORY_TRANSACTION {
        uuid id PK
        uuid batch_id FK
        text kind
        numeric quantity_delta
        numeric resulting_quantity
        uuid actor_id FK
        timestamptz occurred_at
    }
    HOUSEHOLD_STAPLE {
        uuid household_id PK
        uuid ingredient_id PK
        text status
        uuid updated_by FK
        timestamptz updated_at
    }
    MEMBER_DIETARY_RESTRICTION {
        uuid id PK
        uuid user_id FK
        uuid household_id FK
        uuid dietary_tag_id FK
        boolean hard
    }
    DIETARY_TAG {
        uuid id PK
        text code UK
    }
    CUISINE {
        uuid id PK
        text code UK
    }
    MEAL_FAMILY {
        uuid id PK
        text code UK
    }
    RECIPE_TAG {
        uuid id PK
        uuid household_id FK
        text name
    }
    RECIPE_TAG_LINK {
        uuid recipe_id PK
        uuid recipe_tag_id PK
    }
    RECIPE_MEAL_FAMILY {
        uuid recipe_id PK
        uuid meal_family_id PK
    }
    RECIPE_DIETARY_TAG {
        uuid recipe_id PK
        uuid dietary_tag_id PK
    }
    SYNC_OPERATION {
        uuid id PK
        uuid operation_id UK
        uuid household_id FK
        uuid user_id FK
        text entity_type
        uuid entity_id
        text operation
        jsonb payload
        text result
    }
    CHANGE_LOG {
        bigint sequence PK
        uuid household_id FK
        text entity_type
        uuid entity_id
        text operation
        jsonb payload
        boolean tombstone
    }
    AUDIT_EVENT {
        uuid id PK
        uuid household_id FK
        uuid actor_id FK
        text entity_type
        uuid entity_id
        text action
        timestamptz occurred_at
    }
```

## Notes

- Join tables are shown where the relationship carries meaning; not every future column
  is listed.
- `RECIPE.current_version_id` must reference a version belonging to the same recipe.
- `PREPARED_MEAL` preserves the recipe version used at cooking time.
- `INVENTORY_TRANSACTION` is append-only; the batch quantity is a derived current value.
- `CHANGE_LOG.sequence` is per household, not a global sequence. A global `bigint`
  identity plus an indexed household sequence is an acceptable implementation.
- Soft-deleted rows require partial unique indexes; the diagram omits deletion columns.
