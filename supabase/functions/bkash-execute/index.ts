import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const BKASH_BASE   = Deno.env.get('BKASH_BASE_URL') ?? 'https://tokenized.pay.bka.sh/v1.2.0-beta'
const APP_KEY      = Deno.env.get('BKASH_APP_KEY')!
const APP_SECRET   = Deno.env.get('BKASH_APP_SECRET')!
const USERNAME     = Deno.env.get('BKASH_USERNAME')!
const PASSWORD     = Deno.env.get('BKASH_PASSWORD')!
const SUPABASE_URL = Deno.env.get('SUPABASE_URL')!
const APP_URL      = Deno.env.get('APP_URL')!   // e.g. https://roommatelagbe.netlify.app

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

function redirectTo(path: string) {
  return new Response(null, { status: 302, headers: { Location: `${APP_URL}${path}` } })
}

Deno.serve(async (req) => {
  // bKash redirects the user's browser here after payment
  const url       = new URL(req.url)
  const paymentID = url.searchParams.get('paymentID')
  const status    = url.searchParams.get('status')

  if (!paymentID || status !== 'success') {
    return redirectTo('?payment=failed')
  }

  const db = createClient(SUPABASE_URL, Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!)

  // Look up the pending transaction by paymentID (stored as reference)
  const { data: txn, error: txnErr } = await db
    .from('token_transactions')
    .select('id, user_id, amount, status')
    .eq('reference', paymentID)
    .single()

  if (txnErr || !txn) return redirectTo('?payment=failed')

  // Guard: already processed (handles browser back/refresh)
  if (txn.status !== 'payment_initiated') {
    return redirectTo(`?payment=already_done&tokens=${txn.amount}`)
  }

  // Mark as processing immediately to prevent race condition double-execution
  await db.from('token_transactions')
    .update({ status: 'processing' })
    .eq('reference', paymentID)
    .eq('status', 'payment_initiated')  // only update if still initiated

  // Execute the bKash payment (server-to-server)
  let trxID: string | null = null
  try {
    const idToken = await getBkashToken()
    const execRes = await fetch(`${BKASH_BASE}/tokenized/checkout/execute`, {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        Authorization: `Bearer ${idToken}`,
        'X-APP-Key': APP_KEY,
      },
      body: JSON.stringify({ paymentID }),
    })
    const exec = await execRes.json()

    if (exec.statusCode !== '0000') {
      await db.from('token_transactions')
        .update({ status: 'failed' })
        .eq('reference', paymentID)
      return redirectTo('?payment=failed')
    }
    trxID = exec.trxID ?? paymentID
  } catch (_) {
    await db.from('token_transactions')
      .update({ status: 'failed' })
      .eq('reference', paymentID)
    return redirectTo('?payment=failed')
  }

  // Credit tokens to user — fetch current balance first
  const { data: profile } = await db
    .from('profiles')
    .select('token_balance')
    .eq('id', txn.user_id)
    .single()

  const newBalance = (profile?.token_balance ?? 0) + txn.amount

  await Promise.all([
    db.from('profiles')
      .update({ token_balance: newBalance })
      .eq('id', txn.user_id),
    db.from('token_transactions')
      .update({ status: 'completed', reference: trxID })
      .eq('reference', paymentID),
  ])

  return redirectTo(`?payment=success&tokens=${txn.amount}&balance=${newBalance}`)
})
