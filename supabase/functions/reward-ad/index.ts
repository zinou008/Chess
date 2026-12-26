import { withSupabase } from 'npm:@supabase/server@1'

// TEST ONLY: rewards any signed-in user without proof that an ad was watched.
// The database still allows 5 rewards a day. Before publishing the app,
// replace this with AdMob server-side verification.
Deno.serve(
  withSupabase({ auth: 'user' }, async (_req, ctx) => {
    const { error } = await ctx.supabaseAdmin.rpc('grant_credits', {
      p_user: ctx.userClaims!.id,
      p_kind: 'ad',
      p_external_id: crypto.randomUUID(),
    })
    if (error) return Response.json({ error: error.message }, { status: 400 })
    return Response.json({ ok: true })
  }),
)
