CREATE TABLE IF NOT EXISTS public.profiles (
    id          UUID DEFAULT gen_random_uuid() PRIMARY KEY REFERENCES graph.entities(id) ON UPDATE CASCADE ON DELETE CASCADE, -- FINAL
    "user"      UUID NOT NULL UNIQUE REFERENCES auth.users(id) ON UPDATE CASCADE ON DELETE CASCADE, -- FINAL
    name        public.name NOT NULL,
    created_by  UUID NULL DEFAULT current_setting('request.jwt.claims.profile', TRUE)::UUID REFERENCES public.profiles(id) ON UPDATE CASCADE ON DELETE NO ACTION, -- FINAL
    created_at  TIMESTAMPTZ NOT NULL DEFAULT CURRENT_TIMESTAMP, -- FINAL
    updated_by  UUID NULL REFERENCES public.profiles(id) ON UPDATE CASCADE ON DELETE NO ACTION, -- SYSTEM
    updated_at  TIMESTAMPTZ NULL -- SYSTEM
);



-- Row Level Security
ALTER TABLE public.profiles ENABLE ROW LEVEL SECURITY;

CREATE POLICY rls_select ON public.profiles FOR SELECT
USING (
    
);

CREATE POLICY rls_insert ON public.profiles FOR INSERT
WITH CHECK (
    
);

CREATE POLICY rls_update ON public.profiles FOR UPDATE
USING (
    
) WITH CHECK (

);

CREATE POLICY rls_delete ON public.profiles FOR DELETE
USING (

);



-- Integrity Triggers
CREATE OR REPLACE TRIGGER tg_register_entity BEFORE INSERT ON public.profiles
FOR EACH ROW
EXECUTE FUNCTION public.tgfn_register_entity();

CREATE OR REPLACE TRIGGER tg_update_timestamp AFTER UPDATE ON public.profiles
FOR EACH ROW
EXECUTE FUNCTION public.tgfn_update_timestamp();

CREATE OR REPLACE TRIGGER tg_soft_delete AFTER DELETE ON public.profiles
REFERENCING OLD TABLE AS deleting
FOR EACH STATEMENT
WHEN (current_setting('app.hard_delete', TRUE)::BOOLEAN IS NOT TRUE)
EXECUTE FUNCTION public.tgfn_soft_delete();
