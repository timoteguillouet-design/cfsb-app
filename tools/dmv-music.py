# 12 musiques originales (une par mois) pour la vidéo du défi du mois, synthétisées : aucun droit d'auteur
import numpy as np, subprocess, sys
SR = 44100
DUR = 27.5
CUTS = [3.2, 8.2, 15.0, 21.8]          # changements de scène de la vidéo
HITS = [8.2 + 4.2, 15.0 + 4.2]          # révélation des 1res places

def env_exp(n, k): return np.exp(-np.arange(n) / (SR * k))
def lp(x, a):  # passe-bas simple 1 pôle
    y = np.empty_like(x); s = 0.0
    for i in range(len(x)): s += a * (x[i] - s); y[i] = s
    return y
def lp_fast(x, cutoff):
    from scipy.signal import butter, sosfilt
    return sosfilt(butter(2, min(cutoff, SR/2-100), 'lp', fs=SR, output='sos'), x)
def hp_fast(x, cutoff):
    from scipy.signal import butter, sosfilt
    return sosfilt(butter(4, cutoff, 'hp', fs=SR, output='sos'), x)
def saw(f, n, ph=0): t = np.arange(n) / SR; return 2 * ((f * t + ph) % 1) - 1
def sq(f, n): t = np.arange(n) / SR; return np.sign(np.sin(2 * np.pi * f * t))
def tri(f, n): return 2 * np.abs(saw(f, n)) - 1
def mtof(m): return 440 * 2 ** ((m - 69) / 12)

STY = [  # bpm, tonalité (midi), mode, progression (degrés), style, couleur
 dict(bpm=122, key=57, mode='min', prog=[0, 5, 3, 4], kit='house', lead='pluck'),   # janvier
 dict(bpm=128, key=60, mode='maj', prog=[0, 4, 5, 3], kit='house', lead='saw'),     # février
 dict(bpm=140, key=55, mode='min', prog=[0, 3, 5, 4], kit='trap', lead='bell'),     # mars
 dict(bpm=118, key=62, mode='maj', prog=[0, 5, 3, 4], kit='funk', lead='pluck'),    # avril
 dict(bpm=126, key=58, mode='min', prog=[0, 6, 5, 4], kit='house', lead='square'),  # mai
 dict(bpm=110, key=64, mode='maj', prog=[0, 3, 4, 4], kit='funk', lead='bell'),     # juin
 dict(bpm=124, key=53, mode='min', prog=[0, 5, 6, 4], kit='house', lead='saw'),     # juillet
 dict(bpm=145, key=59, mode='min', prog=[0, 0, 5, 4], kit='trap', lead='square'),   # août
 dict(bpm=120, key=61, mode='min', prog=[0, 3, 6, 5], kit='house', lead='pluck'),   # septembre
 dict(bpm=132, key=56, mode='min', prog=[0, 5, 3, 6], kit='drive', lead='saw'),     # octobre
 dict(bpm=115, key=63, mode='maj', prog=[0, 4, 5, 3], kit='funk', lead='square'),   # novembre
 dict(bpm=128, key=60, mode='min', prog=[0, 5, 3, 4], kit='drive', lead='bell'),    # décembre
]
SCALE = {'maj': [0, 2, 4, 5, 7, 9, 11], 'min': [0, 2, 3, 5, 7, 8, 10]}

def chord(deg, mode, key):
    sc = SCALE[mode]; return [key + sc[(deg + k) % 7] + 12 * ((deg + k) // 7) for k in (0, 2, 4)]

def render(st, seed):
    rng = np.random.default_rng(seed)
    N = int(DUR * SR); mix = np.zeros(N); side = np.ones(N)
    beat = 60 / st['bpm']; bar = beat * 4
    def put(buf, x, t, g=1.0):
        i = int(t * SR)
        if i >= N: return
        x = x[:N - i]; buf[i:i + len(x)] += x * g
    # intensité selon la scène : intro calme, montée, plein régime sur les podiums
    def energy(t):
        if t < CUTS[0]: return 0.45
        if t < CUTS[1]: return 0.75
        if t < CUTS[-1]: return 1.0
        return 0.7
    # --- batterie
    kick = np.sin(2 * np.pi * np.cumsum(45 + 110 * env_exp(int(.35 * SR), .03)) / SR) * env_exp(int(.35 * SR), .09)
    kick = np.tanh(kick * 2.2) * .9
    nz = rng.standard_normal(int(.25 * SR))
    snare = hp_fast(nz, 900) * env_exp(len(nz), .05) * .5 + np.sin(2 * np.pi * 190 * np.arange(len(nz)) / SR) * env_exp(len(nz), .03) * .35
    clap = hp_fast(rng.standard_normal(int(.2 * SR)), 1200) * env_exp(int(.2 * SR), .04) * .55
    hat = hp_fast(rng.standard_normal(int(.06 * SR)), 8000) * env_exp(int(.06 * SR), .012) * .16
    ohat = hp_fast(rng.standard_normal(int(.25 * SR)), 7000) * env_exp(int(.25 * SR), .05) * .1
    t = 0.0; step = beat / 4; i = 0
    while t < DUR - .3:
        e = energy(t); b = i % 16
        if st['kit'] in ('house', 'drive'):
            if b % 4 == 0 and e > .5: put(mix, kick, t); put(side, -0.75 * env_exp(int(beat * SR), beat * .25), t)
            if b in (4, 12) and e > .7: put(mix, clap, t)
            if b % 4 == 2: put(mix, ohat, t, e)
            elif st['kit'] == 'drive' or b % 2 == 0: put(mix, hat, t, .7 * e)
        elif st['kit'] == 'trap':
            if b in (0, 7, 10) and e > .5: put(mix, kick * 1.1, t); put(side, -0.6 * env_exp(int(beat * SR), beat * .3), t)
            if b in (8,) and e > .6: put(mix, snare, t); put(mix, clap, t, .6)
            roll = (i // 16) % 2 == 1 and b >= 12
            put(mix, hat, t, .6 * e)
            if roll and e > .7: put(mix, hat, t + step / 2, .5)
        else:  # funk
            if b in (0, 6, 10) and e > .5: put(mix, kick, t); put(side, -0.6 * env_exp(int(beat * SR), beat * .25), t)
            if b in (4, 12) and e > .6: put(mix, snare, t)
            sw = step * .12 if b % 2 else 0
            put(mix, hat, t + sw, (.8 if b % 2 == 0 else .45) * e)
        t += step; i += 1
    # --- harmonie
    nb = int(DUR / bar) + 1
    bass = np.zeros(N); pad = np.zeros(N); lead = np.zeros(N)
    for k in range(nb):
        t0 = k * bar; e = energy(t0)
        ch = chord(st['prog'][k % 4], st['mode'], st['key'])
        n = int(bar * SR)
        # pad (supersaw doux)
        p = sum(saw(mtof(m) * (1 + d), n, rng.random()) for m in ch for d in (-.004, 0, .004)) / 9
        p = lp_fast(p, 900 + 1800 * e) * np.minimum(1, np.arange(n) / (SR * .08))
        put(pad, p, t0, .32)
        # basse : croches sur la fondamentale
        root = ch[0] - 24
        for q in range(8):
            if st['kit'] == 'trap' and q % 2: continue
            nn = int(beat / 2 * SR * .9); f = mtof(root + (12 if (st['kit'] == 'funk' and q in (3, 7)) else 0))
            x = (saw(f, nn) * .6 + sq(f, nn) * .4); x = lp_fast(x, 300 + 500 * e) * env_exp(nn, .18)
            put(bass, x, t0 + q * beat / 2, .55 * min(1, e + .2))
        # lead / arpège à partir de la 2e scène
        if t0 >= CUTS[0] - .01:
            pat = [0, 1, 2, 1, 2, 0, 1, 2] if k % 2 == 0 else [2, 1, 0, 2, 1, 2, 0, 1]
            for q in range(8):
                m = ch[pat[q]] + 12; nn = int(beat / 2 * SR); f = mtof(m)
                if st['lead'] == 'pluck': x = (saw(f, nn) * .5 + tri(f * 2, nn) * .3); x = lp_fast(x, 2500) * env_exp(nn, .07)
                elif st['lead'] == 'bell': x = (np.sin(2 * np.pi * f * np.arange(nn) / SR) + .4 * np.sin(2 * np.pi * f * 3.01 * np.arange(nn) / SR)) * env_exp(nn, .12)
                elif st['lead'] == 'square': x = lp_fast(sq(f, nn), 1800) * env_exp(nn, .09) * .6
                else: x = lp_fast(saw(f, nn) + saw(f * 1.005, nn), 2200) * env_exp(nn, .1) * .45
                put(lead, x, t0 + q * beat / 2, .22 * e)
    sc = np.clip(side, .25, 1)
    mix += (bass * sc + pad * sc + lead * (0.6 + .4 * sc))
    # --- montées (riser) avant chaque changement de scène et impacts sur les 1res places
    for c in CUTS:
        d = 1.6; n = int(d * SR); r = hp_fast(rng.standard_normal(n), 3000) * np.linspace(0, 1, n) ** 3 * .14
        put(mix, r, c - d)
        put(mix, kick * 1.2, c); put(mix, hp_fast(rng.standard_normal(int(1.5 * SR)), 5000) * env_exp(int(1.5 * SR), .3) * .1, c)
    for h in HITS:
        n = int(2.5 * SR); boom = np.sin(2 * np.pi * np.cumsum(30 + 80 * env_exp(n, .05)) / SR) * env_exp(n, .5) * .9
        crash = hp_fast(rng.standard_normal(n), 5000) * env_exp(n, .6) * .12
        put(mix, boom + crash, h)
    # fondu de fin + normalisation douce
    f = int(2.2 * SR); mix[-f:] *= np.linspace(1, 0, f); mix[:int(.3 * SR)] *= np.linspace(0, 1, int(.3 * SR))
    mix = mix / np.max(np.abs(mix)) ; mix = np.tanh(mix * 1.6) / np.tanh(1.6)
    mix = mix / np.max(np.abs(mix)) * .89
    st2 = np.stack([mix, np.roll(mix, 12)], 1)  # léger élargissement stéréo
    return st2

if __name__ == '__main__' and len(sys.argv) > 2 and sys.argv[2] == 'annuel':
    DUR = 39.5; CUTS[:] = [3.5, 8.5, 15.0, 22.0, 28.5, 35.0]; HITS[:] = [19.2, 32.7]
    x = render(dict(bpm=124, key=57, mode='min', prog=[0, 5, 2, 6], kit='drive', lead='bell'), 777)
    subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', str(SR), '-ac', '2', '-i', '-', '-c:a', 'libmp3lame', '-b:a', '160k', sys.argv[1] + '/dmv-music-annuel.mp3'], input=(x * 32767).astype('<i2').tobytes(), check=True)
    sys.exit()
if __name__ == '__main__':
    out = sys.argv[1]
    for m in range(12):
        x = render(STY[m], 100 + m)
        pcm = (x * 32767).astype('<i2').tobytes()
        fn = f'{out}/dmv-music-{m+1:02d}.mp3'
        subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-f', 's16le', '-ar', str(SR), '-ac', '2', '-i', '-', '-c:a', 'libmp3lame', '-b:a', '160k', fn], input=pcm, check=True)
        print(fn)
