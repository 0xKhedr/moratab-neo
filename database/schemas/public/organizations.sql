CREATE TABLE IF NOT EXISTS public.organizations (
    id          UUID DEFAULT gen_random_uuid() PRIMARY KEY REFERENCES graph.entities(id) ON UPDATE CASCADE ON DELETE CASCADE, -- FINAL
    name        public.name NOT NULL,
    created_by  UUID DEFAULT current_setting('request.jwt.claims.profile', TRUE)::UUID REFERENCES public.profiles(id) ON UPDATE CASCADE ON DELETE NO ACTION, -- FINAL
    created_at  TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- FINAL
    updated_by  UUID REFERENCES public.profiles(id) ON UPDATE CASCADE ON DELETE NO ACTION, -- SYSTEM
    updated_at  TIMESTAMPTZ, -- SYSTEM

    UNIQUE (id, name)
);



-- Integrity Triggers
CREATE OR REPLACE TRIGGER tg_register_entity BEFORE INSERT ON public.organizations
FOR EACH ROW
EXECUTE FUNCTION public.tgfn_register_entity();

CREATE OR REPLACE TRIGGER tg_update_timestamp AFTER UPDATE ON public.organizations
FOR EACH ROW
EXECUTE FUNCTION public.tgfn_update_timestamp();

CREATE OR REPLACE TRIGGER tg_soft_delete AFTER DELETE ON public.organizations
REFERENCING OLD TABLE AS deleting
FOR EACH STATEMENT
WHEN (current_setting('app.hard_delete', TRUE)::BOOLEAN IS NOT TRUE)
EXECUTE FUNCTION public.tgfn_soft_delete();



-- Register Owner Trigger
CREATE OR REPLACE FUNCTION public.organizations_tgfn_register_owner()
    RETURNS TRIGGER
    SECURITY DEFINER
    SET search_path = ''
AS $$
    BEGIN
        INSERT INTO public.permits (entity, profile, authority, is_active)
        SELECT id, created_by, 'absolute', TRUE
        FROM inserted
        WHERE created_by IS NOT NULL;

        RETURN NULL;
    END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE TRIGGER tg_register_owner AFTER INSERT ON public.organizations
REFERENCING NEW TABLE AS inserted
FOR EACH STATEMENT
EXECUTE FUNCTION public.organizations_tgfn_register_owner();
