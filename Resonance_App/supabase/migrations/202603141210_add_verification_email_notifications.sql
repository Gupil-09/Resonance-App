-- ============================================================================
-- Verification Email Notifications (admin on submit, author on approve)
-- ============================================================================
-- Required DB settings (set once in Supabase SQL editor):
--   ALTER DATABASE postgres SET app.settings.verification_email_function_url =
--     'https://wzlgaxejwruhhsmgymcg.supabase.co/functions/v1/send-verification-email';
--   ALTER DATABASE postgres SET app.settings.verification_email_function_secret =
--     '<shared-secret-used-by-edge-function>';
-- Optional override:
--   ALTER DATABASE postgres SET app.settings.admin_alert_email =
--     'iamramanjot444@gmail.com';

CREATE EXTENSION IF NOT EXISTS pg_net;

CREATE TABLE IF NOT EXISTS public.email_delivery_log (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    verification_id UUID NOT NULL REFERENCES public.author_verifications(id) ON DELETE CASCADE,
    event_type TEXT NOT NULL,
    recipient_email TEXT,
    payload JSONB,
    requested_at TIMESTAMPTZ NOT NULL DEFAULT NOW(),
    provider_status TEXT NOT NULL DEFAULT 'queued',
    provider_response JSONB,
    UNIQUE (verification_id, event_type)
);

ALTER TABLE public.email_delivery_log ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Service role can read delivery log" ON public.email_delivery_log;
CREATE POLICY "Service role can read delivery log" ON public.email_delivery_log
    FOR SELECT USING (auth.role() = 'service_role');

DROP POLICY IF EXISTS "Service role can insert delivery log" ON public.email_delivery_log;
CREATE POLICY "Service role can insert delivery log" ON public.email_delivery_log
    FOR INSERT WITH CHECK (auth.role() = 'service_role');

DROP POLICY IF EXISTS "Service role can update delivery log" ON public.email_delivery_log;
CREATE POLICY "Service role can update delivery log" ON public.email_delivery_log
    FOR UPDATE USING (auth.role() = 'service_role')
    WITH CHECK (auth.role() = 'service_role');

CREATE OR REPLACE FUNCTION public.queue_verification_emails()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    normalized_new_status TEXT := lower(trim(COALESCE(NEW.verification_status, '')));
    normalized_old_status TEXT := lower(trim(COALESCE(OLD.verification_status, '')));
    function_url TEXT := current_setting('app.settings.verification_email_function_url', true);
    function_secret TEXT := current_setting('app.settings.verification_email_function_secret', true);
    admin_alert_email TEXT := COALESCE(
        NULLIF(current_setting('app.settings.admin_alert_email', true), ''),
        'iamramanjot444@gmail.com'
    );
    submission_payload JSONB;
    approval_payload JSONB;
    request_headers JSONB;
    inserted_log_id UUID;
BEGIN
    -- Send admin alert only when request enters admin review pending.
    IF (TG_OP = 'INSERT' AND normalized_new_status = 'admin_review_pending')
       OR (TG_OP = 'UPDATE' AND normalized_new_status = 'admin_review_pending' AND normalized_old_status <> 'admin_review_pending') THEN

        inserted_log_id := NULL;

        INSERT INTO public.email_delivery_log (
            verification_id,
            event_type,
            recipient_email,
            payload
        )
        VALUES (
            NEW.id,
            'verification_submitted',
            admin_alert_email,
            jsonb_build_object(
                'eventType', 'verification_submitted',
                'verificationId', NEW.id,
                'authorId', NEW.author_id,
                'authorName', COALESCE(NULLIF(trim(NEW.author_name), ''), NULLIF(trim(NEW.full_name), ''), 'Author'),
                'authorEmail', NEW.author_email,
                'bookTitle', COALESCE(NULLIF(trim(NEW.book_title), ''), 'Untitled Book'),
                'submittedAt', COALESCE(NEW.submission_date, NOW()),
                'adminEmail', admin_alert_email
            )
        )
        ON CONFLICT (verification_id, event_type) DO NOTHING
        RETURNING id INTO inserted_log_id;

        IF inserted_log_id IS NOT NULL THEN
            submission_payload := jsonb_build_object(
                'eventType', 'verification_submitted',
                'verificationId', NEW.id,
                'authorId', NEW.author_id,
                'authorName', COALESCE(NULLIF(trim(NEW.author_name), ''), NULLIF(trim(NEW.full_name), ''), 'Author'),
                'authorEmail', NEW.author_email,
                'bookTitle', COALESCE(NULLIF(trim(NEW.book_title), ''), 'Untitled Book'),
                'submittedAt', COALESCE(NEW.submission_date, NOW()),
                'adminEmail', admin_alert_email
            );

            IF COALESCE(function_url, '') <> '' THEN
                request_headers := jsonb_build_object('Content-Type', 'application/json');
                IF COALESCE(function_secret, '') <> '' THEN
                    request_headers := request_headers || jsonb_build_object('Authorization', 'Bearer ' || function_secret);
                END IF;

                PERFORM net.http_post(
                    url := function_url,
                    headers := request_headers,
                    body := submission_payload
                );
            END IF;
        END IF;
    END IF;

    -- Send author alert only when status transitions to verified.
    IF (TG_OP = 'UPDATE' AND normalized_new_status = 'verified' AND normalized_old_status <> 'verified')
       OR (TG_OP = 'INSERT' AND normalized_new_status = 'verified') THEN

        inserted_log_id := NULL;

        INSERT INTO public.email_delivery_log (
            verification_id,
            event_type,
            recipient_email,
            payload
        )
        VALUES (
            NEW.id,
            'verification_approved',
            NEW.author_email,
            jsonb_build_object(
                'eventType', 'verification_approved',
                'verificationId', NEW.id,
                'authorId', NEW.author_id,
                'authorName', COALESCE(NULLIF(trim(NEW.author_name), ''), NULLIF(trim(NEW.full_name), ''), 'Author'),
                'authorEmail', NEW.author_email,
                'bookTitle', COALESCE(NULLIF(trim(NEW.book_title), ''), 'Your book')
            )
        )
        ON CONFLICT (verification_id, event_type) DO NOTHING
        RETURNING id INTO inserted_log_id;

        IF inserted_log_id IS NOT NULL THEN
            approval_payload := jsonb_build_object(
                'eventType', 'verification_approved',
                'verificationId', NEW.id,
                'authorId', NEW.author_id,
                'authorName', COALESCE(NULLIF(trim(NEW.author_name), ''), NULLIF(trim(NEW.full_name), ''), 'Author'),
                'authorEmail', NEW.author_email,
                'bookTitle', COALESCE(NULLIF(trim(NEW.book_title), ''), 'Your book')
            );

            IF COALESCE(function_url, '') <> '' THEN
                request_headers := jsonb_build_object('Content-Type', 'application/json');
                IF COALESCE(function_secret, '') <> '' THEN
                    request_headers := request_headers || jsonb_build_object('Authorization', 'Bearer ' || function_secret);
                END IF;

                PERFORM net.http_post(
                    url := function_url,
                    headers := request_headers,
                    body := approval_payload
                );
            END IF;
        END IF;
    END IF;

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_queue_verification_emails ON public.author_verifications;
CREATE TRIGGER trg_queue_verification_emails
AFTER INSERT OR UPDATE OF verification_status
ON public.author_verifications
FOR EACH ROW
EXECUTE FUNCTION public.queue_verification_emails();
