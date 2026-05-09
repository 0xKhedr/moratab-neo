CREATE TABLE IF NOT EXISTS public.landfill (
    id          UUID PRIMARY KEY REFERENCES graph.entities(id) ON UPDATE CASCADE ON DELETE CASCADE, -- FINAL
    data        jsonb NOT NULL,
    deleted_by  UUID NULL DEFAULT current_setting('request.jwt.claims.profile', TRUE)::UUID REFERENCES public.profiles(id) ON UPDATE CASCADE ON DELETE NO ACTION, -- FINAL
    deleted_at  TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP -- FINAL
);



-- Hard Delete Trigger
CREATE OR REPLACE FUNCTION public.landfill_tgfn_hard_delete()
    RETURNS TRIGGER
    SECURITY DEFINER
    SET search_path = ''
AS $$
    BEGIN
        DELETE FROM graph.entities
        USING deleting
        WHERE graph.entities.id = deleting.id;

        RETURN NULL;
    END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER tg_hard_delete AFTER DELETE ON public.landfill
REFERENCING OLD TABLE AS deleting
FOR EACH STATEMENT
EXECUTE FUNCTION public.landfill_tgfn_hard_delete();



-- Restore Entity Procedure
CREATE OR REPLACE PROCEDURE public.landfill_fn_restore_entity(p_id UUID, p_deep BOOLEAN DEFAULT FALSE)
    SECURITY DEFINER
    SET search_path = ''
AS $$
    BEGIN
        
    END;
$$ LANGUAGE plpgsql;
