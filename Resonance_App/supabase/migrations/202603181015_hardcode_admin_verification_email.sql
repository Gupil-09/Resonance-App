-- ============================================================================
-- Enforce hard-coded admin recipient for verification submission notifications
-- ============================================================================

CREATE OR REPLACE FUNCTION public.queue_verification_emails()
RETURNS TRIGGER
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
    normalized_new_status TEXT := lower(trim(COALESCE(NEW.verification_status, '')));
    normalized_old_status TEXT := '';
    function_url TEXT := COALESCE(
        NULLIF(current_setting('app.settings.verification_email_function_url', true), ''),
        'https://wzlgaxejwruhhsmgymcg.supabase.co/functions/v1/send-verification-email'
    );
    function_secret TEXT := current_setting('app.settings.verification_email_function_secret', true);
    admin_alert_email TEXT := 'iamramanjot444@gmail.com';
    submission_payload JSONB;
    request_headers JSONB;
    inserted_log_id UUID;
BEGIN
    IF TG_OP = 'UPDATE' THEN
        normalized_old_status := lower(trim(COALESCE(OLD.verification_status, '')));
    END IF;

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

    RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_queue_verification_emails ON public.author_verifications;
CREATE TRIGGER trg_queue_verification_emails
AFTER INSERT OR UPDATE OF verification_status
ON public.author_verifications
FOR EACH ROW
EXECUTE FUNCTION public.queue_verification_emails();
