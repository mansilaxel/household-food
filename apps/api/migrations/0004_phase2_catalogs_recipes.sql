-- Phase 2: controlled units, EU-14 allergens, separate taxonomies, trilingual
-- global ingredient library, strictly household-local ingredients, member
-- dietary profiles, and immutable versioned recipes.

CREATE TABLE units (
    code TEXT PRIMARY KEY,
    dimension TEXT NOT NULL,
    base_factor NUMERIC(18, 6) NOT NULL,
    symbol TEXT NOT NULL,
    name_en TEXT NOT NULL,
    name_nl TEXT NOT NULL,
    name_fr TEXT NOT NULL,
    sort_order INT NOT NULL DEFAULT 0,
    CONSTRAINT units_dimension_valid
        CHECK (dimension IN ('mass', 'volume', 'count', 'time', 'temperature')),
    CONSTRAINT units_base_factor_positive CHECK (base_factor > 0)
);

INSERT INTO units (code, dimension, base_factor, symbol, name_en, name_nl, name_fr, sort_order) VALUES
    -- Mass (base: g)
    ('mg', 'mass', 0.001, 'mg', 'milligram', 'milligram', 'milligramme', 10),
    ('g', 'mass', 1, 'g', 'gram', 'gram', 'gramme', 20),
    ('kg', 'mass', 1000, 'kg', 'kilogram', 'kilogram', 'kilogramme', 30),
    -- Volume (base: ml)
    ('ml', 'volume', 1, 'ml', 'milliliter', 'milliliter', 'millilitre', 40),
    ('cl', 'volume', 10, 'cl', 'centiliter', 'centiliter', 'centilitre', 50),
    ('dl', 'volume', 100, 'dl', 'deciliter', 'deciliter', 'décilitre', 60),
    ('l', 'volume', 1000, 'L', 'liter', 'liter', 'litre', 70),
    ('tsp', 'volume', 5, 'tsp', 'teaspoon', 'theelepel', 'cuillère à café', 80),
    ('tbsp', 'volume', 15, 'tbsp', 'tablespoon', 'eetlepel', 'cuillère à soupe', 90),
    ('cup', 'volume', 240, 'cup', 'cup', 'kop', 'tasse', 100),
    -- Count (base: pcs)
    ('pcs', 'count', 1, 'pcs', 'piece', 'stuk', 'pièce', 110),
    ('clove', 'count', 1, 'clove', 'clove', 'teentje', 'gousse', 120),
    ('slice', 'count', 1, 'slice', 'slice', 'sneetje', 'tranche', 130),
    ('bunch', 'count', 1, 'bunch', 'bunch', 'bosje', 'botte', 140),
    ('can', 'count', 1, 'can', 'can', 'blik', 'boîte', 150),
    ('pinch', 'count', 1, 'pinch', 'pinch', 'snufje', 'pincée', 160),
    -- Time (base: min)
    ('min', 'time', 1, 'min', 'minute', 'minuut', 'minute', 170),
    ('h', 'time', 60, 'h', 'hour', 'uur', 'heure', 180),
    -- Temperature (base: c)
    ('c', 'temperature', 1, '°C', 'Celsius', 'Celsius', 'Celsius', 190),
    ('f', 'temperature', 1, '°F', 'Fahrenheit', 'Fahrenheit', 'Fahrenheit', 200);

CREATE TABLE allergens (
    code TEXT PRIMARY KEY,
    name_en TEXT NOT NULL,
    name_nl TEXT NOT NULL,
    name_fr TEXT NOT NULL,
    sort_order INT NOT NULL DEFAULT 0
);

INSERT INTO allergens (code, name_en, name_nl, name_fr, sort_order) VALUES
    ('gluten', 'Gluten', 'Gluten', 'Gluten', 1),
    ('crustaceans', 'Crustaceans', 'Schaaldieren', 'Crustacés', 2),
    ('eggs', 'Eggs', 'Eieren', 'Œufs', 3),
    ('fish', 'Fish', 'Vis', 'Poissons', 4),
    ('peanuts', 'Peanuts', 'Pinda''s', 'Arachides', 5),
    ('soybeans', 'Soybeans', 'Soja', 'Soja', 6),
    ('milk', 'Milk', 'Melk', 'Lait', 7),
    ('nuts', 'Tree nuts', 'Noten', 'Fruits à coque', 8),
    ('celery', 'Celery', 'Selderij', 'Céleri', 9),
    ('mustard', 'Mustard', 'Mosterd', 'Moutarde', 10),
    ('sesame', 'Sesame', 'Sesamzaad', 'Graines de sésame', 11),
    ('sulphites', 'Sulphites', 'Sulfiet', 'Sulfites', 12),
    ('lupin', 'Lupin', 'Lupine', 'Lupin', 13),
    ('molluscs', 'Molluscs', 'Weekdieren', 'Mollusques', 14);

CREATE TABLE ingredient_categories (
    code TEXT PRIMARY KEY,
    name_en TEXT NOT NULL,
    name_nl TEXT NOT NULL,
    name_fr TEXT NOT NULL,
    sort_order INT NOT NULL DEFAULT 0
);

INSERT INTO ingredient_categories (code, name_en, name_nl, name_fr, sort_order) VALUES
    ('vegetables', 'Vegetables', 'Groenten', 'Légumes', 1),
    ('fruits', 'Fruits', 'Fruit', 'Fruits', 2),
    ('herbs_spices', 'Herbs & Spices', 'Kruiden & Specerijen', 'Herbes & Épices', 3),
    ('dairy_eggs', 'Dairy & Eggs', 'Zuivel & Eieren', 'Produits laitiers & Œufs', 4),
    ('meat_poultry', 'Meat & Poultry', 'Vlees & Gevogelte', 'Viande & Volaille', 5),
    ('fish_seafood', 'Fish & Seafood', 'Vis & Zeevruchten', 'Poisson & Fruits de mer', 6),
    ('grains_pasta', 'Grains, Bread & Pasta', 'Granen, Brood & Pasta', 'Céréales, Pain & Pâtes', 7),
    ('legumes_nuts', 'Legumes, Nuts & Seeds', 'Peulvruchten, Noten & Zaden', 'Légumineuses, Noix & Graines', 8),
    ('oils_condiments', 'Oils, Sauces & Condiments', 'Olie, Sauzen & Smaakmakers', 'Huiles, Sauces & Condiments', 9),
    ('baking', 'Baking & Sweets', 'Bakken & Zoet', 'Pâtisserie & Sucré', 10),
    ('beverages', 'Beverages & Stocks', 'Dranken & Bouillons', 'Boissons & Bouillons', 11),
    ('other', 'Other', 'Overig', 'Autre', 12);

CREATE TABLE cuisines (
    code TEXT PRIMARY KEY,
    name_en TEXT NOT NULL,
    name_nl TEXT NOT NULL,
    name_fr TEXT NOT NULL,
    sort_order INT NOT NULL DEFAULT 0
);

INSERT INTO cuisines (code, name_en, name_nl, name_fr, sort_order) VALUES
    ('belgian', 'Belgian', 'Belgisch', 'Belge', 1),
    ('french', 'French', 'Frans', 'Française', 2),
    ('italian', 'Italian', 'Italiaans', 'Italienne', 3),
    ('mediterranean', 'Mediterranean', 'Mediterraans', 'Méditerranéenne', 4),
    ('asian', 'Asian', 'Aziatisch', 'Asiatique', 5),
    ('indian', 'Indian', 'Indisch', 'Indienne', 6),
    ('mexican', 'Mexican', 'Mexicaans', 'Mexicaine', 7),
    ('middle_eastern', 'Middle Eastern', 'Midden-Oosters', 'Moyen-Orient', 8),
    ('american', 'American', 'Amerikaans', 'Américaine', 9),
    ('other', 'Other', 'Overig', 'Autre', 10);

CREATE TABLE diets (
    code TEXT PRIMARY KEY,
    name_en TEXT NOT NULL,
    name_nl TEXT NOT NULL,
    name_fr TEXT NOT NULL,
    sort_order INT NOT NULL DEFAULT 0
);

INSERT INTO diets (code, name_en, name_nl, name_fr, sort_order) VALUES
    ('vegetarian', 'Vegetarian', 'Vegetarisch', 'Végétarien', 1),
    ('vegan', 'Vegan', 'Veganistisch', 'Végétalien', 2),
    ('pescatarian', 'Pescatarian', 'Pescotarisch', 'Pescétarien', 3),
    ('gluten_free', 'Gluten-free', 'Glutenvrij', 'Sans gluten', 4),
    ('dairy_free', 'Dairy-free', 'Lactosevrij', 'Sans produits laitiers', 5),
    ('low_carb', 'Low-carb', 'Koolhydraatarm', 'Pauvre en glucides', 6),
    ('high_protein', 'High-protein', 'Eiwitrijk', 'Riche en protéines', 7),
    ('halal', 'Halal', 'Halal', 'Halal', 8);

CREATE TABLE meal_families (
    code TEXT PRIMARY KEY,
    name_en TEXT NOT NULL,
    name_nl TEXT NOT NULL,
    name_fr TEXT NOT NULL,
    sort_order INT NOT NULL DEFAULT 0
);

INSERT INTO meal_families (code, name_en, name_nl, name_fr, sort_order) VALUES
    ('breakfast', 'Breakfast', 'Ontbijt', 'Petit-déjeuner', 1),
    ('lunch', 'Lunch', 'Lunch', 'Déjeuner', 2),
    ('dinner', 'Dinner', 'Avondeten', 'Dîner', 3),
    ('snack', 'Snack', 'Tussendoortje', 'Collation', 4),
    ('dessert', 'Dessert', 'Dessert', 'Dessert', 5),
    ('side', 'Side dish', 'Bijgerecht', 'Accompagnement', 6);

CREATE TABLE ingredients (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID REFERENCES households (id) ON DELETE CASCADE,
    slug TEXT,
    category_code TEXT NOT NULL REFERENCES ingredient_categories (code) ON DELETE RESTRICT,
    default_unit_code TEXT NOT NULL REFERENCES units (code) ON DELETE RESTRICT,
    name_en TEXT NOT NULL,
    name_nl TEXT,
    name_fr TEXT,
    created_by_user_id UUID REFERENCES users (id) ON DELETE SET NULL,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    archived_at TIMESTAMPTZ,
    CONSTRAINT ingredients_name_length CHECK (char_length(btrim(name_en)) BETWEEN 1 AND 120),
    CONSTRAINT ingredients_global_has_slug CHECK (household_id IS NOT NULL OR slug IS NOT NULL)
);

CREATE UNIQUE INDEX ingredients_global_slug_key
    ON ingredients (slug)
    WHERE household_id IS NULL;
CREATE UNIQUE INDEX ingredients_household_name_key
    ON ingredients (household_id, lower(name_en))
    WHERE household_id IS NOT NULL AND archived_at IS NULL;
CREATE INDEX ingredients_household_idx
    ON ingredients (household_id)
    WHERE household_id IS NOT NULL;

CREATE TABLE ingredient_allergens (
    ingredient_id UUID NOT NULL REFERENCES ingredients (id) ON DELETE CASCADE,
    allergen_code TEXT NOT NULL REFERENCES allergens (code) ON DELETE RESTRICT,
    PRIMARY KEY (ingredient_id, allergen_code)
);

-- Seed practical global standard library (~125 everyday ingredients) in EN/NL/FR.
INSERT INTO ingredients (slug, category_code, default_unit_code, name_en, name_nl, name_fr) VALUES
    -- Vegetables
    ('onion', 'vegetables', 'pcs', 'Onion', 'Ui', 'Oignon'),
    ('red_onion', 'vegetables', 'pcs', 'Red onion', 'Rode ui', 'Oignon rouge'),
    ('shallot', 'vegetables', 'pcs', 'Shallot', 'Sjalot', 'Échalote'),
    ('garlic', 'vegetables', 'clove', 'Garlic', 'Knoflook', 'Ail'),
    ('potato', 'vegetables', 'g', 'Potato', 'Aardappel', 'Pomme de terre'),
    ('sweet_potato', 'vegetables', 'g', 'Sweet potato', 'Zoete aardappel', 'Patate douce'),
    ('carrot', 'vegetables', 'g', 'Carrot', 'Wortel', 'Carotte'),
    ('tomato', 'vegetables', 'pcs', 'Tomato', 'Tomaat', 'Tomate'),
    ('cherry_tomato', 'vegetables', 'g', 'Cherry tomato', 'Kerstomaat', 'Tomate cerise'),
    ('canned_tomatoes', 'vegetables', 'can', 'Canned diced tomatoes', 'Tomatenblokjes in blik', 'Tomates concassées en boîte'),
    ('tomato_paste', 'oils_condiments', 'tbsp', 'Tomato paste', 'Tomatenpuree', 'Concentré de tomate'),
    ('bell_pepper', 'vegetables', 'pcs', 'Bell pepper', 'Paprika', 'Poivron'),
    ('cucumber', 'vegetables', 'pcs', 'Cucumber', 'Komkommer', 'Concombre'),
    ('zucchini', 'vegetables', 'pcs', 'Zucchini', 'Courgette', 'Courgette'),
    ('eggplant', 'vegetables', 'pcs', 'Eggplant', 'Aubergine', 'Aubergine'),
    ('broccoli', 'vegetables', 'g', 'Broccoli', 'Broccoli', 'Brocoli'),
    ('cauliflower', 'vegetables', 'g', 'Cauliflower', 'Bloemkool', 'Chou-fleur'),
    ('spinach', 'vegetables', 'g', 'Spinach', 'Spinazie', 'Épinards'),
    ('lettuce', 'vegetables', 'g', 'Lettuce', 'Sla', 'Laitue'),
    ('arugula', 'vegetables', 'g', 'Arugula', 'Rucola', 'Roquette'),
    ('mushroom', 'vegetables', 'g', 'Mushroom', 'Champignon', 'Champignon'),
    ('leek', 'vegetables', 'pcs', 'Leek', 'Prei', 'Poireau'),
    ('celery', 'vegetables', 'pcs', 'Celery', 'Selderij', 'Céleri'),
    ('green_beans', 'vegetables', 'g', 'Green beans', 'Sperziebonen', 'Haricots verts'),
    ('peas', 'vegetables', 'g', 'Green peas', 'Erwten', 'Petits pois'),
    ('corn', 'vegetables', 'g', 'Sweet corn', 'Maïs', 'Maïs doux'),
    ('cabbage', 'vegetables', 'g', 'Cabbage', 'Kool', 'Chou'),
    ('chicory', 'vegetables', 'pcs', 'Belgian endive', 'Witloof', 'Chicon'),
    ('pumpkin', 'vegetables', 'g', 'Pumpkin', 'Pompoen', 'Potiron'),
    ('avocado', 'vegetables', 'pcs', 'Avocado', 'Avocado', 'Avocat'),
    ('spring_onion', 'vegetables', 'pcs', 'Spring onion', 'Lente-ui', 'Oignon nouveau'),
    -- Fruits
    ('apple', 'fruits', 'pcs', 'Apple', 'Appel', 'Pomme'),
    ('banana', 'fruits', 'pcs', 'Banana', 'Banaan', 'Banane'),
    ('lemon', 'fruits', 'pcs', 'Lemon', 'Citroen', 'Citron'),
    ('lime', 'fruits', 'pcs', 'Lime', 'Limoen', 'Citron vert'),
    ('orange', 'fruits', 'pcs', 'Orange', 'Sinaasappel', 'Orange'),
    ('strawberry', 'fruits', 'g', 'Strawberry', 'Aardbei', 'Fraise'),
    ('blueberry', 'fruits', 'g', 'Blueberry', 'Blauwe bes', 'Myrtille'),
    ('pear', 'fruits', 'pcs', 'Pear', 'Peer', 'Poire'),
    ('raisins', 'fruits', 'g', 'Raisins', 'Rozijnen', 'Raisins secs'),
    -- Herbs & Spices
    ('salt', 'herbs_spices', 'tsp', 'Salt', 'Zout', 'Sel'),
    ('black_pepper', 'herbs_spices', 'tsp', 'Black pepper', 'Zwarte peper', 'Poivre noir'),
    ('paprika_powder', 'herbs_spices', 'tsp', 'Paprika powder', 'Paprikapoeder', 'Paprika'),
    ('cumin', 'herbs_spices', 'tsp', 'Cumin', 'Komijn', 'Cumin'),
    ('curry_powder', 'herbs_spices', 'tsp', 'Curry powder', 'Kerriepoeder', 'Poudre de curry'),
    ('turmeric', 'herbs_spices', 'tsp', 'Turmeric', 'Kurkuma', 'Curcuma'),
    ('cinnamon', 'herbs_spices', 'tsp', 'Cinnamon', 'Kaneel', 'Cannelle'),
    ('nutmeg', 'herbs_spices', 'pinch', 'Nutmeg', 'Nootmuskaat', 'Noix de muscade'),
    ('chili_flakes', 'herbs_spices', 'tsp', 'Chili flakes', 'Chilivlokken', 'Flocons de piment'),
    ('oregano', 'herbs_spices', 'tsp', 'Oregano', 'Oregano', 'Origan'),
    ('thyme', 'herbs_spices', 'tsp', 'Thyme', 'Tijm', 'Thym'),
    ('rosemary', 'herbs_spices', 'tsp', 'Rosemary', 'Rozemarijn', 'Romarin'),
    ('bay_leaf', 'herbs_spices', 'pcs', 'Bay leaf', 'Laurierblad', 'Feuille de laurier'),
    ('basil', 'herbs_spices', 'bunch', 'Fresh basil', 'Verse basilicum', 'Basilic frais'),
    ('parsley', 'herbs_spices', 'bunch', 'Fresh parsley', 'Verse peterselie', 'Persil frais'),
    ('cilantro', 'herbs_spices', 'bunch', 'Fresh cilantro', 'Verse koriander', 'Coriandre fraîche'),
    ('ginger', 'herbs_spices', 'g', 'Fresh ginger', 'Verse gember', 'Gingembre frais'),
    -- Dairy & Eggs
    ('egg', 'dairy_eggs', 'pcs', 'Egg', 'Ei', 'Œuf'),
    ('milk', 'dairy_eggs', 'ml', 'Milk', 'Melk', 'Lait'),
    ('butter', 'dairy_eggs', 'g', 'Butter', 'Boter', 'Beurre'),
    ('heavy_cream', 'dairy_eggs', 'ml', 'Heavy cream', 'Room', 'Crème fraîche'),
    ('yogurt', 'dairy_eggs', 'g', 'Plain yogurt', 'Natuuryoghurt', 'Yaourt nature'),
    ('sour_cream', 'dairy_eggs', 'g', 'Sour cream', 'Zure room', 'Crème aigre'),
    ('cheddar', 'dairy_eggs', 'g', 'Cheddar cheese', 'Cheddar', 'Cheddar'),
    ('parmesan', 'dairy_eggs', 'g', 'Parmesan cheese', 'Parmezaanse kaas', 'Parmesan'),
    ('mozzarella', 'dairy_eggs', 'g', 'Mozzarella', 'Mozzarella', 'Mozzarella'),
    ('feta', 'dairy_eggs', 'g', 'Feta cheese', 'Feta', 'Feta'),
    ('cream_cheese', 'dairy_eggs', 'g', 'Cream cheese', 'Roomkaas', 'Fromage frais'),
    ('gruyere', 'dairy_eggs', 'g', 'Grated cheese', 'Geraspte kaas', 'Fromage râpé'),
    -- Meat & Poultry
    ('chicken_breast', 'meat_poultry', 'g', 'Chicken breast', 'Kipfilet', 'Blanc de poulet'),
    ('chicken_thigh', 'meat_poultry', 'g', 'Chicken thigh', 'Kippendij', 'Cuisse de poulet'),
    ('ground_beef', 'meat_poultry', 'g', 'Ground beef', 'Rundergehakt', 'Bœuf haché'),
    ('beef_stew', 'meat_poultry', 'g', 'Stewing beef', 'Stoofvlees', 'Bœuf à braiser'),
    ('pork_chop', 'meat_poultry', 'g', 'Pork chop', 'Varkenskotelet', 'Côte de porc'),
    ('ground_pork', 'meat_poultry', 'g', 'Ground pork', 'Varkensgehakt', 'Porc haché'),
    ('bacon', 'meat_poultry', 'g', 'Bacon', 'Spek', 'Lardons'),
    ('ham', 'meat_poultry', 'g', 'Cooked ham', 'Gekookte ham', 'Jambon cuit'),
    ('sausage', 'meat_poultry', 'pcs', 'Sausage', 'Worst', 'Saucisse'),
    -- Fish & Seafood
    ('salmon', 'fish_seafood', 'g', 'Salmon fillet', 'Zalmfilet', 'Filet de saumon'),
    ('cod', 'fish_seafood', 'g', 'Cod fillet', 'Kabeljauwfilet', 'Filet de cabillaud'),
    ('canned_tuna', 'fish_seafood', 'can', 'Canned tuna', 'Tonijn in blik', 'Thon en boîte'),
    ('shrimp', 'fish_seafood', 'g', 'Shrimp', 'Garnalen', 'Crevettes'),
    ('mussels', 'fish_seafood', 'g', 'Mussels', 'Mosselen', 'Moules'),
    -- Grains, Bread & Pasta
    ('white_rice', 'grains_pasta', 'g', 'White rice', 'Witte rijst', 'Riz blanc'),
    ('basmati_rice', 'grains_pasta', 'g', 'Basmati rice', 'Basmatirijst', 'Riz basmati'),
    ('spaghetti', 'grains_pasta', 'g', 'Spaghetti', 'Spaghetti', 'Spaghetti'),
    ('penne', 'grains_pasta', 'g', 'Penne pasta', 'Penne', 'Penne'),
    ('lasagna_sheets', 'grains_pasta', 'g', 'Lasagna sheets', 'Lasagnebladen', 'Feuilles de lasagne'),
    ('couscous', 'grains_pasta', 'g', 'Couscous', 'Couscous', 'Couscous'),
    ('quinoa', 'grains_pasta', 'g', 'Quinoa', 'Quinoa', 'Quinoa'),
    ('oats', 'grains_pasta', 'g', 'Rolled oats', 'Havermout', 'Flocons d''avoine'),
    ('bread', 'grains_pasta', 'slice', 'Bread', 'Brood', 'Pain'),
    ('breadcrumbs', 'grains_pasta', 'g', 'Breadcrumbs', 'Paneermeel', 'Chapelure'),
    ('tortilla', 'grains_pasta', 'pcs', 'Wheat tortilla', 'Tortilla wrap', 'Tortilla de blé'),
    ('noodles', 'grains_pasta', 'g', 'Egg noodles', 'Eiernoedels', 'Nouilles aux œufs'),
    -- Legumes, Nuts & Seeds
    ('chickpeas', 'legumes_nuts', 'can', 'Chickpeas', 'Kikkererwten', 'Pois chiches'),
    ('red_lentils', 'legumes_nuts', 'g', 'Red lentils', 'Rode linzen', 'Lentilles corail'),
    ('kidney_beans', 'legumes_nuts', 'can', 'Red kidney beans', 'Rode bonen', 'Haricots rouges'),
    ('black_beans', 'legumes_nuts', 'can', 'Black beans', 'Zwarte bonen', 'Haricots noirs'),
    ('tofu', 'legumes_nuts', 'g', 'Tofu', 'Tofu', 'Tofu'),
    ('peanuts', 'legumes_nuts', 'g', 'Peanuts', 'Pinda''s', 'Cacahuètes'),
    ('peanut_butter', 'legumes_nuts', 'tbsp', 'Peanut butter', 'Pindakaas', 'Beurre de cacahuète'),
    ('almonds', 'legumes_nuts', 'g', 'Almonds', 'Amandelen', 'Amandes'),
    ('walnuts', 'legumes_nuts', 'g', 'Walnuts', 'Walnoten', 'Noix'),
    ('cashews', 'legumes_nuts', 'g', 'Cashew nuts', 'Cashewnoten', 'Noix de cajou'),
    ('pine_nuts', 'legumes_nuts', 'g', 'Pine nuts', 'Pijnboompitten', 'Pignons de pin'),
    ('sesame_seeds', 'legumes_nuts', 'tbsp', 'Sesame seeds', 'Sesamzaad', 'Graines de sésame'),
    -- Oils, Sauces & Condiments
    ('olive_oil', 'oils_condiments', 'tbsp', 'Olive oil', 'Olijfolie', 'Huile d''olive'),
    ('sunflower_oil', 'oils_condiments', 'tbsp', 'Sunflower oil', 'Zonnebloemolie', 'Huile de tournesol'),
    ('sesame_oil', 'oils_condiments', 'tsp', 'Sesame oil', 'Sesamolie', 'Huile de sésame'),
    ('soy_sauce', 'oils_condiments', 'tbsp', 'Soy sauce', 'Sojasaus', 'Sauce soja'),
    ('mustard', 'oils_condiments', 'tsp', 'Mustard', 'Mosterd', 'Moutarde'),
    ('mayonnaise', 'oils_condiments', 'tbsp', 'Mayonnaise', 'Mayonaise', 'Mayonnaise'),
    ('ketchup', 'oils_condiments', 'tbsp', 'Ketchup', 'Ketchup', 'Ketchup'),
    ('balsamic_vinegar', 'oils_condiments', 'tbsp', 'Balsamic vinegar', 'Balsamicoazijn', 'Vinaigre balsamique'),
    ('white_wine_vinegar', 'oils_condiments', 'tbsp', 'White wine vinegar', 'Wittewijnazijn', 'Vinaigre de vin blanc'),
    ('coconut_milk', 'oils_condiments', 'ml', 'Coconut milk', 'Kokosmelk', 'Lait de coco'),
    ('pesto', 'oils_condiments', 'tbsp', 'Basil pesto', 'Groene pesto', 'Pesto au basilic'),
    ('honey', 'oils_condiments', 'tbsp', 'Honey', 'Honing', 'Miel'),
    -- Baking & Sweets
    ('wheat_flour', 'baking', 'g', 'All-purpose wheat flour', 'Tarwebloem', 'Farine de blé'),
    ('cornstarch', 'baking', 'tbsp', 'Cornstarch', 'Maïzena', 'Fécule de maïs'),
    ('sugar', 'baking', 'g', 'Sugar', 'Suiker', 'Sucre'),
    ('brown_sugar', 'baking', 'g', 'Brown sugar', 'Bruine suiker', 'Cassonade'),
    ('baking_powder', 'baking', 'tsp', 'Baking powder', 'Bakpoeder', 'Levure chimique'),
    ('yeast', 'baking', 'g', 'Dry yeast', 'Droge gist', 'Levure sèche'),
    ('cocoa_powder', 'baking', 'tbsp', 'Cocoa powder', 'Cacaopoeder', 'Cacao en poudre'),
    ('dark_chocolate', 'baking', 'g', 'Dark chocolate', 'Pure chocolade', 'Chocolat noir'),
    ('vanilla_extract', 'baking', 'tsp', 'Vanilla extract', 'Vanille-extract', 'Extrait de vanille'),
    -- Beverages & Stocks
    ('water', 'beverages', 'ml', 'Water', 'Water', 'Eau'),
    ('vegetable_stock', 'beverages', 'ml', 'Vegetable stock', 'Groentebouillon', 'Bouillon de légumes'),
    ('chicken_stock', 'beverages', 'ml', 'Chicken stock', 'Kippenbouillon', 'Bouillon de volaille'),
    ('beef_stock', 'beverages', 'ml', 'Beef stock', 'Runderbouillon', 'Bouillon de bœuf'),
    ('white_wine', 'beverages', 'ml', 'White wine', 'Witte wijn', 'Vin blanc'),
    ('red_wine', 'beverages', 'ml', 'Red wine', 'Rode wijn', 'Vin rouge');

-- Link EU-14 allergens to seeded global ingredients.
INSERT INTO ingredient_allergens (ingredient_id, allergen_code)
SELECT i.id, v.allergen_code
FROM ingredients i
JOIN (VALUES
    ('celery', 'celery'),
    ('egg', 'eggs'),
    ('mayonnaise', 'eggs'),
    ('mayonnaise', 'mustard'),
    ('noodles', 'eggs'),
    ('noodles', 'gluten'),
    ('milk', 'milk'),
    ('butter', 'milk'),
    ('heavy_cream', 'milk'),
    ('yogurt', 'milk'),
    ('sour_cream', 'milk'),
    ('cheddar', 'milk'),
    ('parmesan', 'milk'),
    ('mozzarella', 'milk'),
    ('feta', 'milk'),
    ('cream_cheese', 'milk'),
    ('gruyere', 'milk'),
    ('pesto', 'milk'),
    ('pesto', 'nuts'),
    ('salmon', 'fish'),
    ('cod', 'fish'),
    ('canned_tuna', 'fish'),
    ('shrimp', 'crustaceans'),
    ('mussels', 'molluscs'),
    ('spaghetti', 'gluten'),
    ('penne', 'gluten'),
    ('lasagna_sheets', 'gluten'),
    ('couscous', 'gluten'),
    ('oats', 'gluten'),
    ('bread', 'gluten'),
    ('breadcrumbs', 'gluten'),
    ('tortilla', 'gluten'),
    ('wheat_flour', 'gluten'),
    ('soy_sauce', 'soybeans'),
    ('soy_sauce', 'gluten'),
    ('tofu', 'soybeans'),
    ('peanuts', 'peanuts'),
    ('peanut_butter', 'peanuts'),
    ('almonds', 'nuts'),
    ('walnuts', 'nuts'),
    ('cashews', 'nuts'),
    ('pine_nuts', 'nuts'),
    ('sesame_seeds', 'sesame'),
    ('sesame_oil', 'sesame'),
    ('mustard', 'mustard'),
    ('white_wine', 'sulphites'),
    ('red_wine', 'sulphites'),
    ('white_wine_vinegar', 'sulphites'),
    ('balsamic_vinegar', 'sulphites'),
    ('raisins', 'sulphites')
) AS v(slug, allergen_code) ON i.slug = v.slug
WHERE i.household_id IS NULL;

-- Member dietary profiles (hard allergens vs dietary preferences per household).
CREATE TABLE member_allergens (
    household_id UUID NOT NULL REFERENCES households (id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    allergen_code TEXT NOT NULL REFERENCES allergens (code) ON DELETE RESTRICT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (household_id, user_id, allergen_code)
);

CREATE TABLE member_diet_preferences (
    household_id UUID NOT NULL REFERENCES households (id) ON DELETE CASCADE,
    user_id UUID NOT NULL REFERENCES users (id) ON DELETE CASCADE,
    diet_code TEXT NOT NULL REFERENCES diets (code) ON DELETE RESTRICT,
    is_hard BOOLEAN NOT NULL DEFAULT FALSE,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (household_id, user_id, diet_code)
);

-- Recipes & immutable versions (REC-1..REC-8).
CREATE TABLE recipes (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    household_id UUID NOT NULL REFERENCES households (id) ON DELETE CASCADE,
    current_version_id UUID,
    created_by_user_id UUID NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    archived_at TIMESTAMPTZ
);

CREATE INDEX recipes_household_active_idx
    ON recipes (household_id, updated_at DESC)
    WHERE archived_at IS NULL;

CREATE TABLE recipe_versions (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    recipe_id UUID NOT NULL REFERENCES recipes (id) ON DELETE CASCADE,
    household_id UUID NOT NULL REFERENCES households (id) ON DELETE CASCADE,
    version_number INT NOT NULL,
    title TEXT NOT NULL,
    description TEXT NOT NULL DEFAULT '',
    servings INT NOT NULL,
    prep_minutes INT,
    cook_minutes INT,
    cuisine_code TEXT REFERENCES cuisines (code) ON DELETE RESTRICT,
    meal_family_code TEXT REFERENCES meal_families (code) ON DELETE RESTRICT,
    notes TEXT NOT NULL DEFAULT '',
    created_by_user_id UUID NOT NULL REFERENCES users (id) ON DELETE RESTRICT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CONSTRAINT recipe_versions_number_positive CHECK (version_number >= 1),
    CONSTRAINT recipe_versions_title_length CHECK (char_length(btrim(title)) BETWEEN 1 AND 160),
    CONSTRAINT recipe_versions_servings_positive CHECK (servings BETWEEN 1 AND 100),
    CONSTRAINT recipe_versions_prep_non_negative CHECK (prep_minutes IS NULL OR prep_minutes >= 0),
    CONSTRAINT recipe_versions_cook_non_negative CHECK (cook_minutes IS NULL OR cook_minutes >= 0),
    CONSTRAINT recipe_versions_recipe_number_key UNIQUE (recipe_id, version_number)
);

CREATE INDEX recipe_versions_household_idx ON recipe_versions (household_id, recipe_id);

ALTER TABLE recipes
    ADD CONSTRAINT recipes_current_version_fk
    FOREIGN KEY (current_version_id) REFERENCES recipe_versions (id) ON DELETE RESTRICT;

CREATE FUNCTION reject_recipe_version_mutation()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    RAISE EXCEPTION 'recipe_versions is immutable';
END;
$$;

CREATE TRIGGER recipe_versions_immutable
BEFORE UPDATE OR DELETE ON recipe_versions
FOR EACH ROW
EXECUTE FUNCTION reject_recipe_version_mutation();

CREATE TABLE recipe_version_ingredients (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    recipe_version_id UUID NOT NULL REFERENCES recipe_versions (id) ON DELETE CASCADE,
    position INT NOT NULL,
    ingredient_id UUID NOT NULL REFERENCES ingredients (id) ON DELETE RESTRICT,
    quantity NUMERIC(12, 3) NOT NULL,
    unit_code TEXT NOT NULL REFERENCES units (code) ON DELETE RESTRICT,
    preparation_note TEXT NOT NULL DEFAULT '',
    CONSTRAINT recipe_version_ingredients_qty_positive CHECK (quantity > 0),
    CONSTRAINT recipe_version_ingredients_pos_non_negative CHECK (position >= 0)
);

CREATE INDEX recipe_version_ingredients_version_idx
    ON recipe_version_ingredients (recipe_version_id, position);

CREATE TABLE recipe_version_steps (
    recipe_version_id UUID NOT NULL REFERENCES recipe_versions (id) ON DELETE CASCADE,
    step_number INT NOT NULL,
    instruction TEXT NOT NULL,
    PRIMARY KEY (recipe_version_id, step_number),
    CONSTRAINT recipe_version_steps_number_positive CHECK (step_number >= 1),
    CONSTRAINT recipe_version_steps_instruction_non_empty CHECK (char_length(btrim(instruction)) >= 1)
);

CREATE TABLE recipe_version_diets (
    recipe_version_id UUID NOT NULL REFERENCES recipe_versions (id) ON DELETE CASCADE,
    diet_code TEXT NOT NULL REFERENCES diets (code) ON DELETE RESTRICT,
    PRIMARY KEY (recipe_version_id, diet_code)
);

CREATE TABLE recipe_version_tags (
    recipe_version_id UUID NOT NULL REFERENCES recipe_versions (id) ON DELETE CASCADE,
    tag TEXT NOT NULL,
    PRIMARY KEY (recipe_version_id, tag),
    CONSTRAINT recipe_version_tags_length CHECK (char_length(btrim(tag)) BETWEEN 1 AND 40)
);

CREATE TABLE recipe_version_allergens (
    recipe_version_id UUID NOT NULL REFERENCES recipe_versions (id) ON DELETE CASCADE,
    allergen_code TEXT NOT NULL REFERENCES allergens (code) ON DELETE RESTRICT,
    source TEXT NOT NULL,
    PRIMARY KEY (recipe_version_id, allergen_code, source),
    CONSTRAINT recipe_version_allergens_source_valid CHECK (source IN ('derived', 'may_contain'))
);

UPDATE app_metadata
SET value = '2', updated_at = now()
WHERE key = 'schema_phase';
