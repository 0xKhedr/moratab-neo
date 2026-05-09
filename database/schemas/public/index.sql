-- Common Domains
CREATE DOMAIN public.name AS VARCHAR(60) CHECK (char_length(value) >= 1);
CREATE DOMAIN public.phone AS VARCHAR(30) CHECK (char_length(value) >= 1 AND value ~ '^\d*$');
CREATE DOMAIN public.paragraph AS VARCHAR(1024);
CREATE DOMAIN public.fraction AS REAL CHECK (value BETWEEN 0 AND 1);



-- Enumerated Types
CREATE TYPE public.permits_authority AS ENUM ('absent', 'default', 'sovereign', 'absolute');



-- Trigger Function Definitions
CREATE OR REPLACE FUNCTION public.tgfn_register_entity()
    RETURNS TRIGGER
    SECURITY DEFINER
    SET search_path = ''
AS $$
    BEGIN
        INSERT INTO graph.entities (id, type)
        SELECT NEW.id, TG_RELID;

        RETURN NEW;
    END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION public.tgfn_update_timestamp()
    RETURNS TRIGGER
    SECURITY DEFINER
    SET search_path = ''
AS $$
    BEGIN
        NEW.updated_at := CURRENT_TIMESTAMP;
        NEW.updated_by := current_setting('request.jwt.claims.profile', TRUE)::UUID;

        RETURN NEW;
    END;
$$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION public.tgfn_soft_delete()
    RETURNS TRIGGER
    SECURITY DEFINER
    SET search_path = ''
AS $$
    BEGIN
        INSERT INTO public.landfill (id, type, data)
        SELECT id, TG_TABLE_NAME, to_jsonb(deleted) - 'id'
        FROM deleted;

        RETURN NULL;
    END;
$$ LANGUAGE plpgsql;



-- Utility Function Definitions
CREATE OR REPLACE FUNCTION public.fn_get_authority(p_profile UUID, p_entity UUID)
    RETURNS public.permits_authority
    SECURITY DEFINER
    SET search_path = ''
AS $$
    RETURN (SELECT public.permits.authority
            FROM public.permits
            JOIN graph.closure ON public.permits.entity = graph.closure.ancestor
            WHERE public.permits.profile = p_profile AND public.permits.is_active AND graph.closure.entity = p_entity
            ORDER BY graph.closure.distance ASC, public.permits.authority DESC
            LIMIT 1);
$$ LANGUAGE plpgsql;



-- Miscellaneous Function Definitions
CREATE OR REPLACE FUNCTION public.fn_hook_profile(event JSONB)
    RETURNS JSONB
    SECURITY DEFINER
    STABLE
    SET search_path = ''
AS $$
    DECLARE
        v_profile   UUID;
    BEGIN
        SELECT id INTO v_profile
        FROM public.profiles
        WHERE "user" = (event ->> 'user_id')::UUID;

        IF NOT FOUND THEN
            RETURN event;
        END IF;

        event := jsonb_set(event, '{claims,profile}', to_jsonb(v_profile), TRUE);

        RETURN event;
    END;
$$ LANGUAGE plpgsql;
