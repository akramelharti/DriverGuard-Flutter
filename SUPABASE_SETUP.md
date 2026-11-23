# DriverGuard — Supabase Phone Auth + Cloud Sync Setup

This is the **backend setup you do once** (needs your own accounts). When it's done,
send me your **Project URL** and **anon public key** and I'll wire up the app
client (login/OTP screens, logout, delete account, session sync) — no app rebuild
needed, since `@supabase/supabase-js` is pure JS.

---

## 1. Create a Supabase project (free)
1. Go to https://supabase.com → sign in → **New project**.
2. Pick a name + a strong DB password (save it) + a region near you.
3. After it provisions: **Project Settings → API** → copy:
   - **Project URL** (e.g. `https://abcd1234.supabase.co`)
   - **anon public** key (the long `eyJ...` one — safe to ship in the app)
   - **service_role** key (SECRET — used only by the Edge Function below, never in the app)

## 2. Twilio (the SMS provider for the OTP codes)
Phone OTP requires an SMS sender. Twilio's free trial works for a demo (you must
verify each recipient number in the trial, and messages have a trial prefix).
1. Create an account at https://www.twilio.com/try-twilio.
2. Get a **trial phone number** (Messaging-capable), or set up a **Messaging Service**.
3. From the Twilio Console copy: **Account SID**, **Auth Token**, and your
   **Messaging Service SID** (`MG...`) or the trial **From** number.

## 3. Turn on Phone auth in Supabase
Supabase Dashboard → **Authentication → Sign In / Providers → Phone**:
- Toggle **Enable Phone provider** ON.
- SMS provider: **Twilio**.
- Paste **Account SID**, **Auth Token**, and **Message Service SID** (or From number).
- Save. (Optional: Authentication → Rate limits, keep defaults.)

## 4. Create the database table + security rules
Supabase Dashboard → **SQL Editor** → New query → paste & **Run**:

```sql
create table if not exists public.sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  client_id text,                          -- the app's local session id (idempotent sync)
  started_at timestamptz not null,
  ended_at timestamptz,
  duration_ms bigint not null default 0,
  average_blink_rate double precision not null default 0,
  average_ear double precision not null default 0,
  max_perclos double precision not null default 0,
  risk_score int not null default 0,
  events jsonb not null default '[]'::jsonb,
  created_at timestamptz not null default now(),
  unique (user_id, client_id)
);

alter table public.sessions enable row level security;

create policy "own sessions select" on public.sessions
  for select using (auth.uid() = user_id);
create policy "own sessions insert" on public.sessions
  for insert with check (auth.uid() = user_id);
create policy "own sessions update" on public.sessions
  for update using (auth.uid() = user_id);
create policy "own sessions delete" on public.sessions
  for delete using (auth.uid() = user_id);
```

Row-Level Security means every user can only read/write **their own** rows. The
`on delete cascade` auto-removes a user's sessions when their account is deleted.

## 5. Deploy the "delete account" Edge Function
Deleting the auth account can't be done from the app (security) — it needs the
service-role key, which must stay server-side. Install the Supabase CLI
(https://supabase.com/docs/guides/cli), then:

```bash
supabase login
supabase link --project-ref <your-project-ref>
supabase functions new delete-account
# paste the code below into supabase/functions/delete-account/index.ts
supabase functions deploy delete-account
```

`supabase/functions/delete-account/index.ts`:
```ts
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2';

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok');
  const authHeader = req.headers.get('Authorization') ?? '';
  const url = Deno.env.get('SUPABASE_URL')!;
  const anon = Deno.env.get('SUPABASE_ANON_KEY')!;
  const service = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!;

  // Identify the caller from their JWT.
  const userClient = createClient(url, anon, {
    global: { headers: { Authorization: authHeader } },
  });
  const { data: { user }, error } = await userClient.auth.getUser();
  if (error || !user) return new Response('Unauthorized', { status: 401 });

  // Delete the user with the service role (cascade clears their sessions).
  const admin = createClient(url, service);
  const { error: delErr } = await admin.auth.admin.deleteUser(user.id);
  if (delErr) return new Response(delErr.message, { status: 500 });

  return new Response(JSON.stringify({ ok: true }), {
    headers: { 'Content-Type': 'application/json' },
  });
});
```
(`SUPABASE_URL`, `SUPABASE_ANON_KEY`, `SUPABASE_SERVICE_ROLE_KEY` are injected
automatically into deployed functions — no manual secrets needed.)

---

## 6. Send me these two values
- **Project URL**
- **anon public key**

I'll put them in the app config (the anon key is meant to be public; RLS protects
the data) and build:
- Supabase client with AsyncStorage session persistence (stays logged in).
- An **auth gate**: phone-number screen → OTP code screen.
- **Logout** + **Delete account** buttons in Settings.
- **Session sync**: local sessions pushed to your `sessions` table (local-first,
  works offline; syncs when online).
