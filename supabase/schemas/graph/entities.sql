CREATE TABLE IF NOT EXISTS graph.entities (
    id      UUID PRIMARY KEY, -- FINAL
    type    regclass NOT NULL -- FINAL
);



-- Hard Delete Trigger
CREATE OR REPLACE FUNCTION graph.entities_hard_delete()
    RETURNS TRIGGER
    SECURITY DEFINER
    SET search_path = ''
AS $$
    BEGIN
        PERFORM set_config('app.hard_delete', 'TRUE', TRUE);

        RETURN NULL;
    END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER tg_hard_delete BEFORE DELETE ON graph.entities
FOR EACH STATEMENT
WHEN (pg_trigger_depth() = 0)
EXECUTE FUNCTION graph.entities_hard_delete();
