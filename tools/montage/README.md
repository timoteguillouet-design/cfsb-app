# Montage automatique des vidéos du studio CFSB

Format validé par Timoté le 27/12/2026 (vidéo 1) :

- Portrait 1080×1920, 30 i/s.
- Détourage (RobustVideoMatting) sur fond bleu nuit dégradé. Pas de logo.
- Cadrage : environ 20 % d'espace au-dessus de la tête, bas du corps collé en bas.
  - Prise en portrait (1080×1920, haut du corps visible) : `sc` ≈ 1,27.
  - Prise en paysage serrée : `sc` ≈ 1,7.
  - Vérifier sur une image test avant le rendu complet.
- Titre en haut à gauche pendant les 5 premières secondes : étiquette rouge « VIDÉO N · THÈME » + titre sur 2 lignes.
- Sous-titres :
  - une seule ligne, 5 mots maximum, Barlow 800 blanc sur bandeau sombre ;
  - placés juste sous la bouche (`suby`) ;
  - jamais de « : ? ! » seul en début de ligne, virgule finale retirée ;
  - texte = ce qu'il dit vraiment, corrigé (noms propres : Timoté, CrossFit Samarobriva, box, semainier).
- Coupes : retirer les phrases recommencées, les doublons et les longs silences. Ne garder que la bonne prise de chaque phrase.
- Fin : écran « À RETENIR » (3 à 4 points courts) + encadré « TON ACTION CETTE SEMAINE » (le défi de la vidéo), 9 s, fondu 0,6 s. Pas de clown, pas d'animation.
- Son : voix seule, nettoyée (highpass 80 Hz, débruitage, compresseur, loudnorm -16 LUFS). PAS de musique.

## Déclenchement

Pas d'automatisme : Timoté envoie depuis le studio uniquement la prise qui lui convient (« Envoyer pour le montage »), puis il écrit « go » dans la conversation. On monte alors toutes les vidéos dont la dernière prise envoyée est plus récente que leur montage final (ou qui n'en ont pas).

## Où sont les fichiers (Supabase, compartiment public `studio`)

- Prises : `nutri/raw/v{NN}/{horodatage}.mp4`. NN = numéro de vidéo ; 101 à 113 = e-learning module nutrition. On ne monte QUE la prise la plus récente de chaque vidéo (consigne de Timoté) ; les anciennes prises sont ignorées.
- Texte modifié par Timoté : `nutri/text/v{NN}.json` → `{"texte":[blocs...]}`. Sinon le texte d'origine est dans `studio.html` (tableau V).
- Montage final : `nutri/final/v{NN}.mp4`. Le studio l'affiche tout seul dans la vidéo concernée.
- URL publique de lecture : `https://mkagwnfouqjkyutteuwg.supabase.co/storage/v1/object/public/studio/<chemin>`.
- Lister et écrire demande un compte admin. Depuis une session sans clé, passer par le navigateur intégré de l'ordinateur de Timoté, déjà connecté en admin sur app.crossfit-samarobriva.fr :
  - lister : `supabase.createClient(CFSB_CONFIG.url, CFSB_CONFIG.key, {auth: {persistSession: true, storageKey: 'cfsb-auth'}})` puis `.storage.from('studio').list('nutri/raw/vNN')` ;
  - envoyer le final : le pousser temporairement dans ce dépôt (`tmpup/vNN.mp4`), attendre le déploiement Vercel, puis depuis la page `fetch('/tmpup/vNN.mp4')` → POST `.../storage/v1/object/studio/nutri/final/vNN.mp4` (en-têtes `x-upsert: true`, `Content-Type: video/mp4`, `Authorization: Bearer <jeton de session>`), et enfin retirer `tmpup/`.

## Étapes

1. Installer les outils : `pip install faster-whisper onnxruntime opencv-python-headless pillow --break-system-packages`. Récupérer `rvm.onnx` (export `RVM=chemin`) : https://github.com/PeterL1n/RobustVideoMatting/releases/download/v1.0.0/rvm_mobilenetv3_fp32.onnx
2. Télécharger la prise → `raw.mp4`, puis : `ffmpeg -i raw.mp4 -vn -ac 1 -ar 16000 a16.wav && python3 transcribe.py`.
3. Repérer les phrases recommencées ou en double dans `words.json`, puis couper avec ffmpeg (trim/concat, crf 14) → `cut.mp4`. Décaler les temps des mots en conséquence.
4. Corriger les mots → `al.json` : liste `[début, fin, mot]`, apostrophes rattachées au mot précédent.
5. Écrire `cfg.json` : `{"sw", "sh", "sc", "dur", "lab", "t1", "t2", "suby", "raw": "cut.mp4", "al": "al.json"}`. Valeurs de la vidéo 1 : sw 1080, sh 1920, sc 1,27, suby 1090.
6. Faire un test sur 1,5 s : `python3 render.py 20 1.5 t.mp4`. Contrôler l'image : tête vers 20 % de la hauteur, sous-titre sous la bouche.
7. Lancer le rendu complet : `python3 render.py 0 999 vp.mp4`, compter environ 0,35 s par image sur 2 cœurs.
8. Préparer la voix : `ffmpeg -i cut.mp4 -vn -af "highpass=f=80,afftdn=nf=-25,acompressor=threshold=-20dB:ratio=3:attack=5:release=120,loudnorm=I=-16:TP=-1.5:LRA=9" -ar 48000 -ac 2 voice.wav`.
9. Écrire `recap.json` (`{"points": [...], "action": "..."}`), puis `python3 recap.py recap.json` et `./finish.sh` → `final.mp4`.
10. Envoyer `final.mp4` dans `nutri/final/vNN.mp4`.
