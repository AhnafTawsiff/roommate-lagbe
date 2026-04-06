import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const BKASH_BASE  = Deno.env.get('BKASH_BASE_URL') ?? 'https://tokenized.pay.bka.sh/v1.2.0-beta'
const APP_KEY     = Deno.env.get('BKASH_APP_KEY')!
const APP_SECRET  = Deno.env.get('BKASH_APP_SECRET')!
const USERNAME    = Deno.env.get('BKASH_USERNAME')!
const PASSWORD    = Deno.env.get('BKASH_PASSWORD')!
const SUPABASE_URL = Deno.env.get('SUPABASE_URL')!

const CORS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, content-type',
}

async function getBkashToken(): Promise<string> {
  const res = await fetch(`${BKASH_BASE}/tokenized/checkout/token/grant`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      username: USERNAME,
      password: PASSWORD,
    },
    body: JSON.stringify({ app_key: APP_KEY, app_secret: APP_SECRET }),
  })
  const data = await res.json()
  if (!data.id_token) throw new Error(`bKash token error: ${JSON.stringify(data)}`)
  return data.id_token
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response('ok', { headers: CORS })
  if (req.method !== 'POST') return new Response('Method not allowed', { status: 405 })

  // Verify Supabase auth
  const authHeader = req.headers.get('Authorization')
  if (!authHeader) return new Response('Unauthorized', { status: 401, headers: CORS })

  const userClient = createClient(SUPABASE_URL, Deno.env.get('SUPABASE_ANON_KEY')!, {
    global: { headers: { Authorization: authHeader } },
  })
  const { data: { user }, error: authErr } = await userClient.auth.getUser()
  if (authErr || !user) return new Response('Unauthorized', { status: 401, headers: CORS })

  const { tokens, priceTk, packLabel } = await req.json()
  if (!tokens || !priceTk) {
    return new Response(JSON.stringify({ error: 'tokens and priceTk are required' }),
      { status: 400, headers: { ...CORS, 'Content-Type': 'application/json' } })
  }

  // Callback goes to our execute function, then redirects back to the app
  const callbackURL = `${SUPABASE_URL}/functions/v1/bkash-execute`
  const invoiceNumber = `RL-${Date.now()}-${user.id.slice(0, 8)}`

  const idToken = await getBkashToken()

  const payRes = await fetch(`${BKASH_BASE}/tokenized/checkout/create`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${idToken}`,
      'X-APP-Key': APP_KEY,
    },
    body: JSON.stringify({
      mode: '0011',
      payerReference: user.id,
      callbackURL,
      amount: priceTk.toFixed(2),
      currency: 'BDT',
      intent: 'sale',
      merchantInvoiceNumber: invoiceNumber,
    }),
  })
  const payment = await payRes.json()

  if (payment.statusCode !== '0000') {
    return new Response(
      JSON.stringify({ error: payment.statusMessage ?? 'bKash payment creation failed' }),
      { status: 400, headers: { ...CORS, 'Content-Type': 'application/json' } },
    )
  }

  // Store pending transaction so execute function can look it up by paymentID
  const adminClient = createClient(SUPABASE_URL, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!)
  const { error: insertErr } = await adminClient.from('token_transactions').insert({
    user_id:   user.id,
    amount:    tokens,
    type:      'purchase',
    reference: payment.paymentID,
    price_tk:  priceTk,
    status:    'payment_initiated',
  })

  if (insertErr) {
    return new Response(JSON.stringify({ error: 'Failed to store pending payment' }),
      { status: 500, headers: { ...CORS, 'Content-Type': 'application/json' } })
  }

  return new Response(JSON.stringify({ bkashURL: payment.bkashURL }), {
    headers: { ...CORS, 'Content-Type': 'application/json' },
  })
})
