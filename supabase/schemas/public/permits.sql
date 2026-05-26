CREATE TABLE IF NOT EXISTS public.permits (
    id          UUID DEFAULT gen_random_uuid() PRIMARY KEY REFERENCES graph.entities(id) ON UPDATE CASCADE ON DELETE CASCADE, -- FINAL
    profile     UUID NOT NULL REFERENCES public.profiles(id) ON UPDATE CASCADE ON DELETE CASCADE, -- FINAL
    entity      UUID NOT NULL REFERENCES graph.entities(id) ON UPDATE CASCADE ON DELETE CASCADE, -- FINAL
    authority   public.permits_authority NOT NULL DEFAULT 'default',
    is_active   BOOLEAN NOT NULL DEFAULT FALSE, -- PROXY
    created_by  UUID NULL DEFAULT current_setting('request.jwt.claims.profile', TRUE)::UUID REFERENCES public.profiles(id) ON UPDATE CASCADE ON DELETE NO ACTION, -- FINAL
    created_at  TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- FINAL
    updated_by  UUID NULL REFERENCES public.profiles(id) ON UPDATE CASCADE ON DELETE NO ACTION, -- SYSTEM
    updated_at  TIMESTAMPTZ NULL, -- SYSTEM

    UNIQUE (profile, entity)
);



-- Integrity Triggers
CREATE OR REPLACE TRIGGER tg_register_entity BEFORE INSERT ON public.permits
FOR EACH ROW
EXECUTE FUNCTION public.tgfn_register_entity();

CREATE OR REPLACE TRIGGER tg_update_timestamp AFTER UPDATE ON public.permits
FOR EACH ROW
EXECUTE FUNCTION public.tgfn_update_timestamp();

CREATE OR REPLACE TRIGGER tg_soft_delete AFTER DELETE ON public.permits
REFERENCING OLD TABLE AS deleting
FOR EACH STATEMENT
WHEN (current_setting('app.hard_delete', TRUE)::BOOLEAN IS NOT TRUE)
EXECUTE FUNCTION public.tgfn_soft_delete();
