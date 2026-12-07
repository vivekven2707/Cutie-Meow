# Cutie Meow — friendship & live-chat starter

A mobile-friendly Next.js starter with Supabase accounts/database, Razorpay INR checkout verification, token wallet, free private text messaging, a 5-token-per-started-minute video-call billing API, LiveKit token endpoint, and an email allow-list admin dashboard.

## Important before you launch
- This is a starter/MVP, not a finished production service.
- It is for adults (18+) only. Add robust age assurance, moderation, block/report workflows, privacy/terms/refund pages, grievance contact, retention rules and legal review before public launch.
- Razorpay and other gateways may restrict paid chat, virtual credits, video/social products or creator payouts. **Get written approval for the exact business model before taking payments.** Never disguise the business category.
- Use Razorpay TEST keys first. Never put secret keys in browser code or GitHub.
- Token packs in `app/wallet/page.tsx` are illustrative. Do not activate real payments until provider approval and policies are ready.
- Text messages are free. The invited caller pays 5 tokens for each started minute of an accepted video call. The first 5-token minute is charged at acceptance; later minutes are charged by the server billing heartbeat.
- The starter includes LiveKit React video room UI and a caller-side 15-second heartbeat. The server charges 5 tokens for the first started minute when the invite is accepted, then charges subsequent started minutes through a locked SQL transaction. Load-test and security-review this before production.
- No token withdrawal, resale, gifting, or transfer is implemented. Do not promise these features.
- Admin currently provides a protected payment overview; it is not a full moderation console.
- The video endpoint issues room tokens, but a production calling UI, mutual invitation/acceptance, call lifecycle, abuse reporting and consent UX still need to be completed. Do not advertise video calling as live until those are built and tested.

## 1. Create services
1. Create a Supabase project: https://supabase.com
2. Open **SQL Editor**, paste `supabase/schema.sql`, and run it.
3. In Supabase Authentication, enable email sign-up and email confirmation. Set your site URL and redirect URLs.
4. Create a Razorpay account and request approval for your exact service. Start with TEST mode keys.
5. Create a LiveKit Cloud project: https://cloud.livekit.io
6. Deploy to Vercel or another Node-compatible host.

## 2. Configure environment
Copy `.env.example` to `.env.local`, then fill in:
- Supabase project URL and anon key from Project Settings → API.
- Supabase service role key. Server-only; never expose it.
- Razorpay TEST key ID and secret. `NEXT_PUBLIC_RAZORPAY_KEY_ID` is the public key ID only.
- LiveKit URL, API key and secret.
- `ADMIN_EMAILS` with the exact email address(es) allowed to open `/admin`.
- `NEXT_PUBLIC_SITE_URL`.

## 3. Run locally
Requires Node.js 20 or later.
```bash
npm install
cp .env.example .env.local
npm run dev
```
Open http://localhost:3000. Register an adult test account and confirm its email.

## 4. Push to GitHub
```bash
git init
git add .
git commit -m "Create Cutie Meow friendship platform"
git branch -M main
git remote add origin https://github.com/YOUR-USERNAME/cutie-meow.git
git push -u origin main
```
Do not commit `.env.local`.

## 5. Deploy
1. Import the GitHub repository into Vercel.
2. Add all `.env.local` variables in Vercel → Project → Settings → Environment Variables.
3. Set `NEXT_PUBLIC_SITE_URL` to your HTTPS domain.
4. Add the production domain to Supabase Auth redirect URLs.
5. Deploy and test with Razorpay TEST mode. Switch to live keys only after approval and end-to-end testing.

## 6. Current routes
- `/` landing page
- `/signup`, `/login`, `/account`
- `/discover`, `/chat`
- `/wallet`
- `/video` (create/accept/end invitations)
- `/video/room/[callId]` (LiveKit video room; explicit join consent and caller billing heartbeat)
- `/api/calls/create`, `/api/calls/accept`, `/api/calls/heartbeat`, `/api/calls/end`
- `/admin` (email allow-list)
- `/safety`
- `/api/payments/order` and `/api/payments/verify`
- `/api/livekit/token`

## Production work still required
- Add robust adult age verification (a checkbox alone is not age assurance).
- Build full two-sided video call invitation/acceptance UI using LiveKit, with both users consenting.
- Add realtime moderation, user block/report, profile editing, rate limits, spam controls and admin case management.
- Add webhook reconciliation for Razorpay, idempotent payment processing, refunds/disputes and accounting reconciliation. The sample client signature verification is not a substitute for a full payment operations workflow.
- The sample video billing functions deduct 5 tokens per started minute on the server, using a locked call row and unique ledger key. Keep this server-side model; never trust a client-supplied balance, price, duration or call status.
- Add privacy policy, terms, refund/cancellation policy and customer support/grievance details.
- Have payment provider, legal counsel and security reviewer approve the final service.

## Architecture
Next.js app · Supabase Auth/Postgres · Razorpay Orders/Checkout · LiveKit access-token endpoint.


## Upgrade an existing Cutie Meow database
If you already ran the original `supabase/schema.sql`, do **not** run the whole base schema again just to add video billing. Instead, paste and run `supabase/video_billing_migration.sql` in the Supabase SQL Editor. It adds call sessions, ledger fields, RLS visibility and server-only billing functions. Then redeploy the updated app.
