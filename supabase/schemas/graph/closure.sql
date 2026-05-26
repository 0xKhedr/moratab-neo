CREATE TABLE IF NOT EXISTS graph.closure (
    entity    UUID NOT NULL REFERENCES graph.entities(id) ON UPDATE CASCADE ON DELETE CASCADE, -- FINAL
    ancestor  UUID NOT NULL REFERENCES graph.entities(id) ON UPDATE CASCADE ON DELETE CASCADE,
    distance  SMALLINT NOT NULL CHECK (distance >= 0),

    PRIMARY KEY (entity, ancestor),
    UNIQUE (entity, ancestor, distance),
    CHECK (entity <> ancestor)
);



-- Admit Entity Procedure
CREATE OR REPLACE PROCEDURE graph.closure_fn_admit_entity(p_entity UUID, p_parents UUID[])
    SECURITY DEFINER
    SET search_path = ''
AS $$
    BEGIN
        INSERT INTO graph.closure (entity, ancestor, distance)
        SELECT DISTINCT ON (ancestor) p_entity, ancestor, distance + 1
        FROM graph.closure
        WHERE entity = ANY(p_parents)
        ORDER BY distance DESC
        UNION ALL
        SELECT p_entity, p_entity, 0;
    END;
$$ LANGUAGE plpgsql;
