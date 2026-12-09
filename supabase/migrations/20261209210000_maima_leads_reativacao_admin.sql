-- Allow only administrators to reactivate a lead after recording a new authorization.
ALTER TABLE public.maima_leads
  ADD COLUMN IF NOT EXISTS reativacao_autorizacao_referencia text,
  ADD COLUMN IF NOT EXISTS reativada_em timestamptz,
  ADD COLUMN IF NOT EXISTS reativada_por uuid REFERENCES auth.users(id);

CREATE OR REPLACE FUNCTION public.maima_guard_lead_reactivation()
RETURNS trigger
LANGUAGE plpgsql
SET search_path = ''
AS $$
BEGIN
  IF (OLD.nao_contactar IS TRUE OR OLD.estado = 'nao_contactar')
     AND NEW.nao_contactar IS FALSE
     AND NEW.estado <> 'nao_contactar' THEN
    IF public.maima_current_role() IS DISTINCT FROM 'admin' THEN
      RAISE EXCEPTION 'Apenas um administrador pode reativar uma lead bloqueada.';
    END IF;

    IF NULLIF(pg_catalog.btrim(NEW.reativacao_autorizacao_referencia), '') IS NULL THEN
      RAISE EXCEPTION 'A referência da nova autorização é obrigatória para reativar a lead.';
    END IF;

    NEW.reativacao_autorizacao_referencia := pg_catalog.btrim(NEW.reativacao_autorizacao_referencia);
    NEW.reativada_em := pg_catalog.now();
    NEW.reativada_por := auth.uid();
  ELSE
    -- Keep the audit fields immutable outside a valid reactivation transition.
    NEW.reativacao_autorizacao_referencia := OLD.reativacao_autorizacao_referencia;
    NEW.reativada_em := OLD.reativada_em;
    NEW.reativada_por := OLD.reativada_por;
  END IF;

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS maima_guard_lead_reactivation ON public.maima_leads;
CREATE TRIGGER maima_guard_lead_reactivation
BEFORE UPDATE ON public.maima_leads
FOR EACH ROW
EXECUTE FUNCTION public.maima_guard_lead_reactivation();
