-- Phase 3: meal plans, planned meals, prepared meals, leftovers,
-- shopping lists, and shopping list items.

CREATE TABLE meal_plans (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES households (id) ON DELETE CASCADE,
    start_date DATE NOT NULL,
    end_date DATE NOT NULL,
    created_by_user_id UUID NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT meal_plans_date_range CHECK (end_date >= start_date),
    CONSTRAINT meal_plans_household_range_key UNIQUE (household_id, start_date, end_date)
);

CREATE TABLE planned_meals (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES households (id) ON DELETE CASCADE,
    meal_plan_id UUID NOT NULL REFERENCES meal_plans (id) ON DELETE CASCADE,
    meal_date DATE NOT NULL,
    meal_family_code TEXT REFERENCES meal_families (code) ON DELETE RESTRICT,
    recipe_version_id UUID REFERENCES recipe_versions (id) ON DELETE RESTRICT,
    title TEXT,
    servings INT NOT NULL DEFAULT 2,
    notes TEXT NOT NULL DEFAULT '',
    status TEXT NOT NULL DEFAULT 'planned',
    sort_order INT NOT NULL DEFAULT 0,
    created_by_user_id UUID NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT planned_meals_servings_valid CHECK (servings BETWEEN 1 AND 100),
    CONSTRAINT planned_meals_status_valid
        CHECK (status IN ('planned', 'cooking', 'cooked', 'skipped', 'cancelled')),
    CONSTRAINT planned_meals_content_present
        CHECK (
            recipe_version_id IS NOT NULL
            OR (title IS NOT NULL AND char_length(btrim(title)) BETWEEN 1 AND 160)
        )
);

CREATE INDEX planned_meals_household_date_idx
    ON planned_meals (household_id, meal_date, sort_order, created_at);

CREATE TABLE prepared_meals (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES households (id) ON DELETE CASCADE,
    planned_meal_id UUID UNIQUE REFERENCES planned_meals (id) ON DELETE SET NULL,
    recipe_version_id UUID REFERENCES recipe_versions (id) ON DELETE RESTRICT,
    title TEXT NOT NULL,
    servings INT NOT NULL,
    cooked_by_user_id UUID NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
    cooked_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT prepared_meals_title_length CHECK (char_length(btrim(title)) BETWEEN 1 AND 160),
    CONSTRAINT prepared_meals_servings_valid CHECK (servings BETWEEN 1 AND 100)
);

CREATE INDEX prepared_meals_household_cooked_idx
    ON prepared_meals (household_id, cooked_at DESC);

CREATE TABLE leftovers (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES households (id) ON DELETE CASCADE,
    prepared_meal_id UUID NOT NULL REFERENCES prepared_meals (id) ON DELETE CASCADE,
    portions NUMERIC(8, 2) NOT NULL,
    storage_location TEXT NOT NULL DEFAULT 'fridge',
    use_by DATE,
    status TEXT NOT NULL DEFAULT 'available',
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT leftovers_portions_positive CHECK (portions > 0),
    CONSTRAINT leftovers_storage_valid
        CHECK (storage_location IN ('fridge', 'freezer', 'pantry')),
    CONSTRAINT leftovers_status_valid
        CHECK (status IN ('available', 'consumed', 'frozen', 'discarded'))
);

CREATE INDEX leftovers_household_status_idx
    ON leftovers (household_id, status, use_by);

CREATE TABLE shopping_lists (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES households (id) ON DELETE CASCADE,
    status TEXT NOT NULL DEFAULT 'active',
    created_by_user_id UUID NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
    completed_by_user_id UUID REFERENCES users (id) ON DELETE RESTRICT,
    completed_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT shopping_lists_status_valid
        CHECK (status IN ('active', 'completed', 'archived'))
);

CREATE UNIQUE INDEX shopping_lists_one_active_per_household_idx
    ON shopping_lists (household_id)
    WHERE status = 'active';

CREATE TABLE shopping_list_items (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES households (id) ON DELETE CASCADE,
    shopping_list_id UUID NOT NULL REFERENCES shopping_lists (id) ON DELETE CASCADE,
    ingredient_id UUID REFERENCES ingredients (id) ON DELETE RESTRICT,
    display_name TEXT NOT NULL,
    category_code TEXT NOT NULL DEFAULT 'other' REFERENCES ingredient_categories (code) ON DELETE RESTRICT,
    quantity NUMERIC(12, 3),
    unit_code TEXT REFERENCES units (code) ON DELETE RESTRICT,
    source TEXT NOT NULL DEFAULT 'manual',
    source_ref_id UUID,
    source_key TEXT,
    is_checked BOOLEAN NOT NULL DEFAULT FALSE,
    checked_by_user_id UUID REFERENCES users (id) ON DELETE SET NULL,
    checked_at TIMESTAMPTZ,
    note TEXT NOT NULL DEFAULT '',
    version INT NOT NULL DEFAULT 1,
    deleted_at TIMESTAMPTZ,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT shopping_list_items_name_length CHECK (char_length(btrim(display_name)) BETWEEN 1 AND 160),
    CONSTRAINT shopping_list_items_qty_positive CHECK (quantity IS NULL OR quantity > 0),
    CONSTRAINT shopping_list_items_source_valid
        CHECK (source IN ('manual', 'recipe', 'meal_plan', 'low_stock')),
    CONSTRAINT shopping_list_items_version_positive CHECK (version >= 1)
);

CREATE UNIQUE INDEX shopping_list_items_source_key_idx
    ON shopping_list_items (shopping_list_id, source_key)
    WHERE source_key IS NOT NULL AND deleted_at IS NULL;

CREATE INDEX shopping_list_items_list_active_idx
    ON shopping_list_items (household_id, shopping_list_id, deleted_at, is_checked);

UPDATE app_metadata
SET value = '3', updated_at = now()
WHERE key = 'schema_phase';
