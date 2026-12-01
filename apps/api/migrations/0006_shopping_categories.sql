-- Dedicated supermarket shopping aisles, culinary-to-aisle mapping,
-- trilingual non-food/grocery hints (manageable via future admin webtool),
-- and per-household learned category defaults.

CREATE TABLE shopping_categories (
    code TEXT PRIMARY KEY,
    name_en TEXT NOT NULL,
    name_nl TEXT NOT NULL,
    name_fr TEXT NOT NULL,
    sort_order INT NOT NULL DEFAULT 0
);

INSERT INTO shopping_categories (code, name_en, name_nl, name_fr, sort_order) VALUES
    ('produce', 'Produce', 'Groenten & Fruit', 'Fruits & Légumes', 10),
    ('bakery', 'Bakery', 'Bakkerij', 'Boulangerie', 20),
    ('dairy_eggs', 'Dairy & Eggs', 'Zuivel & Eieren', 'Produits laitiers & Œufs', 30),
    ('meat_poultry', 'Meat & Poultry', 'Vlees & Gevogelte', 'Viande & Volaille', 40),
    ('fish_seafood', 'Fish & Seafood', 'Vis & Zeevruchten', 'Poisson & Fruits de mer', 50),
    ('grains_pasta', 'Grains & Pasta', 'Granen & Pasta', 'Céréales & Pâtes', 60),
    ('canned_jarred', 'Canned & Jarred', 'Conserven & Potten', 'Conserves & Bocaux', 70),
    ('oils_condiments', 'Oils & Condiments', 'Olie & Sauzen', 'Huiles & Condiments', 80),
    ('herbs_spices', 'Herbs & Spices', 'Kruiden & Specerijen', 'Herbes & Épices', 90),
    ('baking', 'Baking & Sweets', 'Bakken & Zoet', 'Pâtisserie & Sucré', 100),
    ('frozen', 'Frozen', 'Diepvries', 'Surgelés', 110),
    ('snacks', 'Snacks', 'Snacks', 'Snacks & Biscuits', 120),
    ('beverages', 'Beverages', 'Dranken', 'Boissons', 130),
    ('household_cleaning', 'Household & Cleaning', 'Huishouden & Schoonmaak', 'Entretien & Maison', 140),
    ('personal_care', 'Personal Care', 'Persoonlijke verzorging', 'Hygiène & Beauté', 150),
    ('pet_supplies', 'Pet Supplies', 'Dierenvoeding', 'Animalerie', 160),
    ('baby_care', 'Baby Care', 'Babyverzorging', 'Bébé', 170),
    ('other', 'Other', 'Overig', 'Autre', 999);

-- Map culinary ingredient categories -> default supermarket aisles.
ALTER TABLE ingredient_categories
    ADD COLUMN shopping_category_code TEXT NOT NULL DEFAULT 'other'
    REFERENCES shopping_categories (code) ON DELETE RESTRICT;

UPDATE ingredient_categories SET shopping_category_code = CASE code
    WHEN 'vegetables' THEN 'produce'
    WHEN 'fruits' THEN 'produce'
    WHEN 'herbs_spices' THEN 'herbs_spices'
    WHEN 'dairy_eggs' THEN 'dairy_eggs'
    WHEN 'meat_poultry' THEN 'meat_poultry'
    WHEN 'fish_seafood' THEN 'fish_seafood'
    WHEN 'grains_pasta' THEN 'grains_pasta'
    WHEN 'legumes_nuts' THEN 'canned_jarred'
    WHEN 'oils_condiments' THEN 'oils_condiments'
    WHEN 'baking' THEN 'baking'
    WHEN 'beverages' THEN 'beverages'
    ELSE 'other'
END;

-- Drop the old FK to ingredient_categories BEFORE remapping existing rows to shopping_categories.
ALTER TABLE shopping_list_items
    DROP CONSTRAINT shopping_list_items_category_code_fkey;

UPDATE shopping_list_items
SET category_code = CASE category_code
    WHEN 'vegetables' THEN 'produce'
    WHEN 'fruits' THEN 'produce'
    WHEN 'legumes_nuts' THEN 'canned_jarred'
    ELSE category_code
END;

ALTER TABLE shopping_list_items
    ADD CONSTRAINT shopping_list_items_category_code_fkey
    FOREIGN KEY (category_code) REFERENCES shopping_categories (code) ON DELETE RESTRICT;

-- Global curated shopping item hints (normalized lowercase term -> aisle).
CREATE TABLE shopping_item_hints (
    normalized_term TEXT PRIMARY KEY,
    shopping_category_code TEXT NOT NULL REFERENCES shopping_categories (code) ON DELETE RESTRICT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Per-household learned defaults when a household sets or overrides an item's aisle.
CREATE TABLE household_shopping_item_defaults (
    household_id UUID NOT NULL REFERENCES households (id) ON DELETE CASCADE,
    normalized_name TEXT NOT NULL,
    shopping_category_code TEXT NOT NULL REFERENCES shopping_categories (code) ON DELETE RESTRICT,
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (household_id, normalized_name)
);

-- Seed practical trilingual (EN/NL/FR) everyday supermarket & non-food hints.
INSERT INTO shopping_item_hints (normalized_term, shopping_category_code) VALUES
    -- Household & Cleaning
    ('toilet paper', 'household_cleaning'),
    ('wc-papier', 'household_cleaning'),
    ('wc papier', 'household_cleaning'),
    ('toiletpapier', 'household_cleaning'),
    ('papier toilette', 'household_cleaning'),
    ('paper towels', 'household_cleaning'),
    ('kitchen roll', 'household_cleaning'),
    ('keukenrol', 'household_cleaning'),
    ('keukenpapier', 'household_cleaning'),
    ('essuie-tout', 'household_cleaning'),
    ('sopalin', 'household_cleaning'),
    ('dish soap', 'household_cleaning'),
    ('afwasmiddel', 'household_cleaning'),
    ('liquide vaisselle', 'household_cleaning'),
    ('dishwasher tablets', 'household_cleaning'),
    ('dishwasher tabs', 'household_cleaning'),
    ('vaatwastabletten', 'household_cleaning'),
    ('tablettes lave-vaisselle', 'household_cleaning'),
    ('laundry detergent', 'household_cleaning'),
    ('wasmiddel', 'household_cleaning'),
    ('lessive', 'household_cleaning'),
    ('fabric softener', 'household_cleaning'),
    ('wasverzachter', 'household_cleaning'),
    ('adoucissant', 'household_cleaning'),
    ('trash bags', 'household_cleaning'),
    ('garbage bags', 'household_cleaning'),
    ('vuilniszakken', 'household_cleaning'),
    ('sacs poubelle', 'household_cleaning'),
    ('sponges', 'household_cleaning'),
    ('sponge', 'household_cleaning'),
    ('sponzen', 'household_cleaning'),
    ('spons', 'household_cleaning'),
    ('eponges', 'household_cleaning'),
    ('éponges', 'household_cleaning'),
    ('aluminum foil', 'household_cleaning'),
    ('aluminiumfolie', 'household_cleaning'),
    ('papier aluminium', 'household_cleaning'),
    ('cling film', 'household_cleaning'),
    ('plastic wrap', 'household_cleaning'),
    ('vershoudfolie', 'household_cleaning'),
    ('film alimentaire', 'household_cleaning'),
    ('baking paper', 'household_cleaning'),
    ('bakpapier', 'household_cleaning'),
    ('papier cuisson', 'household_cleaning'),
    ('all-purpose cleaner', 'household_cleaning'),
    ('allesreiniger', 'household_cleaning'),
    ('nettoyant multi-usages', 'household_cleaning'),
    ('bleach', 'household_cleaning'),
    ('bleekmiddel', 'household_cleaning'),
    ('eau de javel', 'household_cleaning'),
    ('batteries', 'household_cleaning'),
    ('batterijen', 'household_cleaning'),
    ('piles', 'household_cleaning'),
    ('light bulbs', 'household_cleaning'),
    ('gloeilampen', 'household_cleaning'),
    ('ampoules', 'household_cleaning'),

    -- Personal Care
    ('toothpaste', 'personal_care'),
    ('tandpasta', 'personal_care'),
    ('dentifrice', 'personal_care'),
    ('toothbrush', 'personal_care'),
    ('tandenborstel', 'personal_care'),
    ('brosse à dents', 'personal_care'),
    ('shampoo', 'personal_care'),
    ('shampooing', 'personal_care'),
    ('conditioner', 'personal_care'),
    ('crèmespoeling', 'personal_care'),
    ('après-shampooing', 'personal_care'),
    ('shower gel', 'personal_care'),
    ('douchegel', 'personal_care'),
    ('gel douche', 'personal_care'),
    ('hand soap', 'personal_care'),
    ('handzeep', 'personal_care'),
    ('savon', 'personal_care'),
    ('soap', 'personal_care'),
    ('zeep', 'personal_care'),
    ('deodorant', 'personal_care'),
    ('déodorant', 'personal_care'),
    ('tissues', 'personal_care'),
    ('zakdoekjes', 'personal_care'),
    ('mouchoirs', 'personal_care'),
    ('cotton pads', 'personal_care'),
    ('wattenschijfjes', 'personal_care'),
    ('cotons', 'personal_care'),
    ('razors', 'personal_care'),
    ('scheermesjes', 'personal_care'),
    ('rasoirs', 'personal_care'),
    ('sunscreen', 'personal_care'),
    ('zonnecrème', 'personal_care'),
    ('crème solaire', 'personal_care'),

    -- Bakery
    ('baguette', 'bakery'),
    ('stokbrood', 'bakery'),
    ('croissant', 'bakery'),
    ('croissants', 'bakery'),
    ('bread', 'bakery'),
    ('brood', 'bakery'),
    ('pain', 'bakery'),
    ('pistolet', 'bakery'),
    ('pistolets', 'bakery'),
    ('sandwich bread', 'bakery'),
    ('sandwiches', 'bakery'),
    ('wraps', 'bakery'),
    ('tortillas', 'bakery'),

    -- Snacks
    ('chips', 'snacks'),
    ('crisps', 'snacks'),
    ('cookies', 'snacks'),
    ('biscuits', 'snacks'),
    ('koekjes', 'snacks'),
    ('chocolate', 'snacks'),
    ('chocolade', 'snacks'),
    ('chocolat', 'snacks'),
    ('crackers', 'snacks'),
    ('popcorn', 'snacks'),
    ('candy', 'snacks'),
    ('snoep', 'snacks'),
    ('bonbons', 'snacks'),

    -- Beverages
    ('coffee', 'beverages'),
    ('koffie', 'beverages'),
    ('café', 'beverages'),
    ('coffee beans', 'beverages'),
    ('koffiebonen', 'beverages'),
    ('grains de café', 'beverages'),
    ('tea', 'beverages'),
    ('thee', 'beverages'),
    ('thé', 'beverages'),
    ('water', 'beverages'),
    ('eau', 'beverages'),
    ('sparkling water', 'beverages'),
    ('spuitwater', 'beverages'),
    ('eau pétillante', 'beverages'),
    ('orange juice', 'beverages'),
    ('sinaasappelsap', 'beverages'),
    ('jus d''orange', 'beverages'),
    ('apple juice', 'beverages'),
    ('appelsap', 'beverages'),
    ('jus de pomme', 'beverages'),
    ('cola', 'beverages'),
    ('beer', 'beverages'),
    ('bier', 'beverages'),
    ('bière', 'beverages'),
    ('wine', 'beverages'),
    ('wijn', 'beverages'),
    ('vin', 'beverages'),

    -- Frozen
    ('ice cream', 'frozen'),
    ('ijs', 'frozen'),
    ('roomijs', 'frozen'),
    ('glace', 'frozen'),
    ('frozen pizza', 'frozen'),
    ('diepvriespizza', 'frozen'),
    ('pizza surgelée', 'frozen'),
    ('fries', 'frozen'),
    ('frietjes', 'frozen'),
    ('frites', 'frozen'),
    ('frozen peas', 'frozen'),
    ('diepvrieserwten', 'frozen'),
    ('petits pois surgelés', 'frozen'),

    -- Pet Supplies
    ('cat food', 'pet_supplies'),
    ('kattenvoer', 'pet_supplies'),
    ('nourriture pour chat', 'pet_supplies'),
    ('croquettes chat', 'pet_supplies'),
    ('cat litter', 'pet_supplies'),
    ('kattenbakvulling', 'pet_supplies'),
    ('litière', 'pet_supplies'),
    ('dog food', 'pet_supplies'),
    ('hondenvoer', 'pet_supplies'),
    ('croquettes chien', 'pet_supplies'),

    -- Baby Care
    ('diapers', 'baby_care'),
    ('luiers', 'baby_care'),
    ('pampers', 'baby_care'),
    ('couches', 'baby_care'),
    ('baby wipes', 'baby_care'),
    ('billendoekjes', 'baby_care'),
    ('lingettes bébé', 'baby_care'),
    ('baby formula', 'baby_care'),
    ('babymelk', 'baby_care'),
    ('lait infantile', 'baby_care')
ON CONFLICT (normalized_term) DO NOTHING;
