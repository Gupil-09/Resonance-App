import { Resend } from "npm:resend@4.1.2";

type VerificationEventType = "verification_submitted" | "verification_approved";

type VerificationEmailPayload = {
  eventType: VerificationEventType;
  verificationId: string;
  authorId?: string;
  authorName?: string;
  authorEmail?: string | null;
  bookTitle?: string;
  submittedAt?: string;
  adminEmail?: string;
};

const ADMIN_ALERT_EMAIL = "iamramanjot444@gmail.com";

function htmlShell(title: string, body: string): string {
  return `
    <!doctype html>
    <html>
      <head>
        <meta charset="utf-8" />
        <meta name="viewport" content="width=device-width, initial-scale=1" />
        <title>${title}</title>
      </head>
      <body style="font-family: -apple-system, BlinkMacSystemFont, 'Segoe UI', sans-serif; background:#f5f7fb; margin:0; padding:24px; color:#0f172a;">
        <div style="max-width:620px; margin:0 auto; background:#ffffff; border:1px solid #e2e8f0; border-radius:12px; padding:24px;">
          <h2 style="margin:0 0 12px; font-size:20px;">${title}</h2>
          ${body}
          <p style="margin-top:24px; font-size:12px; color:#64748b;">Resonance verification notifications</p>
        </div>
      </body>
    </html>
  `;
}

function submittedTemplate(payload: VerificationEmailPayload): { subject: string; html: string } {
  const author = payload.authorName?.trim() || "Author";
  const title = payload.bookTitle?.trim() || "Untitled Book";
  const submitted = payload.submittedAt ? new Date(payload.submittedAt).toLocaleString("en-US") : "Just now";

  return {
    subject: `New verification request: ${title}`,
    html: htmlShell(
      "New author verification request",
      `
      <p style="margin:0 0 12px;">A new book verification request is waiting for admin review.</p>
      <p style="margin:0 0 6px;"><strong>Author:</strong> ${author}</p>
      <p style="margin:0 0 6px;"><strong>Book:</strong> ${title}</p>
      <p style="margin:0 0 6px;"><strong>Submitted:</strong> ${submitted}</p>
      <p style="margin:16px 0 0;">Open the Resonance Admin app and approve/reject the request after reviewing ISBN, copyright certificate, and book cover legitimacy documents.</p>
      `,
    ),
  };
}

function approvedTemplate(payload: VerificationEmailPayload): { subject: string; html: string } {
  const author = payload.authorName?.trim() || "Author";
  const title = payload.bookTitle?.trim() || "Your book";

  return {
    subject: `Approved: ${title} is verified`,
    html: htmlShell(
      "Verification approved",
      `
      <p style="margin:0 0 12px;">Hi ${author},</p>
      <p style="margin:0 0 12px;">Your book <strong>${title}</strong> has been approved by admin.</p>
      <p style="margin:0 0 12px;">The legitimacy checks for ISBN/certificate/copyright and cover documents are complete.</p>
      <p style="margin:0;">You are now good to go and can start creating your audiobook in Resonance.</p>
      `,
    ),
  };
}

function unauthorized(): Response {
  return new Response(JSON.stringify({ error: "Unauthorized" }), {
    status: 401,
    headers: { "Content-Type": "application/json" },
  });
}

Deno.serve(async (req) => {
  const requestId = crypto.randomUUID();
  try {
    console.log(
      `[send-verification-email][${requestId}] request_start method=${req.method} auth_present=${Boolean(
        req.headers.get("Authorization"),
      )} secret_present=${Boolean(req.headers.get("x-verification-email-secret"))}`,
    );

    const sharedSecret = Deno.env.get("VERIFICATION_EMAIL_SHARED_SECRET")?.trim();
    if (sharedSecret) {
      const providedSecret = req.headers.get("x-verification-email-secret")?.trim() || "";
      if (providedSecret != sharedSecret) {
        console.error(`[send-verification-email][${requestId}] unauthorized_shared_secret_mismatch`);
        return unauthorized();
      }
    }

    const resendApiKey = Deno.env.get("RESEND_API_KEY")?.trim();
    const fromEmail = Deno.env.get("EMAIL_FROM")?.trim();
    if (!resendApiKey || !fromEmail) {
      console.error(`[send-verification-email][${requestId}] missing_env resend_or_from`);
      return new Response(JSON.stringify({ error: "Missing RESEND_API_KEY or EMAIL_FROM" }), {
        status: 500,
        headers: { "Content-Type": "application/json" },
      });
    }

    const payload = (await req.json()) as VerificationEmailPayload;
    const resend = new Resend(resendApiKey);

    let toEmail: string | undefined;
    let subject = "";
    let html = "";

    if (payload.eventType === "verification_submitted") {
      toEmail = ADMIN_ALERT_EMAIL;
      const tpl = submittedTemplate(payload);
      subject = tpl.subject;
      html = tpl.html;
    } else if (payload.eventType === "verification_approved") {
      toEmail = payload.authorEmail?.trim() || undefined;
      if (!toEmail) {
        return new Response(JSON.stringify({ error: "Missing authorEmail for verification_approved" }), {
          status: 400,
          headers: { "Content-Type": "application/json" },
        });
      }
      const tpl = approvedTemplate(payload);
      subject = tpl.subject;
      html = tpl.html;
    } else {
      return new Response(JSON.stringify({ error: "Unsupported eventType" }), {
        status: 400,
        headers: { "Content-Type": "application/json" },
      });
    }

    console.log(
      `[send-verification-email][${requestId}] dispatch event=${payload.eventType} verification_id=${payload.verificationId} to=${toEmail}`,
    );

    const response: any = await resend.emails.send({
      from: fromEmail,
      to: toEmail,
      subject,
      html,
      tags: [
        { name: "app", value: "resonance" },
        { name: "event", value: payload.eventType },
        { name: "verification_id", value: payload.verificationId },
      ],
    });

    if (response?.error) {
      console.error(
        `[send-verification-email][${requestId}] resend_error`,
        JSON.stringify(response.error),
      );
      return new Response(JSON.stringify({ success: false, error: response.error }), {
        status: 502,
        headers: { "Content-Type": "application/json" },
      });
    }

    const providerId = response?.data?.id ?? response?.id ?? "unknown";
    console.log(
      `[send-verification-email][${requestId}] dispatch_success provider_id=${providerId}`,
    );

    return new Response(JSON.stringify({ success: true, data: response }), {
      status: 200,
      headers: { "Content-Type": "application/json" },
    });
  } catch (error) {
    console.error(`[send-verification-email][${requestId}] unhandled_exception`, String(error));
    return new Response(JSON.stringify({ error: String(error) }), {
      status: 500,
      headers: { "Content-Type": "application/json" },
    });
  }
});
