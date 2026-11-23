import {createClient} from 'https://esm.sh/@supabase/supabase-js@2';

// DEMO-GRADE: there is no SMS/email verification, so anyone who knows a phone
// number can reset that account's password. Acceptable for a uni project only.

const cors = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
};

const json = (body: unknown, status = 200) =>
  new Response(JSON.stringify(body), {
    status,
    headers: {...cors, 'Content-Type': 'application/json'},
  });

Deno.serve(async req => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', {headers: cors});
  }
  try {
    const {phone, newPassword} = await req.json();
    const target = String(phone ?? '').replace(/\D/g, '');
    if (!target || !newPassword || String(newPassword).length < 6) {
      return json({error: 'Invalid phone or password'}, 400);
    }

    const admin = createClient(
      Deno.env.get('SUPABASE_URL')!,
      Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
    );

    // Find the user by phone (Supabase stores it without the leading "+").
    let user;
    for (let page = 1; page <= 20; page++) {
      const {data, error} = await admin.auth.admin.listUsers({
        page,
        perPage: 1000,
      });
      if (error) {
        return json({error: error.message}, 500);
      }
      user = data.users.find(u => (u.phone ?? '') === target);
      if (user || data.users.length < 1000) {
        break;
      }
    }
    if (!user) {
      return json({error: 'No account found for that number'}, 404);
    }

    const {error} = await admin.auth.admin.updateUserById(user.id, {
      password: String(newPassword),
    });
    if (error) {
      return json({error: error.message}, 500);
    }
    return json({ok: true});
  } catch (e) {
    return json({error: String(e)}, 500);
  }
});
