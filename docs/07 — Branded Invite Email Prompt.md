# Branded Invite Email — Code Mode Brief

## What I need

Replace the current bare-bones invite email sent by the schedule app with a properly branded HTML email that looks like it's from a real company, not a phishing attempt.

**Current email (broken):**
- Subject: "You have been invited"
- From: "Sophra Scheduler"
- Body: a single line "You have been invited to create a user on https://schedule.runsophra.com. Follow this link to accept the invite:" + a plain blue underlined "Accept the invite" link.
- No logo, no branding, no context, no signature, no footer.
- Staff have flagged it as suspicious.

**Desired email:**
A fully branded HTML email matching Sophra brand identity (cream chrome, olive CTA, wordmark, dark surface footer). The full design and HTML/CSS is already prototyped in:
`C:\Users\refet\OneDrive\Desktop\AI Projects\Scheduler Reader\email-invite-preview.html`

That preview file is the source of truth for the design. Use its markup and styling, adapted for email-client compatibility.

---

## Prerequisite

This prompt assumes the **invite acceptance flow** (`06 — Invite Acceptance Flow Prompt.md`) is already implemented. The email's CTA links to `/invite/[token]`, which must exist and work before this email is useful.

If `06` hasn't been implemented yet, stop and tell me — don't build the email pointing at a broken page.

---

## Step 0 — Before you write any code

1. **Find the email-sending code.** In the same repo as the schedule app, locate where the current invite email is generated and sent. Likely candidates:
   - An auth provider's built-in template (Supabase Auth → Email Templates → "Invite user")
   - A transactional email service (Resend, SendGrid, Postmark, Mailgun) called from a server function
   - A direct SMTP send from a backend route

   Tell me what you found, where it lives, and how the email body is currently authored (raw HTML string? template file? auth-provider's web UI template?).

2. **Identify the variables already passed to the email.** The current email presumably has at least the invite link. Tell me what other variables are available at the email-render moment:
   - Recipient first name / full name?
   - Recipient email?
   - Inviting manager's name?
   - Restaurant / location name?
   - Token / accept-invite URL?

3. **Identify the email-template language / system.** Is it:
   - Plain string interpolation (`${variable}`)?
   - Handlebars / Mustache (`{{variable}}`)?
   - JSX / React Email / MJML?
   - Auth-provider variables (Supabase uses `{{ .ConfirmationURL }}`, `{{ .Email }}`, etc.)?

   The HTML in the preview file uses placeholder text in square brackets (`[First Name]`, `[token]`). Convert those to whichever syntax the email system uses.

**STOP after step 0** and show me the report. Don't proceed until I confirm.

---

## Step 1 — Adapt the preview HTML for email-client compatibility

The preview HTML uses modern CSS that works in browsers but **not in all email clients** (especially Outlook). Convert it as follows. Wait for my approval on the converted version before sending it anywhere.

### Conversions required

1. **Replace flexbox/grid layouts with table-based layouts.** Outlook (Windows) renders most flex/grid as broken. The header, body, expect-list, and footer should all be `<table>` structures with `cellpadding="0" cellspacing="0" border="0"`.

2. **Inline all CSS.** Move every style from the `<style>` block into `style="..."` attributes on each element. Use a tool or do it by hand. Keep one `<style>` block in the `<head>` only for `@media` queries (mobile responsive) and pseudo-classes (`:hover`).

3. **Replace pseudo-elements.** The eyebrow labels in the preview use `::before` for the horizontal hairline. Email clients don't support pseudo-elements. Replace with an inline `<span>` containing a 24px-wide bordered element, or skip the hairline in email and just use the uppercase tracked text alone.

4. **Replace the counter-based numbered list.** The "What happens next" list uses CSS counters (`counter-reset`, `counter-increment`). Email clients don't support these. Hard-code the "01", "02", "03" labels as `<span>` elements inside each `<li>`.

5. **Host the logo image.** The preview references `Sophra Brand/logo/wordmark-640x200.png` as a relative path. Email needs an absolute URL. Upload the wordmark to:
   - `https://schedule.runsophra.com/email-assets/wordmark.png` (preferred — same domain as the product)
   - OR a CDN if one is already in use

   Use the **640×200 version** (`wordmark-640x200.png`) — it's the right resolution for retina displays at the 140px display width.

6. **Set explicit `width` and `height` on the logo `<img>` tag.** Email needs `width="140"` and a CSS `max-width` so it scales correctly. Add `style="display: block; width: 140px; max-width: 140px; height: auto;"`.

7. **Fonts.** Inter is not a websafe font. Most email clients will fall back to Arial / Helvetica. The preview's font stack already has the fallback (`"Inter", "Poppins", system-ui, -apple-system, sans-serif`) — keep that, and accept that some clients will render in the fallback. Don't try to embed web fonts via `@font-face` (most email clients strip it).

8. **Remove the "preview-page" wrapper styles** (the gray backdrop and "Email preview · desktop and mobile" label). Those are scaffolding for the local preview and don't belong in the actual email.

9. **Add a plain-text alternative.** Most email systems accept a separate plain-text body that renders for users with HTML disabled or for accessibility. Compose a clean text-only version mirroring the HTML content (see Step 3 below).

10. **Test rendering in Outlook, Gmail (web + iOS app), and Apple Mail** before declaring done. Use a service like Litmus, EmailOnAcid, or a free tool like Mail Tester / PutsMail. Take screenshots of each.

---

## Step 2 — Variables and personalization

Replace the placeholders in the HTML with real template variables:

| Placeholder in preview | Replace with | Notes |
|---|---|---|
| `[First Name]` | Recipient's first name | If only full name is available, split on first space. If neither is available, fall back to `"there"` (so the line reads "Welcome to Sophra Schedule, there." — awkward but never blank) |
| `[token]` (in URL) | The actual invite token | Generated by the flow in `06` |
| `Refet Tugay` (inviter name) | Manager who sent the invite | Pull from the invite record's `created_by` user lookup |
| Restaurant brand mention ("Meyhouse Restaurant & Jazz Club and Meze Kebab") | Hard-code for now | Future: pull dynamically per location once multi-tenant is real. For now, the company is one operator (me) and these names are accurate. |

The "Welcome to Sophra Schedule, [First Name]." headline becomes:
- If we have a first name: **"Welcome to Sophra Schedule, Sezer."**
- If we don't: **"Welcome to Sophra Schedule."** (drop the comma + name entirely — better than awkward "there")

---

## Step 3 — Plain-text fallback

Create a plain-text version of the email body. Most transactional email systems accept this as a separate field. Use this content:

```
Welcome to Sophra Schedule

[Inviter Name] has invited you to join Sophra Schedule — the staff
scheduling system used at Meyhouse Restaurant & Jazz Club and Meze
Kebab.

Once you set up your account, you'll be able to see your weekly
schedule, your assigned shifts, and your station — all in one place,
on any device.

Set up your account:
https://schedule.runsophra.com/invite/[token]

What happens next:
  1. Click the link above to confirm your email.
  2. Create a password for your account.
  3. Sign in to view your upcoming shifts and station assignments.

Didn't expect this email? If you weren't expecting an invitation
from Sophra, you can safely ignore this message — no account will
be created. This invitation expires in 7 days.

—
sophra
A hospitality operations group.
runsophra.com  ·  support@runsophra.com

Sent because you were invited by your manager. © 2026 Sophra.
```

Replace the bracketed placeholders with the same template syntax used in the HTML version.

---

## Step 4 — Subject line and "From" identity

**Subject:** `You're invited to Sophra Schedule`

Avoid the current `"You have been invited"` (vague, scammy). Avoid putting names in the subject (some clients truncate, and personalized subjects can trip spam filters). Avoid emojis.

**From name:** `Sophra Schedule` (keep the existing — it's fine)

**From email:** Whatever the current sending domain is. If it's a generic `noreply@supabase.co` or similar provider domain, that's a major contributor to the "scammy" feeling. Tell me what it currently is and recommend whether to set up SPF/DKIM on a `runsophra.com` sender (e.g., `noreply@runsophra.com` or `invites@runsophra.com`). Don't change the sender domain without asking — it requires DNS work.

**Reply-to:** `support@runsophra.com` (or whichever support address I confirm in step 0). Avoid setting reply-to to a noreply address — emails that say "do not reply" feel cold.

---

## Step 5 — Verify and report

After implementing, do a real-world test:

1. From the manager UI, send a test invite to your own email.
2. Open the email in:
   - Gmail web
   - Gmail iOS app
   - Apple Mail (Mac and iPhone if available)
   - Outlook web (or desktop if available)
3. Take a screenshot from each.
4. Click the link from a real email. Confirm it lands on `/invite/[token]` and the flow works end-to-end.
5. Send the email to a test inbox and run it through https://www.mail-tester.com/ — get a deliverability score. If it's below 8/10, report what's flagged (SPF, DKIM, DMARC, body-to-image ratio, suspicious-words list, etc.) and we'll fix.
6. Compare the new email side-by-side with the old "scammy" version (screenshot of both) so I can see the difference.

---

## What NOT to change

- Do not change the invite *flow* (token generation, acceptance page, etc.) — that's the scope of `06`. This prompt is email-design-only.
- Do not change the `/invite/[token]` page styling.
- Do not introduce a new transactional email provider. Use whatever's already wired up unless you have a strong specific reason and ask first.

---

## Source files

- **Preview HTML (design source of truth):** `C:\Users\refet\OneDrive\Desktop\AI Projects\Scheduler Reader\email-invite-preview.html`
- **Sophra wordmark (640×200 PNG, use in email header):** `C:\Users\refet\OneDrive\Desktop\AI Projects\Scheduler Reader\Sophra Brand\logo\wordmark-640x200.png`
- **Brand briefing (colors, typography, design rules):** `C:\Users\refet\OneDrive\Desktop\AI Projects\Scheduler Reader\Sophra Brand\00 — Sophra Briefing (paste into new session).md`
