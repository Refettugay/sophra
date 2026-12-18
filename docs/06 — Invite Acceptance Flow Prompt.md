# Invite Acceptance Flow — Code Mode Brief

## What I need

Fix a critical broken flow in the schedule app at **https://schedule.runsophra.com/**.

**Current behavior (broken):**
1. Manager clicks "Invite user" in the app → enters staff email → backend creates a user record for that email.
2. Staff receives an email with a generic "Accept the invite" link.
3. Clicking the link drops the user on the **regular sign-in page** (`/login`). They have no password yet, so they can't sign in.
4. They click "Sign up" → enter their name + email + a new password → click "Create account" → get the error **"User already registered"** because the manager's invite already created their record.
5. The invited staff member is locked out. They cannot complete account setup. They have to call me.

**Desired behavior:**
1. The invite link must point to a dedicated **set-your-password page** (e.g. `/invite/[token]`).
2. The token in the URL identifies the pending user.
3. The page shows the staff member's name and email (read-only, pre-filled from the invite record).
4. They enter and confirm a new password → submit.
5. On success, their account is activated, the token is consumed, and they're signed in (or redirected to `/login` with a success toast).
6. Expired or already-used tokens show a clear error with a "Contact your manager" message.

---

## Step 0 — Before you write any code

Do these checks first and report what you found before making changes:

1. **Find the repo.** Look for the schedule app codebase. Most likely under one of:
   - `C:\Users\refet\OneDrive\Documents\` (subfolders)
   - `C:\Users\refet\OneDrive\Desktop\` (subfolders)
   - `C:\Users\refet\Documents\GitHub\`
   - `C:\Users\refet\source\` or `C:\Users\refet\projects\`

   You're looking for the project that powers `schedule.runsophra.com`. Look for a `package.json` or similar that references "sophra", "schedule", "runsophra", or related deps. If you can't find it, stop and ask — don't guess.

2. **Identify the tech stack.** Tell me:
   - Frontend framework (Next.js, plain React, etc.)
   - Backend / API (Next.js API routes, Express, FastAPI, Supabase, Firebase, etc.)
   - Auth library / approach (NextAuth, Supabase Auth, Firebase Auth, Clerk, custom JWT, etc.)
   - Database (Postgres via Supabase, Prisma + Postgres, MongoDB, etc.)

3. **Map the current invite flow.** Find and report:
   - The endpoint or function that creates an invite (the manager's "Invite user" button — what does it call? what does it write to the DB?)
   - The schema of the user / invite tables (columns, constraints, foreign keys)
   - How the invite email is currently triggered (auth provider's built-in template? a custom function? a Supabase magic link? a transactional email service like Resend/SendGrid?)
   - The current invite link URL pattern (what does the link in the email look like, and what page does it route to?)

4. **Identify the auth provider's invite primitive (if any).** Many auth providers (Supabase, Firebase, Clerk) have a built-in "invite user" function that generates a token and an email. If we're using one of those, we might be able to reconfigure it rather than reinvent it. Tell me what's available before designing the new flow.

**STOP after step 0** and show me the report. Don't proceed to changes until I confirm.

---

## Step 1 — Decide on the invite-token mechanism

Based on what you found in step 0, propose ONE of these two paths and wait for my approval:

**Path A — Use the auth provider's built-in invite (preferred if available).**
For example, Supabase has `supabase.auth.admin.inviteUserByEmail()` which generates a token, sends an email (template configurable), and presents a "set password" page. Most platforms have an equivalent. If we're already using one of these, reconfigure it to point the redirect to our own `/invite/[token]` page so we control the UI and email design.

**Path B — Build a custom invite token.**
If the auth provider doesn't have a usable primitive, create a new `invites` table with:
- `id` (uuid, primary key)
- `email` (text, indexed)
- `name` (text, optional — captured by manager)
- `token_hash` (text — store the SHA-256 hash, never the raw token)
- `created_by` (uuid — the manager's user id)
- `created_at` (timestamp)
- `expires_at` (timestamp — default `created_at + 7 days`)
- `used_at` (timestamp, nullable — null until consumed)

The "Invite user" action generates a random 32-byte token, stores its hash, and emails the raw token. The acceptance endpoint hashes the incoming token and looks it up.

Tell me which path you recommend and why. Wait for my approval.

---

## Step 2 — Build the `/invite/[token]` page

Once I approve the path, build the page:

**Route:** `/invite/[token]` (dynamic param)

**On page load:**
1. Read the token from the URL.
2. Call a server-side validation endpoint:
   - If token is invalid / not found → render **"This invite link is invalid"** error state with a message: *"Please ask your manager to send a new invitation."*
   - If token is expired → render **"This invitation has expired"** error state with the same contact-manager message.
   - If token has already been used → render **"This invitation has already been accepted"** with a "Sign in" link.
   - If valid → render the form.

**Form layout (matches the existing sign-up page in screenshot):**
- Sophra wordmark (top, centered) — same as `/login` and `/signup`
- H1: **"Set your password"** (sentence case, weight 500, color `--brand-brown`)
- Subhead: *"Welcome, [first name]. Create a password to access your schedule."* (color `--ink-muted`)
- Read-only field showing **Name** (pre-filled, locked, slight muted styling so it's clear it can't be edited)
- Read-only field showing **Email** (pre-filled, locked)
- Password input (minimum 8 characters — match whatever the existing `/signup` page enforces)
- Confirm password input (must match)
- Olive pill primary button: **"Create account"**
- Below button: secondary muted text *"Already have an account?"* → "Sign in" link to `/login`

**Validation:**
- Show inline errors below the field (red `--danger` text, sentence case, no exclamation marks)
- Disable submit button while request is in flight
- Show button loading state ("Creating account...") during submission

**On successful submit:**
- Server marks token as used (sets `used_at`), sets the user's password, marks user as activated.
- Either auto-sign-in and redirect to `/schedule`, OR redirect to `/login?welcome=1` with a success message *"Account created. Sign in to continue."* — your call based on the auth provider's pattern.

**Brand styling:** match the existing `/login` and `/signup` pages exactly — same cream background, same input styling, same olive pill button, same wordmark size and position. The user should not be able to tell this is a different page from the rest of the auth surface, except for the heading copy.

---

## Step 3 — Update the "Invite user" admin action

The manager's existing "Invite user" button currently creates a user record directly. Change it so it instead:

1. Creates the invite record (email, name, token_hash, expires_at) — OR triggers the auth provider's invite primitive, depending on Step 1.
2. Sends the invite email containing the link `https://schedule.runsophra.com/invite/[raw_token]`.
3. Does NOT create a fully usable account yet — the account is activated only when the invite is accepted.

If your current schema has a single `users` table where the invite created a "shell" user record with a null password, you have two options:
- **Option 1:** Keep the shell user, but add an `is_activated` boolean column. The invite acceptance flips it to `true` and sets the password.
- **Option 2:** Don't create the user until the invite is accepted. The `invites` table is the only thing that exists pre-acceptance; the user row is created on successful submit of the `/invite/[token]` form.

Recommend whichever is less invasive given the current schema. Wait for approval before changing the schema.

---

## Step 4 — Handle the edge case where someone hits `/login` without an account

After the fix above, the **"User already registered"** error on the existing `/signup` page should ideally never fire for invited users — they'll be on `/invite/[token]` instead. But for safety:

- On the existing `/signup` page, if the email entered matches an unactivated invited user, the error message should be **"You've been invited to Sophra. Please use the link in your invite email to set up your account."** instead of the current bare "User already registered."
- Optionally, include a "Resend invite email" link — but only if you can plumb it through cleanly. Don't build it if it's a rabbit hole.

---

## Step 5 — Manual test before declaring done

Walk through the full flow on a real browser session and report what you saw:

1. As a manager, click "Invite user" → enter a test email → submit. Confirm the email is received (check inbox).
2. Click the link in the invite email. Confirm you land on `/invite/[token]` (not `/login`).
3. Confirm the name and email are pre-filled and read-only.
4. Submit a weak password → see inline validation error.
5. Submit a valid password → land on the schedule (or `/login` with success message, depending on Step 2 decision).
6. Try to use the same invite link a second time → see the "already accepted" error state.
7. Manually expire an invite (set `expires_at` to a past time in the DB) → click the link → see the "expired" error state.
8. Take screenshots of each state and share them.

---

## What NOT to change

- Do not touch the schedule grid, role color coding, drag-drop, week nav, or any operational logic. This work is auth-flow-only.
- Do not change the existing `/login` page styling. The new `/invite/[token]` page must match it visually.
- Do not introduce a new auth provider. Use whatever's already wired up.

---

## Brand reference

All brand tokens, colors, typography, and the pill button pattern are defined in:
- `C:\Users\refet\OneDrive\Desktop\AI Projects\Scheduler Reader\Sophra Brand\00 — Sophra Briefing (paste into new session).md`
- `C:\Users\refet\OneDrive\Desktop\AI Projects\Scheduler Reader\Sophra Brand\Sophra Brand Sheet.pdf`

The existing `/login` and `/signup` pages already use these tokens. Match them.
