/* CFSB · synchronisation Supabase
   L'appli garde son état S en mémoire ; ce fichier le charge depuis la base,
   envoie chaque modification et reçoit en direct celles des autres membres. */
(function () {
  const cfg = window.CFSB_CONFIG || {};
  if (!cfg.url || !cfg.key || !window.supabase) return;
  const sb = window.supabase.createClient(cfg.url, cfg.key, {
    auth: { persistSession: true, autoRefreshToken: true, detectSessionInUrl: true, storageKey: 'cfsb-auth' }
  });

  // Collections synchronisées : type, et à qui appartient chaque élément
  const ARR = {
    members: d => d.id, scores: d => d.uid, seeks: d => d.uid, logs: d => d.uid, inj: d => d.uid,
    notifs: d => (d.by && d.by !== 'auto' ? d.by : null), sems: d => d.uid, inbody: d => d.uid, chal: d => d.uid, avap: d => d.uid, cnote: d => d.uid, events: null, partners: null
  };
  const MAP = { wods: null, prs: k => k, bw: k => k };
  const CFG = ['links', 'aotm', 'pvVid', 'tpls', 'dmp', 'dmaPub', 'tvx', 'tvVid', 'tvPromo', 'tvEvOff', 'preq', 'pfDone', 'ocp', 'owp', 'sks'];
  // Collections gérées par l'appli (les autres, comme push / errs / mail, ne passent jamais par la synchro)
  const KNOWN = c => ARR[c] !== undefined || MAP[c] !== undefined || c === 'cfg';
  const PROT = { scores: ['com', 'bumps', 'clk'], seeks: ['asks'] };
  // Champs-listes fusionnés à l'enregistrement (jamais écrasés par un appareil pas à jour)
  const MERGE = { chal: ['photos', 'plans', 'notes', 'rdv', 'mes', 'fb'] };
  const idOf = x => (x && typeof x === 'object' && x.id) ? 'i:' + x.id : 'v:' + J(x);
  function mergeDoc(base, local, server, fields) {
    const out = { ...local };
    fields.forEach(f => {
      const B = new Map((base[f] || []).map(x => [idOf(x), x])), L = new Map((local[f] || []).map(x => [idOf(x), x])), S2 = new Map((server[f] || []).map(x => [idOf(x), x]));
      const res = new Map();
      L.forEach((v, k) => { if (!(B.has(k) && !S2.has(k))) res.set(k, v); });          // supprimé ailleurs → on respecte
      S2.forEach((v, k) => { if (!res.has(k) && !(B.has(k) && !L.has(k))) res.set(k, v); }); // ajouté ailleurs → on garde
      let arr = [...res.values()];
      if (f === 'rdv') arr = arr.filter(x => typeof x === 'string').sort();
      if (arr.length || local[f] || server[f]) out[f] = arr;
    });
    return out;
  }
  const STAFF_COLS = ['wods', 'events', 'partners', 'cfg'];

  const CL = {
    sb, loading: true, user: null, snap: new Map(), timer: null, busy: false, again: false, ready: false,
    joinErr: null
  };
  window.CL = CL;

  const J = x => JSON.stringify(x === undefined ? null : x);
  const key = (c, i) => c + '\u0001' + i;
  const clone = x => (x == null ? x : JSON.parse(JSON.stringify(x)));
  const strip = (col, d) => {
    if (!d || typeof d !== 'object') return d;
    if (col === 'members') { const o = { ...d }; delete o.email; return o; }
    return d;
  };
  const uid = () => (CL.user ? CL.user.id : null);
  const me = () => (CFSB.S.members || []).find(m => m.id === uid());
  const role = () => (me() || {}).role || 'athlete';
  const isStaff = () => ['coach', 'admin'].includes(role());

  // État S -> liste de documents
  function build() {
    const out = new Map();
    const put = (col, id, owner, data) => { if (id == null || id === '') return; out.set(key(col, String(id)), { col, id: String(id), owner, data: strip(col, data) }); };
    for (const [col, own] of Object.entries(ARR)) {
      (CFSB.S[col] || []).forEach(d => { if (d && d.id != null && !d._lite) put(col, d.id, own ? (own(d) || uid()) : null, d); });
    }
    for (const [col, own] of Object.entries(MAP)) {
      Object.entries(CFSB.S[col] || {}).forEach(([k, d]) => put(col, k, own ? own(k) : null, d));
    }
    CFG.forEach(k => { if (CFSB.S[k] !== undefined) put('cfg', k, null, { v: CFSB.S[k] }); });
    return out;
  }

  // Ai-je le droit d'écrire ce document ?
  function canWrite(doc) {
    if (doc.col === 'members') return doc.id === uid() || role() === 'admin';
    if (STAFF_COLS.includes(doc.col)) return isStaff();
    return doc.owner === uid() || isStaff();
  }

  // Compte de démonstration des vérificateurs Apple/Google : invisible pour tout le monde sauf lui-même
  const HID = new Set();
  let BOSS = false;
  const bossData = d => { const n = ((d && d.prenom || '') + ' ' + (d && d.nom || '')).normalize('NFD').replace(/[\u0300-\u036f]/g, '').toLowerCase(); return !!d && d.role === 'admin' && /timote/.test(n) && /guillouet/.test(n); };
  function hidden(col, id, data) {
    if (col === 'members' && data && data.prenom === 'Démo' && data.nom === 'App Review' && String(id) !== String(uid())) { HID.add(String(id)); return true; }
    // Clients FIT4LEAD (coaching en ligne) : visibles par Timoté seul (25/12/2026)
    if (col === 'members' && data && data.oc && String(id) !== String(uid()) && !BOSS) { HID.add(String(id)); return true; }
    // Owners FIT4LEAD (formation) : jamais parmi les membres ; Timoté les voit à part dans S.owMem (27/12/2026)
    if (col === 'members' && data && data.ow && String(id) !== String(uid())) { HID.add(String(id)); if (BOSS) { (CFSB.S.owMem = CFSB.S.owMem || {})[String(id)] = data; } return true; }
    if (!HID.size || !data || !ARR[col] || col === 'members') return false;
    try { return HID.has(String(ARR[col](data))); } catch (e) { return false; }
  }

  // Document reçu -> état S
  function apply(col, id, data, del) {
    if (ARR[col] !== undefined) {
      const A = CFSB.S[col] = CFSB.S[col] || [];
      const i = A.findIndex(x => String(x.id) === id);
      if (del) { if (i >= 0) A.splice(i, 1); }
      else if (i >= 0) A[i] = data; else A.push(data);
    } else if (MAP[col] !== undefined) {
      CFSB.S[col] = CFSB.S[col] || {};
      if (del) delete CFSB.S[col][id]; else CFSB.S[col][id] = data;
    } else if (col === 'cfg' && CFG.includes(id)) {
      if (del) delete CFSB.S[id]; else CFSB.S[id] = data ? data.v : null;
    }
  }

  // Chargement : tout son propre historique + les scores et carnets de la box des LAZY_DAYS derniers jours.
  // Au-delà : à la demande (CL.loadDay, CL.loadUser). Coachs : tous les scores + jours d'activité compacts.
  const LAZY_DAYS = 60;
  const cutoff = () => { const d = new Date(Date.now() - LAZY_DAYS * 864e5); return d.toISOString().slice(0, 10); };
  CL.cutoff = cutoff;
  CL.full = new Set(); CL.days = new Set();
  async function fetchAll(q) {
    const rows = []; let from = 0;
    for (;;) {
      const { data, error } = await q().order('col').order('id').range(from, from + 999);
      if (error) throw error;
      rows.push(...data);
      if (data.length < 1000) break;
      from += 1000;
    }
    return rows;
  }
  async function loadAll() {
    let rows, ghosts = [], sghosts = [];
    const lazy = cfg.lazy !== false;
    if (!lazy) rows = await fetchAll(() => sb.from('docs').select('col,id,data'));
    else {
      const me0 = uid(), co = cutoff();
      const base = await fetchAll(() => sb.from('docs').select('col,id,data').not('col', 'in', '(scores,logs)'));
      const meDoc = base.find(r => r.col === 'members' && r.id === me0), staff = meDoc && ['coach', 'admin'].includes((meDoc.data || {}).role);
      const sc = await fetchAll(() => sb.from('docs').select('col,id,data').eq('col', 'scores').or(`owner.eq.${me0},data->>date.gte.${co}`));
      const lg = await fetchAll(() => sb.from('docs').select('col,id,data').eq('col', 'logs').or(`owner.eq.${me0},data->>date.gte.${co}`));
      rows = base.concat(sc, lg);
      if (staff) {
        try { const { data, error } = await sb.rpc('log_days', { p_before: co }); if (!error && Array.isArray(data)) ghosts = data; } catch (e) { console.warn('log_days', e); }
      }
      try { const { data, error } = await sb.rpc('score_days', { p_before: co }); if (!error && Array.isArray(data)) sghosts = data; } catch (e) { console.warn('score_days', e); }
    }
    Object.keys(ARR).forEach(c => { CFSB.S[c] = []; });
    Object.keys(MAP).forEach(c => { CFSB.S[c] = {}; }); CFSB.S.owMem = {};
    CL.snap.clear(); CL.full = new Set([uid()]); CL.days = new Set();
    { const me = rows.find(r => r.col === 'members' && String(r.id) === String(uid())); BOSS = !!(me && bossData(me.data)); }
    rows.forEach(r => { if (r.col === 'members') hidden(r.col, r.id, r.data); });   // repère d'abord le compte démo
    rows.forEach(r => { if (!KNOWN(r.col) || hidden(r.col, r.id, r.data)) return; apply(r.col, r.id, r.data, false); CL.snap.set(key(r.col, r.id), J(r.data)); });
    // Jours d'activité anciens (coachs) : entrées fantômes, jamais renvoyées à la base
    // Scores anciens des autres membres : format compact (stats justes), détail chargé à la demande
    sghosts.forEach(([id, u, d, w, v, dv, sx, nb, ca]) => { if (!id || !u || HID.has(String(u))) return; const k = key('scores', String(id)); if (CL.snap.has(k)) return;
      const o = { id: String(id), uid: u, date: d, val: v, div: dv || 'rx', sex: sx || 'H', note: '', bumps: Array(+nb || 0).fill(0), com: (ca || []).map(at => ({ at: at || null })), _lite: 1 };
      if (w && +w) o.w = w; CFSB.S.scores.push(o); });
    ghosts.forEach(([u, d, i]) => { if (!u || !d || HID.has(String(u))) return; CFSB.S.logs.push({ id: 'gh:' + u + ':' + d + ':' + i, uid: u, date: d, imp: i || undefined, type: '', title: '', _lite: 1 }); });
    CFSB.S.events = CFSB.S.events || []; CFSB.S.partners = CFSB.S.partners || [];
  }

  // Historique complet d'un membre (profil, carnet côté coach, suivi nutrition)
  CL.loadUser = async u => {
    u = String(u || ''); if (!u || CL.full.has(u) || cfg.lazy === false) return 0;
    CL.full.add(u);
    try {
      const rows = await fetchAll(() => sb.from('docs').select('col,id,data').in('col', ['scores', 'logs']).eq('owner', u));
      CFSB.S.logs = (CFSB.S.logs || []).filter(l => !(l._lite && String(l.uid) === u));
      let n = 0;
      rows.forEach(r => { if (hidden(r.col, r.id, r.data)) return; const k = key(r.col, r.id); if (CL.snap.has(k)) return; apply(r.col, r.id, r.data, false); CL.snap.set(k, J(r.data)); n++; });
      return n || 1;
    } catch (e) { CL.full.delete(u); console.warn('loadUser', e); return 0; }
  };
  // Classement d'une date ancienne
  CL.loadDay = async d => {
    if (!d || cfg.lazy === false || d >= cutoff() || CL.days.has(d)) return 0;
    CL.days.add(d);
    try {
      const rows = await fetchAll(() => sb.from('docs').select('col,id,data').eq('col', 'scores').eq('data->>date', d));
      let n = 0;
      rows.forEach(r => { if (hidden(r.col, r.id, r.data)) return; const k = key(r.col, r.id); if (CL.snap.has(k)) return; apply(r.col, r.id, r.data, false); CL.snap.set(k, J(r.data)); n++; });
      if (n) rerender();
      return n;
    } catch (e) { CL.days.delete(d); console.warn('loadDay', e); return 0; }
  };

  function rerender() {
    const a = document.activeElement;
    const typing = a && /^(INPUT|TEXTAREA|SELECT)$/.test(a.tagName) && a.type !== 'checkbox' && a.type !== 'radio';
    const busy = document.getElementById('mrun') || document.getElementById('trun');   // séance de mobilité ou chrono en cours
    if (typing || busy || CFSB.scoreOpen) { CL.pending = true; return; }
    CL.pending = false;
    try { render(); } catch (e) { console.error(e); }
  }
  document.addEventListener('focusout', () => setTimeout(() => { if (CL.pending) rerender(); }, 250));

  // Au retour dans l'appli (téléphone déverrouillé, appli rouverte) : la connexion temps réel a pu être coupée,
  // on récupère tout ce qui a changé entre-temps (commentaires, scores, WOD…)
  let hiddenAt = 0, syncAt = new Date().toISOString();
  async function catchUp() {
    if (!CL.ready || CL.busy) return;
    const since = syncAt; syncAt = new Date(Date.now() - 5000).toISOString();
    const { data, error } = await sb.from('docs').select('col,id,data').gt('updated_at', since).limit(2000);
    if (error || !data || !data.length) return;
    let ch = false;
    data.forEach(r => { if (!KNOWN(r.col) || hidden(r.col, r.id, r.data)) return; const k = key(r.col, r.id), j = J(r.data); if (CL.snap.get(k) === j) return; CL.snap.set(k, j); apply(r.col, r.id, clone(r.data), false); ch = true; });
    if (ch) rerender();
  }
  CL.catchUp = catchUp;
  document.addEventListener('visibilitychange', () => {
    if (document.visibilityState === 'hidden') { hiddenAt = Date.now(); return; }
    if (Date.now() - hiddenAt > 5000) catchUp().catch(e => console.warn('catchUp', e));
  });
  window.addEventListener('pageshow', e => { if (e.persisted) catchUp().catch(() => {}); });
  setInterval(() => { if (document.visibilityState === 'visible') catchUp().catch(() => {}); }, 60000);

  function listen() {
    sb.channel('docs-live').on('postgres_changes', { event: '*', schema: 'public', table: 'docs' }, p => {
      const row = p.eventType === 'DELETE' ? p.old : p.new;
      if (!row || !row.col || !KNOWN(row.col)) return;
      if (p.eventType !== 'DELETE' && hidden(row.col, row.id, row.data)) return;
      const k = key(row.col, row.id);
      if (p.eventType === 'DELETE') { CL.snap.delete(k); apply(row.col, row.id, null, true); }
      else {
        const j = J(row.data);
        if (CL.snap.get(k) === j) return;           // c'est mon propre envoi
        if (row.updated_by && row.updated_by === uid()) return;   // écho de ma propre modif (déjà à jour ici)
        CL.snap.set(k, j); apply(row.col, row.id, clone(row.data), false);
      }
      rerender();
    }).subscribe();
  }

  // Envoi des modifications locales
  CL.push = function () {
    if (!CL.ready) return;
    clearTimeout(CL.timer);
    CL.timer = setTimeout(flush, 350);
  };

  async function flush() {
    if (!CL.ready) return;
    if (CL.busy) { CL.again = true; return; }
    CL.busy = true;
    try {
      const cur = build(), ups = [], dels = [], patches = [];
      for (const [k, doc] of cur) {
        const was = CL.snap.get(k), now = J(doc.data);
        if (was === now) continue;
        const prot = PROT[doc.col];
        if (was && prot) {
          const old = JSON.parse(was) || {};
          prot.forEach(f => {
            const a = (old[f] || []).map(J), b = (doc.data[f] || []).map(J);
            const add = b.filter(x => !a.includes(x)).map(x => JSON.parse(x));
            const rem = a.filter(x => !b.includes(x)).map(x => JSON.parse(x));
            if (add.length || rem.length) patches.push({ doc, f, add, rem });
          });
          const o2 = { ...old }, n2 = { ...doc.data };
          prot.forEach(f => { delete o2[f]; delete n2[f]; });
          if (J(o2) !== J(n2) && canWrite(doc)) ups.push(doc);
          else if (!patches.some(p => p.doc === doc)) CL.snap.set(k, now);
          continue;
        }
        if (canWrite(doc)) ups.push(doc);
      }
      for (const k of CL.snap.keys()) {
        if (cur.has(k)) continue;
        const [col, id] = k.split('\u0001');
        if (!KNOWN(col)) continue;
        if (col === 'members') continue;            // suppression de compte : fonction dédiée
        const fake = { col, id, owner: null };
        const old = JSON.parse(CL.snap.get(k)) || {};
        const own = ARR[col] ? ARR[col](old) : MAP[col] ? MAP[col](id) : null;
        fake.owner = own;
        if (canWrite(fake)) dels.push({ col, id, k });
      }
      let failed = false;
      for (const p of patches) {
        const { error } = await sb.rpc('doc_patch', { p_col: p.doc.col, p_id: p.doc.id, p_field: p.f, p_add: p.add, p_remove: p.rem });
        if (error) { failed = true; console.warn('patch', error); }
      }
      // Documents déjà en base : mise à jour ; nouveaux : insertion
      // (un upsert exigerait aussi le droit d'insérer, refusé par exemple pour un profil de membre)
      const news = ups.filter(d => !CL.snap.has(key(d.col, d.id)));
      const olds = ups.filter(d => CL.snap.has(key(d.col, d.id)));
      for (let i = 0; i < news.length; i += 200) {
        const chunk = news.slice(i, i + 200);
        const { error } = await sb.from('docs').insert(chunk.map(d => ({ col: d.col, id: d.id, owner: d.owner, data: d.data })));
        if (error && chunk.every(d => d.col === 'sems')) { console.warn('sems', error); toast('Enregistrement du semainier pas encore activé : envoie-le en PDF'); chunk.forEach(d => CL.snap.set(key(d.col, d.id), J(d.data))); }
        else if (error) { failed = true; console.warn('insert', error); }
        else chunk.forEach(d => CL.snap.set(key(d.col, d.id), J(d.data)));
      }
      let merged = false;
      for (const d of olds) {
        if (MERGE[d.col]) {
          // Fusion à 3 voies : on ne perd jamais un élément ajouté depuis un autre appareil
          try {
            const { data: row } = await sb.from('docs').select('data').eq('col', d.col).eq('id', d.id).maybeSingle();
            if (row && row.data) {
              const base = JSON.parse(CL.snap.get(key(d.col, d.id)) || 'null') || {};
              const m = mergeDoc(base, d.data, row.data, MERGE[d.col]);
              if (J(m) !== J(d.data)) { d.data = m; apply(d.col, d.id, m, false); merged = true; }
            }
          } catch (e) { console.warn('merge', e); }
        }
        const { error, count } = await sb.from('docs').update({ data: d.data }, { count: 'exact' }).eq('col', d.col).eq('id', d.id);
        if (error) { failed = true; console.warn('update', error); }
        else CL.snap.set(key(d.col, d.id), J(d.data));
      }
      for (const d of dels) {
        const { error } = await sb.from('docs').delete().eq('col', d.col).eq('id', d.id);
        if (error) { failed = true; console.warn('delete', error); } else CL.snap.delete(d.k);
      }
      if (merged) rerender();
      if (patches.length) await refreshDocs(patches.map(p => p.doc));
      if (failed) { toast('Synchro incomplète, on recharge les données'); await loadAll(); rerender(); }
    } catch (e) {
      console.warn(e);
      toast('Connexion perdue : tes modifs partiront dès le retour du réseau');
    } finally {
      CL.busy = false;
      if (CL.again) { CL.again = false; flush(); }
    }
  }

  async function refreshDocs(docs) {
    for (const d of docs) {
      const { data } = await sb.from('docs').select('data').eq('col', d.col).eq('id', d.id).maybeSingle();
      if (data) { CL.snap.set(key(d.col, d.id), J(data.data)); apply(d.col, d.id, data.data, false); }
    }
    rerender();
  }
  window.addEventListener('online', () => CL.push());

  // ----- Connexion par code reçu par mail -----
  CL.checkCode = async code => { const { data, error } = await sb.rpc('check_box_code', { p_code: code }); return !error && data === true; };
  CL.sendCode = async (email, create) => {
    const { error } = await sb.auth.signInWithOtp({ email, options: { shouldCreateUser: !!create } });
    return error;
  };
  CL.verify = async (email, token) => {
    // le drapeau « déconnecté » doit être levé AVANT la vérification : Supabase annonce la nouvelle session pendant l'appel
    let was = null; try { was = localStorage.getItem(OUTK); localStorage.removeItem(OUTK); } catch (e) {}
    const { data, error } = await sb.auth.verifyOtp({ email, token, type: 'email' });
    const ok = !error && data && data.session;
    if (!ok && was) { try { localStorage.setItem(OUTK, was); } catch (e) {} }
    return error || (ok ? null : { message: 'no_session' });
  };
  const OUTK = 'cfsbOut';
  const hardOut = async () => {
    try { const { error } = await sb.auth.signOut(); if (error) await sb.auth.signOut({ scope: 'local' }); } catch (e) { try { await sb.auth.signOut({ scope: 'local' }); } catch (x) {} }
    try { Object.keys(localStorage).filter(k => k === 'cfsb-auth' || /^sb-.*-auth-token/.test(k)).forEach(k => localStorage.removeItem(k)); } catch (e) {}
  };
  CL.signOut = async () => { CL.ready = false; try { localStorage.setItem(OUTK, '1'); } catch (e) {} await hardOut(); CFSB.S.session = null; CL.user = null; render(); };
  // ---------- Compte de démonstration (vérificateurs des stores), visible seulement si review: true ----------
  CL.reviewLogin = async (email, password) => {
    let was = null; try { was = localStorage.getItem(OUTK); localStorage.removeItem(OUTK); } catch (e) {}
    const { error } = await sb.auth.signInWithPassword({ email, password });
    if (error && was) { try { localStorage.setItem(OUTK, was); } catch (e) {} }
    return error;
  };
  if (cfg.review) {
    const addReview = () => {
      const g = document.getElementById('gateF');
      if (!g || document.getElementById('revBox')) return;
      const d = document.createElement('details');
      d.id = 'revBox'; d.style.cssText = 'margin:14px 0 0;font-size:14px;color:#5a6079';
      d.innerHTML = '<summary style="cursor:pointer">Accès vérificateur (App Review)</summary><form id="revF" style="margin-top:10px"><label for="revE">E-mail</label><input id="revE" type="email" autocomplete="username" required><label for="revP">Mot de passe</label><input id="revP" type="password" autocomplete="current-password" required><button class="btn" style="margin-top:10px">Se connecter</button></form>';
      g.after(d);
      d.querySelector('#revF').addEventListener('submit', async ev => {
        ev.preventDefault(); ev.stopPropagation();
        try {
          const gc = document.getElementById('gc'), code = gc && gc.value.trim();
          if (code && !localStorage.getItem('cfsbJoin')) {
            const v = id => { const x = document.getElementById(id); return x ? x.value.trim() : ''; };
            localStorage.setItem('cfsbJoin', JSON.stringify({ code, profile: { prenom: v('gp') || 'Démo', nom: v('gn') || 'App Review', sexe: 'H', naiss: '1990-01-01', joined: new Date().toISOString().slice(0, 10), cguAt: new Date().toISOString() } }));
          }
        } catch (x) {}
        const er = await CL.reviewLogin(d.querySelector('#revE').value.trim().toLowerCase(), d.querySelector('#revP').value);
        if (er) { toast('Identifiants incorrects'); return; }
        location.reload();
      });
    };
    new MutationObserver(addReview).observe(document.body, { childList: true, subtree: true });
  }

  CL.deleteMember = async id => {
    // Supprime aussi les bilans InBody et photos du challenge rangés dans le dossier du membre
    try {
      const { data: fl } = await sb.storage.from('inbody').list(String(id), { limit: 1000 });
      const paths = (fl || []).filter(f => f && f.name).map(f => id + '/' + f.name);
      if (paths.length) await sb.storage.from('inbody').remove(paths);
    } catch (e) { console.warn('suppression fichiers', e); }
    const { error } = await sb.rpc('delete_member', { p_uid: id });
    if (error) { toast('Suppression impossible : ' + error.message); return false; }
    if (id === uid()) { await sb.auth.signOut(); CL.user = null; CL.ready = false; }
    return true;
  };

  // ---------- Service worker (cache des images + notifications) ----------
  let swReg = null;
  if ('serviceWorker' in navigator) {
    navigator.serviceWorker.register('sw.js').then(r => { swReg = r; CL.pushRefresh(); }).catch(e => console.warn('sw', e));
  }
  const b64 = s => { const p = '='.repeat((4 - s.length % 4) % 4), r = atob((s + p).replace(/-/g, '+').replace(/_/g, '/')); return Uint8Array.from([...r].map(ch => ch.charCodeAt(0))); };
  const subId = ep => { let h = 0; for (let i = 0; i < ep.length; i++) h = (h * 31 + ep.charCodeAt(i)) | 0; return 'p' + (h >>> 0).toString(36) + ep.length.toString(36); };
  const standalone = () => (window.matchMedia && matchMedia('(display-mode: standalone)').matches) || navigator.standalone === true;
  // ---------- Appli iPhone (Capacitor) : notifications natives Apple ----------
  const NP = () => { try { return window.Capacitor && Capacitor.isNativePlatform && Capacitor.isNativePlatform() && Capacitor.Plugins && Capacitor.Plugins.PushNotifications || null; } catch (e) { return null; } };
  let natTok = localStorage.getItem('cfsb-apns') || '', natWait = null;
  async function saveNat() {
    if (!natTok || !uid()) return;
    const ep = 'apns:' + natTok, id = subId(ep), data = { endpoint: ep, ua: 'ios-app', seen: new Date().toISOString().slice(0, 10) };
    const { error } = await sb.from('docs').insert({ col: 'push', id, owner: uid(), data });
    if (error) await sb.from('docs').update({ data }).eq('col', 'push').eq('id', id);
  }
  (function natInit() {
    const P = NP(); if (!P) return;
    P.addListener('registration', async t => { natTok = t.value; localStorage.setItem('cfsb-apns', natTok); try { await saveNat(); } catch (e) {} if (natWait) { natWait(true); natWait = null; } });
    P.addListener('registrationError', e => { console.warn('apns', e); if (natWait) { natWait(false); natWait = null; } });
    P.addListener('pushNotificationActionPerformed', a => {
      const u = a && a.notification && a.notification.data && a.notification.data.url;
      if (u) { try { const t = new URL(u, location.origin); if (t.origin === location.origin) location.href = t.href; } catch (e) {} }
    });
  })();
  const natRegister = () => new Promise(res => { const P = NP(); natWait = res; P.register().catch(() => res(false)); setTimeout(() => { if (natWait === res) { natWait = null; res(!!natTok); } }, 8000); });
  // État : 'unsupported' | 'install' (iPhone : ajouter à l'écran d'accueil d'abord) | 'denied' | 'on' | 'off'
  CL.pushState = async () => {
    if (NP()) {
      const p = (await NP().checkPermissions()).receive;
      return p === 'denied' ? 'denied' : p === 'granted' && natTok ? 'on' : 'off';
    }
    if (!('serviceWorker' in navigator) || !('PushManager' in window) || !('Notification' in window)) return /iphone|ipad/i.test(navigator.userAgent) && !standalone() ? 'install' : 'unsupported';
    if (Notification.permission === 'denied') return 'denied';
    const r = swReg || await navigator.serviceWorker.ready;
    const s = await r.pushManager.getSubscription();
    return s && Notification.permission === 'granted' ? 'on' : 'off';
  };
  async function saveSub(s) {
    if (!s || !uid()) return;
    const j = s.toJSON(), id = subId(j.endpoint), data = { endpoint: j.endpoint, keys: j.keys, ua: navigator.userAgent.slice(0, 120), seen: new Date().toISOString().slice(0, 10) };
    const { error } = await sb.from('docs').insert({ col: 'push', id, owner: uid(), data });
    if (error) await sb.from('docs').update({ data }).eq('col', 'push').eq('id', id);
  }
  CL.pushOn = async () => {
    if (NP()) {
      try {
        const p = (await NP().requestPermissions()).receive;
        if (p !== 'granted') { toast('Notifications refusées : tu peux les autoriser dans Réglages › CFSB › Notifications'); return false; }
        const ok = await natRegister();
        if (!ok) { toast('Activation impossible pour le moment'); return false; }
        localStorage.setItem('cfsb-push-seen', new Date().toISOString().slice(0, 10));
        toast('Notifications activées 🔔'); return true;
      } catch (e) { console.warn('push', e); toast('Activation impossible pour le moment'); return false; }
    }
    try {
      const st = await CL.pushState();
      if (st === 'install') { toast('Sur iPhone : ajoute d’abord l’appli à l’écran d’accueil (Partager › Sur l’écran d’accueil)'); return false; }
      if (st === 'unsupported') { toast('Ce téléphone ne gère pas les notifications de l’appli'); return false; }
      const p = await Notification.requestPermission();
      if (p !== 'granted') { toast('Notifications refusées : tu peux les autoriser dans les réglages du téléphone'); return false; }
      const r = swReg || await navigator.serviceWorker.ready;
      const s = await r.pushManager.getSubscription() || await r.pushManager.subscribe({ userVisibleOnly: true, applicationServerKey: b64(cfg.vapid) });
      await saveSub(s); localStorage.setItem('cfsb-push-seen', new Date().toISOString().slice(0, 10));
      toast('Notifications activées 🔔'); return true;
    } catch (e) { console.warn('push', e); toast('Activation impossible pour le moment'); return false; }
  };
  // ---------- À l'ouverture : proposer d'activer les notifications à ceux qui ne l'ont pas fait ----------
  let askedThisVisit = false;
  CL.askPush = async () => {
    if (askedThisVisit || !uid() || document.getElementById('pushAsk')) return;
    const st = await CL.pushState().catch(() => 'unsupported');
    if (st !== 'off' && st !== 'install') return;
    const last = +localStorage.getItem('cfsb-push-ask') || 0, wait = (st === 'install' ? 7 : 30) * 864e5;
    if (Date.now() - last < wait) return;
    askedThisVisit = true;
    const w = document.createElement('div'); w.id = 'pushAsk';
    w.style.cssText = 'position:fixed;inset:0;z-index:200;background:rgba(7,10,53,.55);display:flex;align-items:flex-end;justify-content:center;padding:16px;padding-bottom:max(16px,env(safe-area-inset-bottom))';
    const inst = st === 'install'; const oc = (() => { try { return typeof ocClient === 'function' && ocClient(); } catch (e) { return false; } })();
    w.innerHTML = '<div role="dialog" aria-modal="true" aria-labelledby="paT" style="background:var(--card,#fff);color:var(--ink,#10132e);border-radius:22px;max-width:440px;width:100%;padding:22px 20px 18px;box-shadow:0 20px 50px rgba(0,0,0,.35);text-align:center">'
      + '<div style="font-size:40px;line-height:1" aria-hidden="true">🔔</div>'
      + '<h2 id="paT" style="margin:10px 0 6px;font-size:22px">' + (inst ? (oc ? 'Reçois les rappels de ton coaching' : 'Reçois les notifications de la box') : 'Activer les notifications ?') + '</h2>'
      + '<p style="margin:0 0 16px;font-size:15px;color:var(--mute,#5a6079)">' + (inst
        ? 'Sur iPhone, ajoute d’abord l’appli à ton écran d’accueil : touche le bouton Partager de Safari, puis « Sur l’écran d’accueil ». Ouvre ensuite l’appli depuis son icône.'
        : (oc ? 'Sois prévenu quand ta nouvelle semaine s’ouvre, les jours de séance et quand Timoté commente. Rien d’autre, promis.' : 'Sois prévenu quand quelqu’un commente ton score et quand la box annonce un événement. Rien d’autre, promis.')) + '</p>'
      + (inst ? '' : '<button type="button" class="btn" id="paYes" style="width:100%;margin:0">Oui, activer</button>')
      + '<button type="button" class="ghost" id="paNo" style="width:100%;margin-top:8px">' + (inst ? 'J’ai compris' : 'Non merci') + '</button></div>';
    document.body.appendChild(w);
    const close = () => { w.remove(); };
    w.querySelector('#paNo').onclick = () => { localStorage.setItem('cfsb-push-ask', String(Date.now())); close(); };
    const y = w.querySelector('#paYes');
    if (y) y.onclick = async () => { y.disabled = true; const ok = await CL.pushOn(); if (!ok) localStorage.setItem('cfsb-push-ask', String(Date.now())); close(); try { pushSt = null; } catch (e) {} render(); };
  };
  CL.pushOff = async () => {
    if (NP()) {
      try {
        if (natTok) await sb.from('docs').delete().eq('col', 'push').eq('id', subId('apns:' + natTok));
        await NP().unregister(); natTok = ''; localStorage.removeItem('cfsb-apns');
        toast('Notifications désactivées');
      } catch (e) { console.warn(e); }
      return;
    }
    try {
      const r = swReg || await navigator.serviceWorker.ready, s = await r.pushManager.getSubscription();
      if (s) { const id = subId(s.endpoint); await s.unsubscribe(); await sb.from('docs').delete().eq('col', 'push').eq('id', id); }
      toast('Notifications désactivées');
    } catch (e) { console.warn(e); }
  };
  // Une fois par jour : on confirme que l'abonnement est toujours actif
  CL.pushRefresh = async () => {
    if (NP()) {
      try {
        if (!uid()) return;
        const today = new Date().toISOString().slice(0, 10);
        if (localStorage.getItem('cfsb-push-seen') === today) return;
        if ((await NP().checkPermissions()).receive !== 'granted') return;
        if (await natRegister()) localStorage.setItem('cfsb-push-seen', today);
      } catch (e) {}
      return;
    }
    try {
      if (!uid() || !swReg || !('PushManager' in window) || Notification.permission !== 'granted') return;
      const today = new Date().toISOString().slice(0, 10);
      if (localStorage.getItem('cfsb-push-seen') === today) return;
      const s = await swReg.pushManager.getSubscription();
      if (s) { await saveSub(s); localStorage.setItem('cfsb-push-seen', today); }
    } catch (e) {}
  };

  // ---------- Suivi des bugs : les erreurs remontent aux coachs ----------
  const errQ = [], errSeen = new Set(); let errN = 0;
  function logErr(msg, stack) {
    msg = String(msg || '').slice(0, 300);
    if (!msg || errSeen.has(msg) || errN >= 8 || /ResizeObserver|Script error|extension:\/\//i.test(msg)) return;
    errSeen.add(msg); errN++;
    errQ.push({ msg, stack: String(stack || '').slice(0, 1500), view: (CFSB.S && CFSB.S.tab) || '', url: location.pathname + location.search, ua: navigator.userAgent.slice(0, 160), ver: document.querySelector('meta[name=cfsb-ver]') ? document.querySelector('meta[name=cfsb-ver]').content : '', at: new Date().toISOString() });
    flushErr();
  }
  async function flushErr() {
    if (!uid() || !errQ.length) return;
    while (errQ.length) {
      const e = errQ.shift();
      try { await sb.from('docs').insert({ col: 'errs', id: 'e' + Date.now() + Math.random().toString(36).slice(2, 6), owner: uid(), data: e }); } catch (x) {}
    }
  }
  window.addEventListener('error', ev => logErr(ev.message || (ev.error && ev.error.message), ev.error && ev.error.stack));
  window.addEventListener('unhandledrejection', ev => { const r = ev.reason; logErr(r && r.message ? r.message : r, r && r.stack); });
  const _ce = console.error.bind(console);
  console.error = (...a) => { _ce(...a); const e = a.find(x => x instanceof Error); if (e) logErr(e.message, e.stack); };
  CL.errList = async () => {
    const { data, error } = await sb.from('docs').select('id,data,updated_at,owner').eq('col', 'errs').order('updated_at', { ascending: false }).limit(60);
    return error ? null : data;
  };
  CL.errClear = async () => { const { error } = await sb.from('docs').delete().eq('col', 'errs'); return !error; };

  // ---------- Sauvegardes (admin) ----------
  CL.backups = async () => { const { data, error } = await sb.rpc('admin_backups'); return error ? null : data; };
  CL.backupNow = async () => { const { error } = await sb.rpc('admin_backup_now'); return !error; };
  CL.backupGet = async id => { const { data, error } = await sb.rpc('admin_backup', { p_id: id }); return error ? null : data; };

  CL.teamScores = async (date, w, val, div, uids) => {
    const { data, error } = await sb.rpc('team_scores', { p_date: date, p_w: w, p_val: val, p_div: div, p_uids: uids });
    if (error) throw error; return data;
  };
  CL.teamUpdate = async (date, w, old, val, div, am) => {
    const { data, error } = await sb.rpc('team_update', { p_date: date, p_w: w, p_old: old, p_val: val, p_div: div, p_am: am || null });
    if (error) throw error; return data;
  };
  CL.sendMail = async m => {
    const id = 'm' + Date.now() + Math.random().toString(36).slice(2, 6);
    const { error } = await sb.from('docs').insert({ col: 'mail', id, owner: uid(), data: { ...m, at: new Date().toISOString() } });
    if (error) { console.warn('mail', error); toast('Envoi impossible pour le moment, réessaie plus tard'); return false; }
    return true;
  };
  CL.ibUpload = async (path, file) => {
    const { error } = await sb.storage.from('inbody').upload(path, file, { contentType: file.type || 'application/pdf', upsert: false });
    if (error) { console.warn('inbody', error); return null; }
    return path;
  };
  CL.ibOpen = async path => {
    const { data, error } = await sb.storage.from('inbody').createSignedUrl(path, 600);
    return error ? null : data.signedUrl;
  };
  CL.ibRemove = async path => { await sb.storage.from('inbody').remove([path]); };
  // Défi des 10 ans « Avant CFSB / Maintenant » : photos dans le compartiment privé 'avap' (lecture : membres)
  CL.avUp = async (path, blob) => {
    const { error } = await sb.storage.from('avap').upload(path, blob, { contentType: 'image/jpeg', upsert: true });
    if (error) { console.warn('avap', error); return null; }
    return path;
  };
  CL.avUrls = async paths => {
    const { data, error } = await sb.storage.from('avap').createSignedUrls(paths, 3600 * 6);
    if (error || !data) return null;
    const M = {}; data.forEach(x => { if (x.signedUrl) M[x.path] = x.signedUrl; }); return M;
  };
  CL.avRemove = async paths => { if (paths.length) await sb.storage.from('avap').remove(paths); };
  // Studio tournage (admin) : vidéos brutes des démos de mobilité dans le compartiment 'studio'
  CL.stUp = async (path, blob) => {
    const { error } = await sb.storage.from('studio').upload(path, blob, { contentType: blob.type || 'video/mp4', upsert: true });
    if (error) { console.warn('studio', error); return error.message || 'erreur'; }
    return null;
  };
  // Envoi avec progression (XMLHttpRequest) : onProg(0..1)
  CL.stUpP = async (path, file, onProg) => {
    const { data } = await sb.auth.getSession(); const tok = data && data.session && data.session.access_token;
    if (!tok) return 'non connecté';
    if (file.size > 20 * 1048576) return tusUp(path, file, onProg, tok);
    return new Promise(res => {
      const x = new XMLHttpRequest();
      x.open('POST', cfg.url.replace(/\/$/, '') + '/storage/v1/object/studio/' + path.split('/').map(encodeURIComponent).join('/'));
      x.setRequestHeader('Authorization', 'Bearer ' + tok); x.setRequestHeader('apikey', cfg.key);
      x.setRequestHeader('x-upsert', 'true'); x.setRequestHeader('Content-Type', file.type || 'video/mp4');
      x.upload.onprogress = e => { if (e.lengthComputable && onProg) onProg(e.loaded / e.total); };
      x.onload = () => { if (x.status >= 200 && x.status < 300) res(null); else { let m = 'erreur ' + x.status; try { const j = JSON.parse(x.responseText); m = j.message || j.error || m; } catch (e) {} res(m); } };
      x.onerror = () => res('connexion interrompue'); x.send(file);
    });
  };
  // Gros fichiers : envoi par morceaux de 6 Mo (protocole TUS de Supabase), reprend en cas de coupure (28/12)
  async function tusUp(path, file, onProg, tok) {
    const base = cfg.url.replace(/\/$/, '') + '/storage/v1/upload/resumable', CH = 6 * 1024 * 1024;
    const typ = /\.mov$/i.test(file.name) ? 'video/quicktime' : /\.webm$/i.test(file.name) ? 'video/webm' : 'video/mp4';
    const b64 = v => btoa(unescape(encodeURIComponent(v)));
    const H = { Authorization: 'Bearer ' + tok, apikey: cfg.key, 'Tus-Resumable': '1.0.0' };
    let r = await fetch(base, { method: 'POST', headers: Object.assign({}, H, { 'Upload-Length': String(file.size), 'x-upsert': path.startsWith('ecran/') ? 'false' : 'true',
      'Upload-Metadata': 'bucketName ' + b64('studio') + ',objectName ' + b64(path) + ',contentType ' + b64(typ) + ',cacheControl ' + b64('3600') }) });
    if (r.status !== 201) { let m = 'erreur ' + r.status; try { m = (await r.text()) || m; } catch (e) {} return m; }
    let loc = r.headers.get('Location'); if (!loc) return 'pas d’adresse d’envoi';
    if (loc.startsWith('/')) loc = cfg.url.replace(/\/$/, '') + loc;
    let off = 0, tries = 0;
    while (off < file.size) {
      const chunk = file.slice(off, Math.min(off + CH, file.size));
      try {
        r = await fetch(loc, { method: 'PATCH', headers: Object.assign({}, H, { 'Upload-Offset': String(off), 'Content-Type': 'application/offset+octet-stream' }), body: chunk });
        if (r.status === 204) { off = +r.headers.get('Upload-Offset') || off + chunk.size; tries = 0; if (onProg) onProg(off / file.size); continue; }
        if (r.status === 409) { const h = await fetch(loc, { method: 'HEAD', headers: H }); off = +h.headers.get('Upload-Offset') || off; continue; }
        let m = 'erreur ' + r.status; try { m = (await r.text()) || m; } catch (e) {} if (++tries > 3) return m;
      } catch (e) { if (++tries > 5) return 'connexion interrompue'; await new Promise(z => setTimeout(z, 1500 * tries)); try { const h = await fetch(loc, { method: 'HEAD', headers: H }); off = +h.headers.get('Upload-Offset') || off; } catch (_) {} }
    }
    return null;
  }
  CL.stDel = async path => { const { error } = await sb.storage.from('studio').remove([path]); if (error) { console.warn('stDel', error); return error.message || 'erreur'; } return null; };
  // Liste des prises : le listing complet du dossier raw peut expirer côté Supabase.
  // On pagine (100 par page, 3 essais), on garde une copie locale et, en secours, on lit mob/raws.json.
  const STK = 'cfsb-stu-done';
  CL.stCache = () => { try { return JSON.parse(localStorage.getItem(STK) || '[]'); } catch (e) { return []; } };
  CL.stCacheAdd = (arr) => { try { const c = new Set(CL.stCache()); arr.forEach(x => c.add(x)); localStorage.setItem(STK, JSON.stringify([...c])); } catch (e) {} };
  CL.stList = async () => {
    const out = [];
    let ok = true;
    // Voie rapide : fonction SQL st_dirs() (supabase/studio-prises.sql), moins d'une seconde.
    try {
      const { data, error } = await sb.rpc('st_dirs');
      if (!error && Array.isArray(data) && data.length) {
        data.forEach(x => out.push(typeof x === 'string' ? x : x.st_dirs));
        try { localStorage.setItem(STK, JSON.stringify(out)); } catch (e) {}
        return out;
      }
    } catch (e) {}
    for (let off = 0; off < 5000; off += 100) {
      let r = null;
      for (let k = 0; k < 3; k++) {
        r = await sb.storage.from('studio').list('raw', { limit: 100, offset: off, sortBy: { column: 'name', order: 'asc' } });
        if (!r.error) break;
      }
      if (!r || r.error || !r.data) { ok = false; break; }
      r.data.forEach(d => { if (!d.id) out.push(d.name); });
      if (r.data.length < 100) break;
    }
    if (!ok) {
      try {
        const j = await fetch(cfg.url + '/storage/v1/object/public/studio/mob/raws.json?t=' + Date.now(), { cache: 'no-store' }).then(r => r.json());
        Object.keys(j.raws || {}).forEach(x => out.push(x));
      } catch (e) {}
    }
    const all = [...new Set(out.concat(CL.stCache()))];
    if (ok) { try { localStorage.setItem(STK, JSON.stringify(out)); } catch (e) {} } else CL.stCacheAdd(out);
    return all.length ? all : null;
  };
  CL.stTakes = async (slug) => {
    const { data, error } = await sb.storage.from('studio').list('raw/' + slug, { limit: 50, sortBy: { column: 'created_at', order: 'desc' } });
    if (error || !data) return [];
    return data.filter(f => f.id).map(f => ({ path: 'raw/' + slug + '/' + f.name, at: f.created_at, size: (f.metadata || {}).size || 0, url: sb.storage.from('studio').getPublicUrl('raw/' + slug + '/' + f.name).data.publicUrl }));
  };
  CL.stChan = (onMsg) => {
    const ch = sb.channel('studio-' + uid(), { config: { broadcast: { self: false, ack: false } } });
    ch.on('broadcast', { event: 'm' }, p => { try { onMsg(p.payload || {}); } catch (e) { console.warn(e); } });
    ch.subscribe();
    return { send: m => ch.send({ type: 'broadcast', event: 'm', payload: m }), close: () => sb.removeChannel(ch) };
  };
  // Écran TV de la box : canal commun à tous les comptes coach (télécommande ↔ télé)
  CL.tvChan = (onMsg) => {
    const ch = sb.channel('cfsb-tv', { config: { broadcast: { self: false, ack: false } } });
    ch.on('broadcast', { event: 'm' }, p => { try { onMsg(p.payload || {}); } catch (e) { console.warn(e); } });
    ch.subscribe();
    return { send: m => ch.send({ type: 'broadcast', event: 'm', payload: m }), close: () => sb.removeChannel(ch) };
  };
  CL.getCode = async () => { const { data } = await sb.rpc('get_box_code'); return data || ''; };
  CL.setCode = async c => { const { error } = await sb.rpc('set_box_code', { p_code: c }); return error; };

  const LAST = 'cfsb-last';
  function touch() { try { localStorage.setItem(LAST, String(Date.now())); } catch (e) {} }
  document.addEventListener('visibilitychange', () => { if (!document.hidden && CL.user) touch(); });
  async function start(session) {
    try {
      const last = +localStorage.getItem(LAST) || 0;
      if (session && last && Date.now() - last > 30 * 864e5) { await sb.auth.signOut(); session = null; toast('Ça faisait longtemps ! Reconnecte-toi avec ton mail'); }
    } catch (e) {}
    if (session) touch();
    CL.user = session ? session.user : null;
    if (!CL.user) { CL.loading = false; CL.ready = false; CFSB.S.session = null; rerender(); return; }
    CL.loading = true; rerender();
    try {
      await loadAll();
      if (!CFSB.S.members.find(m => m.id === uid())) {
        let j = null; try { j = JSON.parse(localStorage.getItem('cfsbJoin') || 'null'); } catch (e) {}
        if (!j) { CL.loading = false; await sb.auth.signOut(); CL.user = null; CFSB.S.session = null; rerender(); toast('Aucun compte CFSB avec ce mail : choisis « Nouveau membre »'); return; }
        const { error } = await sb.rpc('join_box', { p_code: j.code, p_profile: j.profile });
        if (error) { CL.loading = false; await sb.auth.signOut(); CL.user = null; CFSB.S.session = null; rerender(); toast(error.message.includes('bad_code') ? 'Code de la box incorrect' : 'Inscription impossible, réessaie'); return; }
        localStorage.removeItem('cfsbJoin');
        await loadAll();
      }
      const m = me(); if (m && CL.user.email) m.email = CL.user.email;
      CFSB.S.session = uid();
      if (isStaff()) { try { CFSB.S.code = await CL.getCode(); rerender(); } catch (e) {} }
      // Athlète du mois de novembre (désigné début décembre) si aucun n'est encore publié
      if (role() === 'admin' && window.CFSB_SEED && !CFSB.S.aotm && !localStorage.getItem('cfsb-aotm-seed')) {
        CFSB.S.aotm = window.CFSB_SEED.aotm; localStorage.setItem('cfsb-aotm-seed', '1'); CL.ready = true; CL.push();
      }
      // Programmation du 7 au 13 décembre : un workout par score (retours de Pierre)
      if (role() === 'admin' && typeof window.wodFix2 === 'function' && !localStorage.getItem('cfsb-wfix2')) {
        localStorage.setItem('cfsb-wfix2', '1'); if (window.wodFix2()) { CL.ready = true; CL.push(); }
      }
      // Partenaire mis en pause (décembre 2026) : fiche de Louise Perpète désactivée
      if (role() === 'admin' && !localStorage.getItem('cfsb-pahid1')) {
        localStorage.setItem('cfsb-pahid1', '1');
        const lp = (CFSB.S.partners || []).find(x => /perp[eè]t+e/i.test(x.n || ''));
        if (lp && !lp.hid) { lp.hid = true; CL.ready = true; CL.push(); }
      }
      setTimeout(() => CL.askPush(), 2500);
      // Premier administrateur : on reprend le contenu de départ (événements, partenaires, WODs)
      const SD = window.CFSB_SEED;
      if (role() === 'admin' && SD && !CFSB.S.events.length && !CFSB.S.partners.length && !Object.keys(CFSB.S.wods).length) {
        CFSB.S.events = SD.events.map(e => ({ ...e }));
        CFSB.S.partners = SD.partners.map(x => ({ ...x }));
        CFSB.S.wods = SD.wods;
        CL.ready = true; CL.push();
      }
      CL.ready = true; CL.loading = false;
      if (!CL.live) { CL.live = true; listen(); }
      // Ouverture depuis une notification : ?d=AAAA-MM-JJ (WOD du jour) ou ?ev=id (événement)
      try {
        const q = new URLSearchParams(location.search);
        if (/^\d{4}-\d{2}-\d{2}$/.test(q.get('d') || '')) { CFSB.S.tab = 'lb'; CFSB.S.date = q.get('d'); }
        else if (q.get('ev')) { CFSB.S.tab = 'ev'; }
        if (q.get('d') || q.get('ev')) history.replaceState(null, '', location.pathname);
      } catch (e) {}
      flushErr(); CL.pushRefresh();
      rerender();
    } catch (e) {
      console.warn(e); CL.loading = false;
      toast('Impossible de joindre la box, vérifie ta connexion');
      rerender();
    }
  }

  let started = false;
  sb.auth.onAuthStateChange((ev, session) => {
    // Après une déconnexion volontaire, on n'accepte plus aucune ancienne session : il faut un nouveau code reçu par mail
    if (session && localStorage.getItem(OUTK) === '1') { setTimeout(() => { hardOut(); }, 0); if (!started) { started = true; setTimeout(() => start(null), 0); } return; }
    if (ev === 'TOKEN_REFRESHED') return;
    if (ev === 'SIGNED_IN' && started && CL.user && session && session.user.id === CL.user.id) return;
    started = true;
    setTimeout(() => start(session), 0);
  });
})();
