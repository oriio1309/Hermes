-- 1. The Users Table
CREATE TABLE users (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    name TEXT
);

-- 2. The Runs Table (Tracks the physical activity)
CREATE TABLE runs (
    id UUID PRIMARY KEY DEFAULT uuid_generate_v4(),
    user_id UUID REFERENCES users(id),
    speed FLOAT
);

-- 3. The Hexes Table (The game board squares)
CREATE TABLE hexes (
    hex_id TEXT PRIMARY KEY,
    owner_id UUID REFERENCES users(id),
    locked_till TIMESTAMPTZ
);

CREATE OR REPLACE FUNCTION claim_hex(
    p_user UUID,
    p_hex TEXT,
    p_speed FLOAT
) 
RETURNS TEXT AS $$
DECLARE
    current_lock TIMESTAMPTZ;
    current_owner UUID;
    owner_speed FLOAT;
BEGIN
    -- STEP 1: Check if someone already owns this exact hex square
    SELECT locked_till, owner_id INTO current_lock, current_owner
    FROM hexes
    WHERE hex_id = p_hex;

    -- STEP 2: If someone owns it AND the 5 days are not up yet
    IF current_lock IS NOT NULL AND current_lock > NOW() THEN
        
        -- Look up how fast the current owner was running
        SELECT speed INTO owner_speed 
        FROM runs 
        WHERE user_id = current_owner 
        ORDER BY id DESC 
        LIMIT 1;

        -- If our new runner is slower, they fail to take the hex
        IF p_speed <= COALESCE(owner_speed, 0) THEN
            RETURN 'Failed: Hex is locked by a faster runner.';
        END IF;
        
    END IF;

    -- STEP 3: The runner wins! 
    -- Save the hex, or overwrite the old owner, and lock it for 5 days.
    INSERT INTO hexes (hex_id, owner_id, locked_till)
    VALUES (p_hex, p_user, NOW() + INTERVAL '5 days')
    ON CONFLICT (hex_id) 
    DO UPDATE SET 
        owner_id = p_user, 
        locked_till = NOW() + INTERVAL '5 days';

    RETURN 'Success: Hex claimed!';
END;
$$ LANGUAGE plpgsql;