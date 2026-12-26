// The page of the helicopter tours (door, laptop, reception), and the small panel for a tour.
// It only shows what the server sends and asks for changes.
const app = document.getElementById('app')
const hud = document.getElementById('hud')
const START = { tab: 'work', people: null, confirm: null, busy: false, fields: {} }
const S = { labels: {}, data: null, ...START }
const huds = {}

function h(tag, props, ...kids) {
  const el = document.createElement(tag)
  for (const [k, v] of Object.entries(props || {})) {
    if (v === undefined || v === null || v === false) continue
    if (k === 'class') el.className = v
    else if (k.startsWith('on')) el.addEventListener(k.slice(2), v)
    else if (k.includes('-')) el.setAttribute(k, v)
    else el[k] = v
  }
  for (const kid of kids.flat(Infinity)) if (kid !== null && kid !== undefined && kid !== false) el.append(kid)
  return el
}

const NS = 'http://www.w3.org/2000/svg'
const PATHS = { heli: 'M3 5h18M12 5v3M5 12c0-2 3-4 7-4c5 0 8 3 8 6v2H9c-2 0-4-2-4-4zM2 10l3 2M13 8v5h7M9 16v3M16 16v3M6 19h14', close: 'M6 6l12 12M18 6L6 18' }
function icon(name) {
  const svg = document.createElementNS(NS, 'svg')
  svg.setAttribute('viewBox', '0 0 24 24')
  svg.setAttribute('aria-hidden', 'true')
  const path = document.createElementNS(NS, 'path')
  path.setAttribute('d', PATHS[name])
  svg.append(path)
  return svg
}

const list = (x) => (Array.isArray(x) ? x : []) // an empty Lua table can arrive as an object
const t = (key, ...args) => args.reduce((text, a) => text.replace(/%[sd]/, () => a), S.labels[key] ?? key).replaceAll('%%', '%')
const money = (n) => '$' + Number(n || 0).toLocaleString('en-US')

async function post(name, data = {}) {
  try {
    const res = await fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(data) })
    return (await res.json()) || { ok: false, err: 'err_generic' }
  } catch {
    return { ok: false, err: 'err_generic' }
  }
}

function toast(text, good) {
  app.querySelector('.toast')?.remove()
  const el = h('div', { class: good ? 'toast good' : 'toast', role: 'alert' }, text)
  app.append(el)
  setTimeout(() => el.remove(), 4500)
}

// One request at a time; afterwards the page is read again. Returns the answer.
async function act(name, data) {
  if (S.busy) return
  S.busy = true
  S.confirm = null
  draw()
  const res = await post(name, data)
  if (!res.close) {
    const again = await post('page')
    if (again.ok) S.data = again
  }
  S.busy = false
  S.people = null
  if (res.ok) S.fields = {}
  draw()
  if (!res.ok || res.msg) toast(t(res.ok ? res.msg : res.err || 'err_generic', ...list(res.args)), res.ok)
  return res
}

const button = (cls, text, onclick, disabled) => h('button', { class: ('btn ' + cls).trim(), onclick, disabled: disabled || S.busy }, text)
// The first press asks, the second does it.
function sure(id, cls, text, question, go, disabled) {
  if (S.confirm === id) return button('stop', question, go, disabled)
  return button(cls, text, () => { S.confirm = id; draw() }, disabled)
}
function field(id, label) {
  return h('input', { class: 'field small', type: 'text', inputMode: 'numeric', maxLength: 9, value: S.fields[id] ?? '', placeholder: label, 'aria-label': label, 'data-field': id,
    oninput: (e) => { S.fields[id] = e.target.value; S.confirm = null } })
}
const number = (id) => { const n = Math.floor(Number(S.fields[id])); return Number.isFinite(n) && String(S.fields[id] ?? '').trim() !== '' ? n : -1 }

function bar(label, value, max, unit = String, hot = false) {
  const fill = h('i')
  fill.style.width = Math.max(0, Math.min(100, value / Math.max(1, max) * 100)) + '%'
  return h('div', {}, h('div', { class: 'fact' }, h('span', {}, label), h('b', {}, `${unit(value)} / ${unit(max)}`)), h('div', { class: hot ? 'bar hot' : 'bar' }, fill))
}
const card = (...kids) => h('div', { class: 'card' }, ...kids)
const heading = (title, small, ...right) => h('div', { class: 'top' }, h('div', { class: 'name' }, title, small ? h('small', {}, small) : null), ...right)

const NONE = (key) => h('p', { class: 'help' }, t(key))
const hours = (min) => (min >= 60 ? t('ui_hours', Math.floor(min / 60), min % 60) : t('ui_minutes', min))

/* running the company */
function saleCard(d) {
  return card(heading(t('company_name'), t('ui_sale_help'), h('div', { class: 'price' }, money(d.sale.price))),
    h('ol', { class: 'steps' }, ['ui_step1', 'ui_step2', 'ui_step3'].map((k) => h('li', {}, t(k)))),
    h('div', { class: 'acts' }, sure('buy', 'go', t('ui_buy'), t('ui_buy_sure', money(d.sale.price)), () => act('buy', { price: d.sale.price }), d.sale.blocked)),
    d.sale.blocked ? h('small', {}, t('err_job')) : null)
}

const percent = (n) => n + '%'
const litres = (n) => t('ui_litres', n)
const fact = (label, value) => h('div', { class: 'fact' }, h('span', {}, label), h('b', {}, value))

function tabWork(d) {
  const no = d.jobs >= d.jobsMax || d.fuel < d.litres || d.job
  return [card(heading(t('ui_tour'), t('ui_tour_help', d.tourists, d.places), d.job ? sure('cancel', '', t('ui_tour_cancel'), t('ui_sure'), () => act('tourCancel'))
    : button('go', t('ui_job_start'), () => act('work'), no)),
  fact(t('ui_jobs_now'), `${d.jobs} / ${d.jobsMax}`), d.fuel < d.litres ? h('small', { class: 'warn' }, t('err_fuel')) : null),
  h('h2', {}, t('ui_bookings')),
  list(d.bookings).length ? card(list(d.bookings).map((b) => h('div', { class: 'row' }, h('div', { class: 'name' }, b.name, h('small', {}, `${t('tour_' + b.tour)} · ${money(b.price)}`)),
    b.mine ? h('span', { class: 'chip' }, t('ui_yours')) : button('go', t('ui_fly'), () => act('work', { booking: b.id }), no)))) : NONE('ui_no_bookings'),
  card(bar(t('ui_name'), d.name, 100, percent), h('small', {}, t('ui_name_help', d.trade, money(d.price))))]
}

function tabFuel(d) {
  return [card(bar(t('ui_fuel'), d.fuel, d.room, litres, d.fuel < d.litres), h('small', {}, t('ui_fuel_help', d.litres)),
    d.ordered ? h('div', { class: 'facts' }, fact(t('ui_ordered'), `${litres(d.ordered)} · ${hours(d.orderLeft)}`)) : null, d.fuel < d.litres ? h('small', { class: 'warn' }, t('ui_empty')) : null),
  d.role === 'owner' ? card(heading(t('ui_order'), t('ui_order_help', d.order.count, hours(d.order.minutes)), sure('order', 'go', money(d.order.price), t('ui_buy_sure', money(d.order.price)), () => act('order', { price: d.order.price }), d.ordered > 0 || d.safe < d.order.price || d.fuel + d.order.count > d.room))) : null]
}

function tabMoney(d) {
  const row = (l) => h('div', { class: 'row' }, h('div', { class: 'name' }, t('log_' + l.kind), h('small', {}, [l.name, l.litres ? litres(l.litres) : '', new Date(l.created * 1000).toLocaleString()].filter(Boolean).join(' · '))),
    l.amount ? h('b', {}, money(l.amount)) : null)
  return [card(heading(t('ui_safe'), t('ui_safe_help'), h('div', { class: 'price' }, money(d.safe))),
    d.role === 'owner' ? h('div', { class: 'acts' }, field('amount', t('ui_amount')), button('go', t('ui_withdraw'), () => act('withdraw', { amount: number('amount') }), d.safe < 1), button('', t('ui_deposit'), () => act('deposit', { amount: number('amount') }))) : null),
  h('h2', {}, t('ui_history')), list(d.log).length ? card(list(d.log).map(row)) : NONE('ui_no_history')]
}

async function findPeople() {
  const res = await post('nearby')
  S.people = res.ok ? list(res.people) : []
  draw()
}
function tabManage(d) {
  const team = list(d.team)
  return [h('h2', {}, t('ui_upgrades')), list(d.upgrades).map((u) => card(heading(t('up_' + u.name), t('up_' + u.name + '_help', u.amount),
    u.price ? sure('up_' + u.name, '', money(u.price), t('ui_buy_sure', money(u.price)), () => act('upgrade', { name: u.name, price: u.price })) : h('span', { class: 'chip good' }, t('ui_have'))))),
  h('h2', {}, t('ui_team', team.length, d.maxTeam)),
  card(h('small', {}, t('ui_team_help')),
    team.map((p) => h('div', { class: 'person' }, h('span', {}, p.name), sure('fire_' + p.cid, '', t('ui_fire'), t('ui_sure'), () => act('fire', { cid: p.cid })))),
    S.people ? h('div', { class: 'people' }, S.people.length ? S.people.map((p) => h('div', { class: 'person' }, h('span', {}, p.name), button('go', t('ui_hire'), () => act('hire', { target: p.id })))) : h('small', {}, t('ui_nobody')))
      : team.length < d.maxTeam ? h('div', { class: 'acts' }, button('', t('ui_find'), findPeople)) : null),
  h('h2', {}, t('ui_sell')),
  card(heading(t('ui_sell'), t('ui_sell_help', d.sellBack), sure('sell', '', money(d.sale_price), t('ui_sell_sure'), () => act('sell', { price: d.sale_price }), d.jobs > 0)))]
}

/* the reception, for everybody */
function counterPage(d) {
  const mine = d.mine
  const top = [h('p', { class: 'help' }, t('ui_book_help', money(d.price))),
    mine ? card(heading(t('ui_your_booking'), `${t('tour_' + mine.tour)} · ${money(mine.price)}`, sure('bookCancel', '', t('ui_book_cancel'), t('ui_sure'), () => act('bookCancel'))),
      h('small', {}, t('ui_book_wait', mine.place, d.minutes))) : null,
    d.flying ? h('p', { class: 'help' }, t('ui_flying')) : null,
    !mine && !d.flying && d.pilots < 1 ? h('div', { class: 'notice' }, t('err_no_pilots')) : null]
  return [...top, ...list(d.tours).map((x, i) => card(heading(t('tour_' + x.key), list(x.places).map((p) => t('place_' + p)).join(' · '),
    button('go', t('ui_book'), () => act('book', { tour: i + 1, price: d.price }), mine || d.flying || d.pilots < 1))))]
}

const TABS = { work: tabWork, fuel: tabFuel, money: tabMoney, manage: tabManage }

function body(d) {
  if (d.mode === 'counter') return counterPage(d)
  if (d.sale) return saleCard(d)
  if (!d.role) return card(heading(t('company_name'), t('ui_open_help')))
  return (TABS[S.tab] || tabWork)(d)
}

function draw() {
  const d = S.data
  if (!d) return
  const close = t('ui_close')
  const scroll = app.querySelector('.view')?.scrollTop || 0
  const label = document.activeElement?.getAttribute?.('aria-label')
  const tabs = d.mode === 'company' && d.role ? Object.keys(TABS).filter((k) => k !== 'manage' || d.role === 'owner') : null
  const view = body(d)
  app.replaceChildren(
    h('div', { class: 'head' }, h('div', { class: 'logo' }, icon('heli')), h('h1', {}, t('company_name'), h('small', {}, d.owner ? t('ui_owned_by', d.owner) : d.mode === 'counter' ? t('ui_counter') : t('blip_sale'))), h('button', { class: 'x', title: close, 'aria-label': close, onclick: () => post('close') }, icon('close'))),
    tabs ? h('div', { class: 'tabs', role: 'tablist' }, tabs.map((k) => h('button', { class: 'btn', role: 'tab', 'aria-selected': String(S.tab === k), onclick: () => { S.tab = k; S.confirm = null; draw(); app.querySelector('.view').scrollTop = 0 } }, t('tab_' + k)))) : '',
    h('div', { class: 'view' }, ...[view].flat(Infinity).filter(Boolean)))
  app.querySelector('.view').scrollTop = scroll
  if (label) [...app.querySelectorAll('[aria-label]')].find((el) => el.getAttribute('aria-label') === label)?.focus()
}

function drawHud() {
  hud.replaceChildren(...Object.values(huds).map((d) => h('div', { class: 'box' }, h('b', {}, d.title), h('small', {}, d.text), d.count ? h('div', { class: 'fact' }, d.count) : null,
    d.list ? h('ol', { class: 'orders' }, list(d.list).map((c) => h('li', { class: c.done ? 'done' : '' }, h('b', {}, c.n), h('span', {}, c.text)))) : null)))
}

window.addEventListener('message', ({ data }) => {
  if (data.action === 'close') app.hidden = true
  if (data.action === 'open') {
    Object.assign(S, START, { labels: data.labels, data: data.data, fields: {} })
    app.hidden = false
    draw()
    app.querySelector('.view').scrollTop = 0
  }
  if (data.action === 'hud') {
    if (data.data) huds[data.id] = data.data
    else delete huds[data.id]
    drawHud()
  }
})
window.addEventListener('keydown', (e) => { if (e.key === 'Escape' && !app.hidden) post('close') })
