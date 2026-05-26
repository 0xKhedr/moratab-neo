CREATE TABLE IF NOT EXISTS public.contracts (
    id                  UUID DEFAULT gen_random_uuid() PRIMARY KEY REFERENCES graph.entities(id) ON UPDATE CASCADE ON DELETE CASCADE, -- FINAL
    unit                UUID NOT NULL REFERENCES public.units(id) ON UPDATE CASCADE ON DELETE CASCADE,
    client              UUID NOT NULL REFERENCES public.clients(id) ON UPDATE CASCADE ON DELETE CASCADE,
    start_date          TIMESTAMPTZ NOT NULL,
    end_date            TIMESTAMPTZ NOT NULL,
    created_by          UUID NULL DEFAULT current_setting('request.jwt.claims.profile', TRUE)::UUID REFERENCES public.profiles(id) ON UPDATE CASCADE ON DELETE NO ACTION, -- FINAL
    created_at          TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- FINAL
    updated_by          UUID NULL REFERENCES public.profiles(id) ON UPDATE CASCADE ON DELETE NO ACTION, -- SYSTEM
    updated_at          TIMESTAMPTZ NULL -- SYSTEM
);



-- Integrity Triggers
CREATE OR REPLACE TRIGGER tg_register_entity BEFORE INSERT ON public.contracts
FOR EACH ROW
EXECUTE FUNCTION public.tgfn_register_entity();

CREATE OR REPLACE TRIGGER tg_update_timestamp AFTER UPDATE ON public.contracts
FOR EACH ROW
EXECUTE FUNCTION public.tgfn_update_timestamp();

CREATE OR REPLACE TRIGGER tg_soft_delete AFTER DELETE ON public.contracts
REFERENCING OLD TABLE AS deleting
FOR EACH STATEMENT
WHEN (current_setting('app.hard_delete', TRUE)::BOOLEAN IS NOT TRUE)
EXECUTE FUNCTION public.tgfn_soft_delete();
