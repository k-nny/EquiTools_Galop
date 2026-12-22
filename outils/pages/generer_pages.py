"""Génère les pages HTML du site EquiTools Galop dans web/ (comme EquiTools
Dressage) : pages légales, guide, Galops, lettres, figures, lexique.

Usage, depuis la racine du projet :  python3 outils/pages/generer_pages.py

Les pages sont copiées telles quelles par `flutter build web` et servies par
Vercel à côté de l'application (ex. /guide.html). Les schémas de figures
sont tracés avec le portage Python du moteur de figures de l'app
(moteur_figures.py) : ce sont les tracés attendus dans les questions de
dessin.

À modifier ici, puis relancer le script :
  CONTACT  — adresse e-mail de contact (provisoire : celle de Dressage) ;
  SITE     — adresse de production du site ;
  MEDIATEUR — médiateur de la consommation (à désigner avant de vendre).
"""
import html
import json
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
import moteur_figures as mf  # noqa: E402

RACINE = os.path.normpath(os.path.join(os.path.dirname(__file__), '..', '..'))
WEB = os.path.join(RACINE, 'web')

CONTACT = 'reprisedressage@gmail.com'  # provisoire, à remplacer
SITE = 'https://equitoolsgalop.vercel.app'
# Identité de l'éditeur : obligatoire (loi pour la confiance dans l'économie
# numérique, art. 6 ; Code de la consommation) avant de vendre des
# abonnements réels. Les valeurs entre crochets sont à compléter.
EDITEUR = {
    'nom': '[Prénom et nom, ou nom de la société]',
    'statut': '[Statut : entrepreneur individuel (micro-entreprise), SAS…]',
    'adresse': '[Adresse postale (ou de domiciliation)]',
    'siret': '[Numéro SIRET]',
    # Micro-entreprise en franchise de TVA : 'TVA non applicable, art. 293 B du CGI'.
    'tva': '[Numéro de TVA intracommunautaire, ou « TVA non applicable, art. 293 B du CGI »]',
    'directeur': '[Prénom et nom du directeur de la publication]',
}
# Médiateur de la consommation auquel l'éditeur adhère (nom et site).
MEDIATEUR = '[Nom du médiateur de la consommation et adresse de son site]'
HEBERGEUR = ('Vercel Inc., 440 N Barranca Ave #4133, Covina, CA 91723, États-Unis — '
             'téléphone : +1 951 383 6898 — <a href="https://vercel.com">vercel.com</a>')


def a_completer():
    """Champs légaux encore à compléter (affichés par le générateur)."""
    return [k for k, v in {**EDITEUR, 'mediateur': MEDIATEUR}.items() if v.startswith('[')]
MAJ = '1er décembre 2026'
NOM = 'EquiTools - Galop'

# (fichier, titre court du menu)
MENU = [
    ('guide.html', 'Guide'),
    ('galops.html', 'Les Galops'),
    ('lettres-carriere.html', 'Lettres'),
    ('figures.html', 'Figures'),
    ('lexique.html', 'Lexique'),
    ('a-propos.html', 'À propos'),
    ('confidentialite.html', 'Confidentialité'),
    ('mentions-legales.html', 'Mentions légales'),
    ('conditions-de-vente.html', 'Conditions de vente'),
    ('contact.html', 'Contact'),
]

e = html.escape


def mail():
    return f'<a href="mailto:{CONTACT}">{CONTACT}</a>'


def gabarit(fichier, titre, description, corps, maj=True):
    liens = ''.join(f'<a href="{f}">{t}</a>' for f, t in MENU)
    return f'''<!DOCTYPE html>
<html lang="fr">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{e(titre)} – EquiTools Galop</title>
<meta name="description" content="{e(description)}">
<link rel="canonical" href="{SITE}/{fichier}">
<link rel="icon" type="image/png" href="favicon.png">
<link rel="stylesheet" href="style.css">
</head>
<body>
<header class="site">
<a class="titre" href="/"><img src="favicon.png" alt="" width="30" height="30" style="vertical-align:middle;margin-right:8px">{NOM}</a>
<nav class="menu" aria-label="Menu"><a href="/">Ouvrir l'application</a>{liens}</nav>
</header>
<main>
{corps.strip()}
{f'<p class="maj">Dernière mise à jour : {MAJ}</p>' if maj else ''}
</main>
<footer class="site">
<p>{liens}<a href="suppression-compte.html">Supprimer mon compte</a></p>
<p>© 2026 {NOM}. Application indépendante, non affiliée à la Fédération française d'équitation.</p>
</footer>
</body>
</html>
'''


# ---------------------------------------------------------------------------
# Schémas de carrière (SVG), repère de l'app : C en haut, K-E-H à gauche
# ---------------------------------------------------------------------------

GAUCHE = ['K', 'V', 'E', 'S', 'H']
DROITE = ['F', 'P', 'B', 'R', 'M']
MILIEU = ['D', 'L', 'X', 'I', 'G']


def positions(longueur=60):
    if longueur == 60:
        ys = [54, 42, 30, 18, 6]
    else:
        ys = [34, 27, 20, 13, 6]
    pos = {'A': (10, longueur), 'C': (10, 0)}
    for i, y in enumerate(ys):
        pos[GAUCHE[i]] = (0, y)
        pos[DROITE[i]] = (20, y)
        pos[MILIEU[i]] = (10, y)
    return pos


def svg_carriere(traces=(), longueur=60, surligner=(), legende=None, lettres=None):
    """traces : [(points en mètres, couleur, pointillé?)]."""
    k = 7  # pixels par mètre
    marge = 26
    w, h = 20 * k, longueur * k
    W, H = w + 2 * marge, h + 2 * marge
    pos = positions(longueur)
    visibles = lettres if lettres is not None else list(pos)

    def px(p):
        return (marge + p[0] * k, marge + p[1] * k)

    parts = [
        f'<svg viewBox="0 0 {W} {H}" width="{W}" height="{H}" role="img" '
        f'aria-label="{e(legende or "Carrière")}" xmlns="http://www.w3.org/2000/svg">',
        f'<rect x="{marge}" y="{marge}" width="{w}" height="{h}" fill="#f3ead6" stroke="#1d2225" stroke-width="2"/>',
        f'<line x1="{marge + 10 * k}" y1="{marge}" x2="{marge + 10 * k}" y2="{marge + h}" stroke="#d9b780" stroke-dasharray="4 4"/>',
    ]
    for points, couleur, pointille in traces:
        d = ' '.join(f'{x:.1f},{y:.1f}' for x, y in (px(p) for p in points))
        tiret = ' stroke-dasharray="6 5"' if pointille else ''
        parts.append(f'<polyline points="{d}" fill="none" stroke="{couleur}" stroke-width="3" stroke-linejoin="round" stroke-linecap="round"{tiret}/>')
        if len(points) > 8 and not pointille:
            # flèche de sens, aux deux tiers du tracé
            i = int(len(points) * 0.66)
            a, b = px(points[i - 2]), px(points[i])
            ang = math.atan2(b[1] - a[1], b[0] - a[0])
            pts = [(b[0] + 9 * math.cos(ang), b[1] + 9 * math.sin(ang)),
                   (b[0] + 7 * math.cos(ang + 2.5), b[1] + 7 * math.sin(ang + 2.5)),
                   (b[0] + 7 * math.cos(ang - 2.5), b[1] + 7 * math.sin(ang - 2.5))]
            parts.append('<polygon points="' + ' '.join(f'{x:.1f},{y:.1f}' for x, y in pts) + f'" fill="{couleur}"/>')
        dep = px(points[0])
        parts.append(f'<circle cx="{dep[0]:.1f}" cy="{dep[1]:.1f}" r="4.5" fill="{couleur}"/>')
    for lettre in visibles:
        x, y = pos[lettre]
        cx, cy = px((x, y))
        if lettre in MILIEU:
            parts.append(f'<circle cx="{cx}" cy="{cy}" r="2.5" fill="#8f6a1d"/>')
            parts.append(f'<text x="{cx + 6}" y="{cy + 4}" font-size="11" fill="#8f6a1d">{lettre}</text>')
            continue
        if x == 0:
            tx, ty, ancre = cx - 9, cy + 4, 'end'
        elif x == 20:
            tx, ty, ancre = cx + 9, cy + 4, 'start'
        elif y == 0:
            tx, ty, ancre = cx, cy - 9, 'middle'
        else:
            tx, ty, ancre = cx, cy + 18, 'middle'
        poids = ' font-weight="700"' if lettre in surligner else ''
        couleur = '#b38328' if lettre in surligner else '#1d2225'
        parts.append(f'<text x="{tx}" y="{ty}" font-size="13" text-anchor="{ancre}" fill="{couleur}"{poids}>{lettre}</text>')
    parts.append('</svg>')
    svg = '\n'.join(parts)
    cap = f'<figcaption>{legende}</figcaption>' if legende else ''
    return f'<figure class="schema">{svg}{cap}</figure>'


OR = '#b38328'
CHARBON = '#1d2225'
VERT = '#2e7d32'

# ---------------------------------------------------------------------------
# Pages légales et pratiques
# ---------------------------------------------------------------------------


def page_mentions():
    return gabarit('mentions-legales.html', 'Mentions légales',
                   'Mentions légales du site EquiTools - Galop : éditeur, hébergement et responsabilité.', f'''
<h1>Mentions légales</h1>
<h2>Éditeur du site</h2>
<p>Le site <strong>{SITE.removeprefix("https://")}</strong> et l'application EquiTools - Galop sont édités par
{EDITEUR['nom']}, {EDITEUR['statut']}.<br>
Adresse : {EDITEUR['adresse']}<br>
SIRET : {EDITEUR['siret']} — {EDITEUR['tva']}<br>
Contact : {mail()}</p>
<h2>Directeur de la publication</h2>
<p>{EDITEUR['directeur']}</p>
<h2>Hébergement</h2>
<p>{HEBERGEUR}.<br>
Comptes et données : Google Firebase (Google Ireland Limited). Paiements : Stripe Payments Europe, Ltd.</p>
<h2>Propriété intellectuelle</h2>
<p>Les textes des questions et des fiches, le code et les éléments graphiques du site et de l'application sont protégés. Toute reproduction sans autorisation est interdite, sauf pour un usage personnel de révision. Le vocabulaire équestre et les noms des lettres de la carrière relèvent de l'usage courant.</p>
<h2>Indépendance et responsabilité</h2>
<p>EquiTools - Galop est une application indépendante, <strong>non affiliée à la Fédération française d'équitation (FFE)</strong>. « Galop » désigne ici les diplômes fédéraux de cavalier que l'application aide à réviser. L'application prépare la partie théorique ; les Galops se passent et se valident au club, auprès d'un enseignant diplômé. Les contenus sont fournis sans garantie d'exactitude par rapport au programme officiel en vigueur ; en cas de doute, la référence reste le programme de la FFE et l'avis de ton enseignant.</p>
<h2>Données personnelles</h2>
<p>Voir la <a href="confidentialite.html">politique de confidentialité</a>.</p>
''')


def page_confidentialite():
    return gabarit('confidentialite.html', 'Politique de confidentialité',
                   "Quelles données EquiTools - Galop utilise, pourquoi, et comment les supprimer.", f'''
<h1>Politique de confidentialité</h1>
<p>Cette page explique quelles informations sont utilisées lorsque tu visites {SITE.removeprefix("https://")} ou utilises l'application EquiTools - Galop. En bref : pas de publicité, pas de mesure d'audience, et le compte est facultatif.</p>

<h2>1. Sans compte : tout reste sur ton appareil</h2>
<p>Ta tranche d'âge (moins de 15 ans ou 15 ans et plus), le Galop choisi, ta progression (réponses données, quiz terminés), ton calendrier de révision, les fiches lues et tes favoris, les jours où tu as révisé, tes cartes de révision, tes records de défi chrono et tes badges, la date de ton examen si tu l'indiques, tes réglages d'affichage et ton rappel quotidien sont enregistrés uniquement sur ton appareil (stockage local du navigateur ou de l'application). Ils ne sont pas envoyés à un serveur. Si tu effaces les données du navigateur ou désinstalles l'application, ils disparaissent ; « Réglages », puis « Sauvegarder ma progression », permet d'en faire une copie (un texte que tu gardes toi-même). Le rappel quotidien est une notification programmée sur ton téléphone, sans serveur. La lecture à voix haute des fiches utilise la synthèse vocale de ton appareil.</p>

<h2>2. Avec un compte (facultatif)</h2>
<p>L'adresse e-mail et le mot de passe sont gérés par <strong>Google Firebase Authentication</strong> (Google Ireland Limited) : le mot de passe est chiffré et nous n'y avons pas accès. L'adresse sert à te connecter, à vérifier ton compte et à réinitialiser ton mot de passe.</p>
<p>Ton profil est enregistré dans <strong>Google Cloud Firestore</strong>, rattaché à ton compte et lisible par toi seul :</p>
<ul>
<li>ton pseudo et ta tranche d'âge ; pour les moins de 15 ans, la confirmation qu'un parent a donné son accord ;</li>
<li>ton offre (Gratuit, Medium ou Premium) et, si tu es abonné, la date de fin de la période payée et des identifiants techniques Stripe ;</li>
<li>le nombre de quiz commencés ce mois-ci pour chaque Galop (pour appliquer les limites de ton offre) ;</li>
<li>les quiz commencés et pas encore terminés (liste des questions et réponses déjà données), pour que tu puisses les reprendre sur un autre appareil.</li>
</ul>
<p>Ces données sont propres à EquiTools - Galop : elles ne sont pas partagées avec les autres applications EquiTools, qui ont leurs propres comptes.</p>

<p><strong>Statistiques anonymes des questions.</strong> Quand tu termines un quiz avec un compte, l'application envoie, pour chaque question, seulement « réussie » ou « ratée ». Le serveur ajoute ces résultats à un compteur par question (nombre de fois vue, nombre de fois ratée), <strong>sans enregistrer qui a répondu</strong>. Ces totaux servent à repérer les questions mal formulées ou trop difficiles.</p>

<h2>3. Paiement</h2>
<p>Les abonnements sont payés sur la page sécurisée de <strong>Stripe Payments Europe, Ltd.</strong> Nous ne voyons ni ne conservons ton numéro de carte. Stripe nous transmet seulement l'état de ton abonnement. Voir la <a href="https://stripe.com/fr/privacy">politique de confidentialité de Stripe</a> et nos <a href="conditions-de-vente.html">conditions de vente</a>.</p>

<h2>4. Données techniques</h2>
<p>Le site est hébergé par Vercel Inc. Comme tout hébergeur, il peut enregistrer des données techniques de connexion (adresse IP, navigateur, date et page demandée) pour la sécurité et le bon fonctionnement du service. Nous ne les utilisons pas pour t'identifier.</p>

<h2>5. Transferts hors de l'Union européenne</h2>
<p>L'hébergeur Vercel Inc. et, selon les cas, Google et Stripe peuvent traiter des données aux États-Unis. Ces transferts sont encadrés par le cadre de protection des données UE–États-Unis (Data Privacy Framework) auquel ces sociétés adhèrent, ou à défaut par les clauses contractuelles types de la Commission européenne.</p>

<h2>6. Publicité et mesure d'audience</h2>
<p>Il n'y a <strong>aucune publicité</strong> et <strong>aucun outil de mesure d'audience</strong> dans l'application ni sur le site. Aucun cookie publicitaire n'est déposé.</p>

<h2>7. Mineurs</h2>
<p>L'application est utilisée par de jeunes cavaliers. L'âge exact n'est jamais demandé, seulement une tranche d'âge. Conformément à la loi française, un compte pour un enfant de moins de 15 ans demande l'accord d'un parent, confirmé au moment de l'inscription, et tout abonnement doit être pris par un parent.</p>

<h2>8. Durée de conservation</h2>
<p>Les données du compte sont conservées tant que le compte existe. Le compteur de quiz ne garde que le mois en cours. Après suppression du compte, il ne reste que les informations de facturation que Stripe doit conserver pendant la durée légale.</p>

<h2>9. Tes droits</h2>
<p>Conformément au RGPD et à la loi Informatique et Libertés, tu disposes d'un droit d'accès, de rectification, d'effacement, d'opposition, de limitation et de portabilité sur tes données. Tu peux supprimer ton compte à tout moment depuis l'application (<a href="suppression-compte.html">comment faire</a>). Pour toute question : {mail()}. Tu peux aussi saisir la CNIL (<a href="https://www.cnil.fr">cnil.fr</a>).</p>

<h2>10. Modifications</h2>
<p>Cette politique peut évoluer ; la date de mise à jour figure en bas de la page.</p>
''')


def page_cgv():
    return gabarit('conditions-de-vente.html', 'Conditions générales de vente',
                   "Conditions de vente des abonnements Medium et Premium d'EquiTools - Galop.", f'''
<h1>Conditions générales de vente — abonnements Medium et Premium</h1>

<h2>1. Éditeur</h2>
<p>Le service est édité par {EDITEUR['nom']}, {EDITEUR['statut']}, {EDITEUR['adresse']}, SIRET {EDITEUR['siret']} — contact : {mail()}. Voir aussi les <a href="mentions-legales.html">mentions légales</a>.</p>

<h2>2. Objet</h2>
<p>Les présentes conditions régissent la vente des abonnements « Medium » et « Premium » d'EquiTools - Galop, souscrits depuis un compte utilisateur. L'offre Gratuit reste utilisable sans abonnement. Ces abonnements sont propres à EquiTools - Galop et ne donnent pas accès aux autres applications EquiTools.</p>

<h2>3. Contenu des offres</h2>
<table>
<tr><th>Offre</th><th>Quiz par Galop et par mois</th><th>Fiches de révision</th><th>Autres avantages</th></tr>
<tr><td>Gratuit</td><td>1</td><td>5 par Galop</td><td>—</td></tr>
<tr><td>Medium</td><td>3</td><td>12 par Galop</td><td>examen blanc de 30 questions (compte comme un quiz du mois)</td></tr>
<tr><td>Premium</td><td>illimités</td><td>toutes</td><td>examen blanc ; révision du jour (les questions ratées reviennent à J+1, J+3, J+7 et J+15)</td></tr>
</table>
<p>Un quiz est décompté dès sa première réponse ; il peut ensuite être repris et terminé sur n'importe quel appareil connecté au compte. Les avantages sont ceux présentés sur l'écran « Les offres » de l'application au moment de la souscription.</p>

<h2>4. Prix</h2>
<table>
<tr><th>Offre</th><th>Mensuel</th><th>Annuel</th></tr>
<tr><td>Medium</td><td>1,99 € par mois</td><td>19,90 € par an</td></tr>
<tr><td>Premium</td><td>3,99 € par mois</td><td>39,90 € par an</td></tr>
</table>
<p>Les prix sont indiqués en euros, toutes taxes comprises ({EDITEUR['tva']}), dans l'application et sur la page de paiement avant toute validation. Un code promotionnel peut être saisi sur la page de paiement ; la réduction, sa durée et ses conditions y sont affichées avant validation. L'éditeur peut modifier ses prix ; le changement ne s'applique qu'aux renouvellements suivants, après information préalable de l'abonné.</p>

<h2>5. Commande et paiement</h2>
<p>La commande se fait depuis l'application (écran « Les offres »), après connexion à un compte. Avant de payer, l'abonné accepte les présentes conditions et demande l'activation immédiate de son abonnement en cochant la case prévue sur la page de paiement. Le paiement est réalisé par carte bancaire sur la page sécurisée de notre prestataire Stripe ; l'éditeur n'a pas accès aux numéros de carte. L'offre est activée dès que Stripe confirme le paiement. Pour un cavalier de moins de 15 ans, l'abonnement doit être souscrit par un parent ou avec son accord.</p>

<h2>6. Durée et renouvellement</h2>
<p>L'abonnement est conclu pour la période choisie (un mois ou un an) et se renouvelle automatiquement pour une durée identique, au prix alors en vigueur, tant qu'il n'est pas résilié. Pour un abonnement annuel, l'abonné est prévenu par e-mail avant le renouvellement.</p>
<p>Si le paiement d'un renouvellement est refusé, les avantages de l'offre sont suspendus immédiatement et le compte repasse en Gratuit, sans suppression de données. Ils sont rétablis dès que la facture est réglée, depuis « Mon compte ». L'abonné peut aussi résilier au même endroit.</p>

<h2>7. Changement d'offre et résiliation</h2>
<p>L'abonné peut changer d'offre ou résilier à tout moment, en quelques clics, depuis l'application : « Mon compte », puis « Résilier mon abonnement » ou « Gérer mon abonnement » (portail sécurisé de Stripe). Une confirmation de la résiliation est envoyée par e-mail. La résiliation prend effet à la fin de la période déjà payée ; les avantages restent disponibles jusqu'à cette date. Les périodes entamées ne sont pas remboursées, sous réserve des droits impératifs du consommateur. La suppression du compte résilie l'abonnement immédiatement, sans remboursement (voir <a href="suppression-compte.html">Supprimer mon compte</a>).</p>

<h2>8. Droit de rétractation</h2>
<p>Conformément au Code de la consommation, le consommateur dispose d'un délai de 14 jours à compter de la souscription pour se rétracter, sans avoir à justifier de motif. Lorsque l'abonné demande expressément l'activation immédiate du service avant la fin de ce délai, il est informé qu'il peut perdre son droit de rétractation une fois le service pleinement exécuté, ou qu'il devra payer la part du service déjà fournie en cas de rétractation. Pour exercer ce droit, il suffit d'écrire à {mail()} en indiquant l'adresse e-mail du compte.</p>

<h2>9. Disponibilité du service</h2>
<p>L'éditeur s'efforce d'assurer un accès continu au service, sans garantie d'absence d'interruption (maintenance, incident technique, force majeure). Les questions et les fiches évoluent : de nouvelles séries de questions sont proposées chaque semaine.</p>

<h2>10. Données personnelles</h2>
<p>Les données traitées pour la gestion du compte et de l'abonnement sont décrites dans la <a href="confidentialite.html">politique de confidentialité</a>.</p>

<h2>11. Médiation et droit applicable</h2>
<p>En cas de litige, tu peux d'abord contacter l'éditeur pour trouver une solution amiable. Conformément au Code de la consommation, le consommateur peut recourir gratuitement à un médiateur de la consommation : {MEDIATEUR}. Les présentes conditions sont soumises au droit français.</p>
''')


def page_suppression():
    return gabarit('suppression-compte.html', 'Supprimer mon compte',
                   'Comment supprimer son compte EquiTools - Galop et ses données.', f'''
<h1>Supprimer mon compte et mes données</h1>
<p>Tu peux supprimer à tout moment ton compte EquiTools - Galop ainsi que les données associées.</p>
<h2>Depuis l'application</h2>
<ol>
<li>Connecte-toi, puis touche l'icône de compte en haut à droite.</li>
<li>Dans « Mon compte », touche <strong>« Supprimer mon compte »</strong>.</li>
<li>Confirme : la suppression est définitive.</li>
</ol>
<h2>Ce qui est supprimé</h2>
<ul>
<li>ton compte (adresse e-mail et mot de passe) ;</li>
<li>ton profil : pseudo, tranche d'âge, offre, compteur de quiz du mois ;</li>
<li>tes quiz commencés et pas encore terminés ;</li>
<li>ton statut d'abonnement et les identifiants techniques de paiement rattachés à ton compte.</li>
</ul>
<p>Ta progression enregistrée sur ton appareil n'est pas envoyée à nos serveurs : elle disparaît si tu effaces les données de l'application ou du navigateur. Certaines informations de facturation peuvent être conservées par notre prestataire de paiement pendant la durée légale. Les autres applications EquiTools (Dressage, GPS…) ont leurs propres comptes et ne sont pas concernées.</p>
<h2>Abonnement en cours</h2>
<p>Un abonnement Medium ou Premium est résilié immédiatement lors de la suppression, sans remboursement de la période en cours. Pour seulement arrêter l'abonnement en gardant ton compte, utilise plutôt « Gérer mon abonnement » dans « Mon compte ».</p>
<h2>Une difficulté ?</h2>
<p>Écris-nous à {mail()} depuis l'adresse e-mail du compte : nous le supprimerons pour toi.</p>
''')


def page_contact():
    return gabarit('contact.html', 'Contact', "Contacter l'équipe d'EquiTools - Galop.", f'''
<h1>Contact</h1>
<p>Pour toute question, une erreur repérée dans une question ou une fiche, un problème d'affichage ou une demande concernant tes données, écris-nous :</p>
<p style="font-size:1.15rem"><strong>{mail()}</strong></p>
<p>Pour nous aider :</p>
<ul>
<li>pour une erreur de contenu, indique le Galop, le début de l'énoncé de la question (ou le titre de la fiche) et ce qui te semble faux ;</li>
<li>pour un problème technique, indique ton appareil (téléphone, tablette, ordinateur), ton navigateur, et ce que tu faisais à ce moment-là ;</li>
<li>pour ton compte ou ton abonnement, écris depuis l'adresse e-mail du compte.</li>
</ul>
<p>Nous répondons dès que possible. Le <a href="guide.html">guide d'utilisation</a> répond déjà aux questions les plus fréquentes.</p>
''')


def credits_photos():
    chemin = os.path.join(RACINE, 'assets', 'photos', 'credits.json')
    if not os.path.exists(chemin):
        return ''
    with open(chemin, encoding='utf-8') as f:
        credits = json.load(f)
    lignes = ''.join(
        f'<li>{e(nom.removeprefix("photo-").replace("-", " "))} : <a href="{e(c["source"])}">{e(c["fichier"].removeprefix("File:"))}</a>, '
        f'par {e(c["auteur"])}, licence <a href="{e(c["lien_licence"] or c["source"])}">{e(c["licence"])}</a></li>'
        for nom, c in sorted(credits.items()))
    return f'''
<h2>Crédits photos</h2>
<p>Les photos de l'application viennent de <a href="https://commons.wikimedia.org">Wikimedia Commons</a>, sous licence libre. Elles ont été redimensionnées ; les schémas sont dessinés pour l'application.</p>
<ul>{lignes}</ul>
'''


def page_a_propos():
    return gabarit('a-propos.html', "À propos", "Pourquoi EquiTools - Galop existe et ce qu'il fait.", '''
<h1>À propos d'EquiTools - Galop</h1>
<p>EquiTools - Galop est né d'un besoin simple : réviser la théorie des Galops 1 à 7 quelques minutes par jour, même sans avoir les manuels sous la main. L'application fait partie de la gamme EquiTools, avec <a href="https://equi-tools-dressage.vercel.app">EquiTools - Dressage</a>.</p>
<h2>Ce que fait l'application</h2>
<ul>
<li>Des quiz de 20 questions par Galop, plus difficiles d'un Galop à l'autre, avec une correction expliquée à chaque réponse.</li>
<li>Des questions variées : choix multiples, vrai ou faux, étapes à remettre dans l'ordre, questions sur une carrière avec toutes ses lettres, et figures de manège à dessiner au doigt.</li>
<li>Des questions qui changent chaque semaine, pour ne jamais refaire deux fois le même quiz.</li>
<li>Près de 150 fiches de révision complètes, illustrées de schémas et de photos, et près de 700 questions, pour pouvoir réviser sans les livres.</li>
<li>Des questions sur schéma : toucher une partie du cheval, nommer un repère, reconnaître une robe, une marque, un obstacle ou un aplomb.</li>
<li>Un examen blanc, un lexique de plus de 100 mots et un programme du jour jusqu'à la date de ton examen.</li>
<li>Une progression par domaine (connaissance du cheval, soins, pratique à pied, pratique à cheval, connaissances générales).</li>
</ul>
<h2>Notre approche</h2>
<p>Pas de publicité, pas de mesure d'audience. On peut essayer sans compte grâce au quiz découverte ; un compte gratuit donne accès aux vrais quiz et permet de reprendre un quiz sur un autre appareil. L'application est pensée pour le téléphone, celui qu'on a dans la poche à l'écurie.</p>
<h2>Limites</h2>
<p>EquiTools - Galop est une aide à la révision. Il ne remplace ni un enseignant ni le programme officiel de la Fédération française d'équitation, à laquelle l'application n'est pas affiliée. Les Galops se passent et se valident au club. Les questions sont relues progressivement : si tu repères une erreur, <a href="contact.html">dis-le nous</a>.</p>
''' + credits_photos())


# ---------------------------------------------------------------------------
# Guide d'utilisation
# ---------------------------------------------------------------------------


def page_guide():
    corps = '''
<h1>Guide d'utilisation</h1>
<p class="sommaire"><a href="#commencer">Commencer</a> · <a href="#offres">Offres</a> · <a href="#quiz">Les quiz</a> · <a href="#questions">Types de questions</a> · <a href="#dessin">Dessiner une figure</a> · <a href="#examen">Examen blanc</a> · <a href="#defi">Défi chrono</a> · <a href="#cartes">Cartes</a> · <a href="#fiches">Fiches</a> · <a href="#objectif">Objectif et série</a> · <a href="#progression">Progression</a> · <a href="#affichage">Affichage et hors ligne</a> · <a href="#compte">Compte</a> · <a href="#faq">Questions fréquentes</a></p>

<h2 id="commencer">Commencer</h2>
<ol>
<li>Au premier lancement, indique ta tranche d'âge (moins de 15 ans, ou 15 ans et plus). Ton âge exact n'est jamais demandé.</li>
<li>Choisis le Galop que tu prépares, de 1 à 7. Tu peux en changer à tout moment en haut de l'accueil.</li>
<li>Sans compte, lance le <strong>quiz découverte</strong> : 10 questions pour essayer, toujours les mêmes.</li>
<li>Pour les vrais quiz, crée un compte gratuit (« Créer un compte » ou l'icône en haut à droite).</li>
</ol>
<p class="note">Sur un téléphone, tu peux ajouter le site à l'écran d'accueil (menu du navigateur, « Ajouter à l'écran d'accueil ») pour l'ouvrir comme une application.</p>

<h2 id="offres">Les offres</h2>
<table>
<tr><th></th><th>Gratuit</th><th>Medium</th><th>Premium</th></tr>
<tr><td>Quiz par Galop et par mois</td><td>1</td><td>3</td><td>illimités</td></tr>
<tr><td>Fiches par Galop</td><td>5</td><td>12</td><td>toutes</td></tr>
<tr><td>Examen blanc</td><td>—</td><td>oui (compte comme un quiz)</td><td>oui</td></tr>
<tr><td>Révision du jour</td><td>—</td><td>—</td><td>oui</td></tr>
<tr><td>Prix</td><td>0 €</td><td>1,99 €/mois ou 19,90 €/an</td><td>3,99 €/mois ou 39,90 €/an</td></tr>
</table>
<p>Les quiz du mois reviennent le 1er de chaque mois. Pour changer d'offre : bouton de l'offre en haut à droite de l'accueil, puis « Choisir ». Le paiement se fait sur la page sécurisée de Stripe, où tu peux aussi saisir un code promotionnel. Détails dans les <a href="conditions-de-vente.html">conditions de vente</a>.</p>

<h2 id="quiz">Les quiz</h2>
<ul>
<li>Un quiz compte <strong>20 questions</strong> du Galop choisi. La correction s'affiche dès que tu réponds, avec une explication ; tu ne peux pas changer d'avis.</li>
<li>Un quiz est <strong>décompté dès ta première réponse</strong>. Si tu t'arrêtes en route, tu le <strong>reprends à la question suivante</strong>, sur n'importe quel appareil connecté à ton compte : le bouton devient « Reprendre le quiz ». Le reprendre ne coûte pas un nouveau quiz.</li>
<li>« Abandonner ce quiz » te laisse en lancer un autre, mais le quiz abandonné reste compté dans le mois.</li>
<li><strong>Chaque lundi, une nouvelle série</strong> : les formulations, les questions sur la carrière et les figures à dessiner changent. Les questions que tu n'as jamais vues passent en premier.</li>
<li>Les réponses proposées sont tirées au hasard à chaque quiz parmi plusieurs pièges possibles.</li>
<li>Premium : la <strong>révision du jour</strong> te repose les questions ratées au bon moment (le lendemain, puis à 3, 7 et 15 jours). Elle ne compte pas comme un quiz.</li>
</ul>

<h2 id="questions">Les types de questions</h2>
<dl class="lexique">
<dt>Choix multiples</dt><dd>Une seule bonne réponse parmi quatre.</dd>
<dt>Vrai ou faux</dt><dd>Une affirmation à juger.</dd>
<dt>Remettre dans l'ordre</dt><dd>Fais glisser les étapes (par exemple pour seller ou panser) dans le bon ordre, puis valide.</dd>
<dt>Questions de carrière</dt><dd>Un schéma de carrière de 20 × 60 m avec toutes ses lettres (K V E S H, F P B R M, la ligne du milieu D L X I G). Une lettre est cachée ou un tracé est montré : retrouve la bonne lettre. Voir <a href="lettres-carriere.html">les lettres de la carrière</a>.</dd>
<dt>Figures à dessiner</dt><dd>Trace la figure demandée au doigt sur la carrière. Voir ci-dessous.</dd>
<dt>Touche le schéma</dt><dd>« Touche le garrot », « touche la fourchette »… Touche la bonne partie du cheval, du pied, de la selle ou du filet ; à la correction, la bonne zone s'affiche en vert.</dd>
<dt>Nommer une partie</dt><dd>Un point « ? » est placé sur un schéma : choisis le nom de la partie marquée.</dd>
<dt>Schémas et photos</dt><dd>Robes, marques blanches, obstacles, aplombs : reconnais ce que montre le dessin ou la photo. Les photos viennent de Wikimedia Commons, sous licence libre ; leur auteur est indiqué dessous.</dd>
</dl>

<h2 id="dessin">Dessiner une figure</h2>
<ol>
<li>Lis la consigne : figure, taille, lettre de départ (mise en valeur sur le schéma) et main.</li>
<li>Pose le doigt (ou la souris) sur la lettre de départ et trace <strong>d'un seul trait</strong>, dans le sens où le cheval avance. « Effacer » recommence.</li>
<li>Touche « Valider » : le tracé attendu s'affiche en doré par-dessus le tien, avec un pourcentage de précision et un conseil.</li>
</ol>
<p>La précision compare ton trait au tracé attendu, point par point, du début à la fin : partir de la mauvaise lettre ou tourner à l'autre main donne donc un mauvais score, même si la forme est juste. À 1 m d'écart moyen ou moins, c'est 100 % ; la figure est réussie jusqu'à 2,5 m d'écart moyen (70 %) ; au-delà de 6 m, c'est 0 %. Un trait de moins d'un tiers de la longueur de la figure n'est pas noté. Les figures sont expliquées une par une dans <a href="figures.html">les figures de manège</a>.</p>

<h2 id="examen">L'examen blanc (Medium et Premium)</h2>
<p>30 questions de tous les domaines du programme, dans les proportions de l'examen, sans figure à dessiner. Contrairement aux quiz, <strong>la correction n'arrive qu'à la fin</strong>, comme le jour J : tu obtiens ta note sur 20 (réussi à partir de 12), le détail par domaine et la correction de chaque question. L'examen blanc compte comme un quiz du mois et se reprend s'il est interrompu.</p>

<h2 id="defi">Le défi chrono</h2>
<p>10 questions rapides en 100 secondes : la correction s'affiche un instant, puis la question suivante arrive. 10 points par bonne réponse, et un bonus de temps si tu termines avant la fin. Ton record est gardé pour chaque Galop. Le défi compte comme un quiz du mois (illimité en Premium).</p>

<h2 id="cartes">Les cartes de révision</h2>
<p>Deux paquets : le <strong>lexique</strong> (un mot, sa définition) et les <strong>parties du cheval et du matériel</strong> (un repère sur un schéma, son nom). Retourne la carte, puis dis si tu savais. Les cartes sues reviennent de plus en plus tard (le lendemain, puis 3, 7 et 15 jours après) ; celles que tu rates reviennent dans la séance. Gratuites pour tous.</p>

<h2 id="fiches">Les fiches de révision</h2>
<p>Chaque Galop a 21 ou 22 fiches, classées par domaine. Les fiches marquées d'un cadenas s'ouvrent avec une offre supérieure (5 fiches en Gratuit, 12 en Medium, toutes en Premium). Le sommaire de chaque Galop est sur la page <a href="galops.html">Les Galops</a>.</p>
<p>Chaque fiche est organisée en parties, avec les mots importants en gras, les procédures en étapes numérotées, un encadré <strong>« À retenir »</strong> qui résume l'essentiel pour l'examen et, quand c'est utile, un encadré <strong>« Sécurité »</strong>. Les fiches reprennent tout ce que demandent les quiz : si tu te trompes à une question, le bouton <strong>« Revoir la fiche »</strong> de la correction ouvre directement la fiche qui l'explique.</p>
<ul>
<li>Les fiches contiennent des <strong>schémas</strong> (parties du cheval, pied, selle, filet, robes, marques, obstacles, aplombs), des <strong>photos</strong> et la carrière avec ses lettres. Touche un schéma pour l'agrandir.</li>
<li>Une fiche ouverte est marquée <strong>lue</strong> ; l'étoile l'ajoute à tes <strong>favoris</strong>. Les filtres « À lire » et « Favoris » t'aident à t'organiser.</li>
<li>Le <strong>haut-parleur</strong> lit la fiche à voix haute (synthèse vocale de ton appareil).</li>
<li>La <strong>loupe</strong> cherche un mot dans toutes les fiches des sept Galops et dans le lexique.</li>
<li>Le <strong>lexique</strong> (menu ⋮) explique plus de 100 mots du vocabulaire équestre, avec le Galop où ils apparaissent.</li>
</ul>

<h2 id="objectif">Ton objectif et ta série</h2>
<p>En haut de l'accueil, indique la <strong>date de ton examen</strong> : l'application affiche le compte à rebours (J-30…) et un <strong>programme du jour</strong> : la fiche à lire en priorité (dans le domaine où tu as le moins bon taux), le quiz du jour s'il t'en reste, et la révision du jour en Premium. Chaque jour où tu termines un quiz, lis une fiche ou révises des cartes allonge ta <strong>série</strong> de jours de révision. Des <strong>badges</strong> récompensent tes séries (7, 30 et 100 jours), ton premier examen blanc, un examen réussi, un 20/20 et 50 fiches lues.</p>

<h2 id="progression">Ta progression</h2>
<p>« Ma progression » montre ta série, tes jours de révision de la semaine, le nombre de fiches lues et ton taux de bonnes réponses par domaine pour le Galop choisi, à partir de tes réponses récentes. Elle est enregistrée sur ton appareil.</p>

<h2 id="affichage">Affichage et hors ligne</h2>
<ul>
<li>Menu ⋮, « Réglages » : thème clair, sombre ou automatique (selon ton téléphone), taille du texte et, dans l'application Android et iPhone, un <strong>rappel quotidien</strong> à l'heure de ton choix.</li>
<li>« Sauvegarder ma progression » (dans les Réglages) copie ta progression pour la retrouver sur un autre appareil.</li>
<li>Avec un lecteur d'écran, les questions « Touche le schéma » proposent aussi les réponses en liste.</li>
<li>Une fois ouverte, l'application web garde ses fichiers : <strong>les fiches restent lisibles sans réseau</strong>. Les quiz, eux, ont besoin d'une connexion (ils sont comptés par le serveur).</li>
</ul>

<h2 id="compte">Ton compte</h2>
<ul>
<li>Un compte EquiTools - Galop est propre à cette application : il est distinct de ceux d'EquiTools - Dressage ou du GPS, et chaque application a son propre abonnement.</li>
<li>Moins de 15 ans : un parent doit donner son accord à l'inscription, et prendre l'abonnement s'il y en a un.</li>
<li>Mot de passe oublié : « Mot de passe oublié ? » sur l'écran de connexion, un lien t'est envoyé par e-mail.</li>
<li>Changer d'offre ou résilier : « Mon compte », puis « Gérer mon abonnement ».</li>
<li>Supprimer ton compte : voir <a href="suppression-compte.html">Supprimer mon compte</a>.</li>
</ul>

<h2 id="faq">Questions fréquentes</h2>
<dl class="lexique">
<dt>Pourquoi je ne peux plus lancer de quiz ?</dt><dd>Tu as fait les quiz du mois de ton offre pour ce Galop. Ils reviennent le 1er du mois ; tu peux aussi réviser les fiches, ou passer à une offre supérieure.</dd>
<dt>J'ai fermé l'application au milieu d'un quiz.</dt><dd>Reconnecte-toi : « Reprendre le quiz » t'amène à la question suivante, même sur un autre appareil.</dd>
<dt>J'ai payé mais mon offre n'a pas changé.</dt><dd>L'offre change dès que Stripe confirme le paiement, en général en quelques secondes. Recharge la page ; si rien ne change après quelques minutes, <a href="contact.html">écris-nous</a> avec l'adresse e-mail du compte.</dd>
<dt>Une réponse me paraît fausse.</dt><dd>Les questions sont relues progressivement ; <a href="contact.html">signale-la</a> en indiquant le Galop et le début de l'énoncé.</dd>
<dt>L'application remplace-t-elle l'examen ?</dt><dd>Non : elle prépare la théorie. Les Galops se passent au club, avec un enseignant.</dd>
</dl>
'''
    return gabarit('guide.html', "Guide d'utilisation", "Comment utiliser EquiTools - Galop : quiz, figures à dessiner, fiches, offres et compte.", corps)


# ---------------------------------------------------------------------------
# Les Galops (sommaire des fiches de l'app)
# ---------------------------------------------------------------------------

DOMAINES = [
    ('connaissance_cheval', 'Connaissance du cheval'),
    ('soins_cheval', "S'occuper du cheval"),
    ('pratique_a_pied', 'Pratique à pied'),
    ('pratique_a_cheval', 'Pratique à cheval'),
    ('connaissances_generales', 'Connaissances générales'),
]


def page_galops():
    blocs = []
    sommaire = ' · '.join(f'<a href="#galop{n}">Galop {n}</a>' for n in range(1, 8))
    for n in range(1, 8):
        d = json.load(open(os.path.join(RACINE, 'assets', 'contenu', f'galop{n}.json'), encoding='utf-8'))
        nb_q = len(d['questions'])
        lignes = []
        for code, libelle in DOMAINES:
            fiches = sorted((f for f in d['fiches'] if f['domaine'] == code), key=lambda f: f.get('rang', 0))
            if fiches:
                lignes.append(f'<tr><td>{libelle}</td><td>{" · ".join(e(f["titre"]) for f in fiches)}</td></tr>')
        blocs.append(f'''<h2 id="galop{n}">Galop {n}</h2>
<p>{len(d["fiches"])} fiches et {nb_q} questions écrites, plus les questions de carrière et les figures à dessiner renouvelées chaque semaine.</p>
<table><tr><th>Domaine</th><th>Fiches de révision</th></tr>
{"".join(lignes)}
</table>''')
    corps = f'''
<h1>Les Galops 1 à 7</h1>
<p>Les Galops sont les diplômes fédéraux du cavalier, du Galop 1 (premiers pas : approcher le cheval, le panser, marcher au pas et au trot) au Galop 7 (cavalier confirmé, capable de travailler un cheval sur le plat et à l'obstacle). Chaque Galop se compose d'une partie pratique et d'une partie théorique, évaluées au club par un enseignant.</p>
<p>EquiTools - Galop aide à réviser la <strong>théorie</strong>. Les questions deviennent plus exigeantes d'un Galop à l'autre, et chaque Galop reprend les connaissances des précédents. Voici, Galop par Galop, les fiches de révision de l'application (les questions portent sur les mêmes sujets).</p>
<p class="note">Programme indicatif, établi d'après les contenus de l'application. La référence reste le programme officiel de la Fédération française d'équitation, à laquelle l'application n'est pas affiliée.</p>
<p class="sommaire">{sommaire}</p>
{"".join(blocs)}
'''
    return gabarit('galops.html', 'Les Galops 1 à 7', "Ce que l'on révise pour chaque Galop de cavalier, du Galop 1 au Galop 7.", corps)


# ---------------------------------------------------------------------------
# Les lettres de la carrière
# ---------------------------------------------------------------------------


def page_lettres():
    diag = mf.fig_ligne(['K', 'X', 'M'])
    carriere60 = svg_carriere([], 60, legende='Carrière de 20 × 60 m : C en haut, A en bas (entrée).')
    carriere40 = svg_carriere([], 40, legende='Carrière de 20 × 40 m avec les 17 lettres, comme dans EquiTools.')
    officielle40 = svg_carriere([], 40, lettres=['A', 'K', 'E', 'H', 'C', 'M', 'B', 'F', 'X'],
                                legende='Carrière de 20 × 40 m officielle : 8 lettres et le point X.')
    diagonale = svg_carriere([(diag, OR, False)], 60, surligner=['K', 'M'], legende='Grande diagonale de K à M, en passant par X.')
    corps = f'''
<h1>Les lettres de la carrière</h1>
<p>Les lettres placées autour de la carrière servent de repères pour annoncer et réussir les figures : « en B, cercle de 20 m », « changement de main de K à M »… Les connaître par cœur est indispensable dès le Galop 1 et c'est l'objet de nombreuses questions de l'application.</p>

<h2>La carrière de 20 × 60 m</h2>
{carriere60}
<p>En entrant par <strong>A</strong> et en regardant vers <strong>C</strong> :</p>
<table>
<tr><th>Côté</th><th>Lettres, de A vers C</th></tr>
<tr><td>Grand côté de gauche</td><td>K · V · E · S · H</td></tr>
<tr><td>Grand côté de droite</td><td>F · P · B · R · M</td></tr>
<tr><td>Ligne du milieu</td><td>D · L · X · I · G (points non marqués au sol)</td></tr>
</table>
<ul>
<li>Les lettres de coin (K, F, H, M) sont à <strong>6 m</strong> des petits côtés ; ensuite les lettres se suivent tous les <strong>12 m</strong>.</li>
<li>Les lettres vont par paires face à face : <strong>K-F, V-P, E-B, S-R, H-M</strong>, et A-C aux deux bouts.</li>
<li>Chaque point de la ligne du milieu est à hauteur d'une paire : D (K-F), L (V-P), X (E-B), I (S-R), G (H-M).</li>
<li><strong>X</strong> est le centre de la carrière, à 30 m de A et à 10 m de chaque grand côté.</li>
<li>En reprise de dressage, on entre par A et le juge principal est placé derrière C.</li>
</ul>

<h2>Les distances à connaître</h2>
<table>
<tr><th>Entre</th><th>Distance</th></tr>
<tr><td>Petit côté et lettre de coin (K, F, H, M)</td><td>6 m</td></tr>
<tr><td>A et le coin de la carrière</td><td>10 m (la moitié de la largeur)</td></tr>
<tr><td>Deux lettres voisines d'un grand côté (K-V, V-E…)</td><td>12 m</td></tr>
<tr><td>A et X</td><td>30 m</td></tr>
<tr><td>E et B (largeur)</td><td>20 m</td></tr>
<tr><td>A et C (longueur)</td><td>60 m</td></tr>
</table>

<h2>La carrière de 20 × 40 m</h2>
{officielle40}
<p>Dans une carrière officielle de 20 × 40 m, il n'y a que <strong>8 lettres</strong> : A, K, E, H, C, M, B, F, et le point X au centre. Les lettres de coin sont à 6 m des petits côtés et E et B sont au milieu des grands côtés, à 20 m de A.</p>
{carriere40}
<p>Dans EquiTools, pour garder les mêmes repères partout, la carrière de 20 × 40 m porte toutes les lettres, espacées de 7 m. Les questions de l'application utilisent la carrière de 20 × 60 m.</p>

<h2>S'entraîner</h2>
{diagonale}
<p>Une fois les lettres connues, entraîne-toi à placer les figures : la grande diagonale relie deux coins opposés en passant par X (K-X-M, F-X-H…). Toutes les figures sont expliquées dans <a href="figures.html">les figures de manège</a>, et l'application te pose des questions de carrière chaque semaine.</p>
'''
    return gabarit('lettres-carriere.html', 'Les lettres de la carrière', "Les lettres de la carrière de 20 × 60 m et de 20 × 40 m, leurs positions et les distances à connaître pour les Galops.", corps)


# ---------------------------------------------------------------------------
# Les figures de manège
# ---------------------------------------------------------------------------

FIGURES = [
    ('figure-cercle-volte.html', 'Cercle et volte', 'Tourner en rond, à une main, sur un cercle de 20 m ou une volte de 6 à 10 m.'),
    ('figure-changements-de-main.html', 'Changements de main', 'Diagonales, doubler, ligne du milieu : traverser la carrière en ligne droite.'),
    ('figure-demi-volte.html', 'Demi-volte', 'Demi-cercle puis oblique pour revenir sur la piste à l’autre main.'),
    ('figure-demi-volte-renversee.html', 'Demi-volte renversée', 'Oblique puis demi-cercle pour revenir sur la piste à l’autre main.'),
    ('figure-serpentine.html', 'Serpentine', 'Des boucles d’un petit côté à l’autre, en changeant de main à chaque passage de la ligne du milieu.'),
]


def menu_figures(actuelle=None):
    return '<p class="sommaire">' + ' · '.join(
        (f'<strong>{t}</strong>' if f == actuelle else f'<a href="{f}">{t}</a>') for f, t, _ in FIGURES) + '</p>'


def page_figures():
    cercle = mf.fig_cercle('A', 20, 'gauche')
    volte = mf.fig_cercle('E', 10, 'gauche')
    dv = mf.fig_dv('B', 10, 'gauche')
    serp = mf.fig_serp(3, True, 'gauche')
    cartes = ''.join(f'<h2><a href="{f}">{t}</a></h2><p>{d}</p>' for f, t, d in FIGURES)
    corps = f'''
<h1>Les figures de manège</h1>
<p>Les figures de manège sont les tracés que l'on fait dans la carrière : cercles, voltes, changements de main, serpentines… On les annonce avec les lettres de la carrière (« en E, volte de 10 m à main gauche »). Bien les tracer, c'est savoir où regarder, quand préparer son cheval et comment l'incurver.</p>
<p>Dans l'application, des questions te demandent de <strong>dessiner</strong> ces figures au doigt. Les schémas de ces pages sont tracés avec le même moteur que l'application (repris d'EquiTools - Dressage) : ce sont exactement les tracés attendus. Le point marque le départ, la flèche le sens.</p>
{svg_carriere([(cercle, OR, False), (volte, VERT, False)], 60, surligner=['A', 'E'], legende='Cercle de 20 m en A (doré) et volte de 10 m en E (vert), à main gauche.')}
{cartes}
<h2>Main à gauche, main à droite</h2>
<p>On est <strong>à main gauche</strong> quand l'intérieur de la carrière est à gauche du cavalier : vu du dessus, on tourne dans le sens inverse des aiguilles d'une montre. <strong>À main droite</strong>, l'intérieur est à droite et on tourne dans le sens des aiguilles d'une montre. Sur une figure courbe, le cheval doit être incurvé (« plié ») du côté de l'intérieur de la courbe.</p>
{svg_carriere([(dv, OR, False), (serp, CHARBON, True)], 60, surligner=['B', 'A', 'C'], legende='Demi-volte de 10 m en B, à main gauche (doré), et serpentine de 3 boucles de A à C (pointillés).')}
<p>Pour reconnaître les lettres, voir <a href="lettres-carriere.html">les lettres de la carrière</a>.</p>
'''
    return gabarit('figures.html', 'Les figures de manège', "Les figures de manège des Galops expliquées et dessinées : cercle, volte, changements de main, demi-volte, demi-volte renversée, serpentine.", corps)


def page_figure(fichier, titre, description, schemas, texte):
    corps = f'''
<h1>{titre}</h1>
{menu_figures(fichier)}
{schemas}
{texte}
<p class="note">Dans l'application, cette figure fait partie des questions à dessiner : trace-la d'un seul trait depuis la lettre de départ, puis compare avec le tracé doré. <a href="guide.html#dessin">Comment est calculée la précision</a>.</p>
'''
    return gabarit(fichier, titre, description, corps)


def pages_figures():
    pages = {}
    c20 = mf.fig_cercle('A', 20, 'gauche')
    cE = mf.fig_cercle('B', 20, 'droite')
    v10 = mf.fig_cercle('E', 10, 'gauche')
    v8 = mf.fig_cercle('B', 8, 'droite')
    vX = mf.fig_cercle('X', 10, 'gauche')
    pages['figure-cercle-volte.html'] = page_figure(
        'figure-cercle-volte.html', 'Cercle et volte', FIGURES[0][2],
        svg_carriere([(c20, OR, False), (v10, VERT, False)], 60, surligner=['A', 'E'],
                     legende='Cercle de 20 m en A et volte de 10 m en E, à main gauche.')
        + svg_carriere([(cE, OR, False), (v8, VERT, False), (vX, CHARBON, True)], 60, surligner=['B', 'X'],
                       legende='Cercle de 20 m en B et volte de 8 m en B, à main droite ; volte de 10 m en X à main gauche, en venant de A (pointillés).'),
        '''
<h2>Le cercle</h2>
<p>Le <strong>cercle</strong> se fait sur toute la largeur de la carrière : <strong>20 m</strong> de diamètre. Partant d'une lettre de la piste, il touche le grand côté d'en face. En A ou en C, un cercle de 20 m touche les deux grands côtés et le petit côté ; en E ou en B, il passe par X et touche l'autre grand côté.</p>
<h2>La volte</h2>
<p>La <strong>volte</strong> est un petit cercle, de <strong>6, 8 ou 10 m</strong> de diamètre. Plus elle est petite, plus elle demande d'équilibre et d'incurvation. Une volte de 10 m partie d'une lettre d'un grand côté s'arrête à la ligne du milieu.</p>
<h2>Sur la ligne du milieu</h2>
<p>Annoncée sur la ligne du milieu (« en X, volte de 10 m à gauche »), la lettre est <strong>sur</strong> le cercle : la volte part de X, va toucher la piste du côté de la main, et revient à X. Elle ne dépasse donc pas 10 m.</p>
<h2>Comment la réussir</h2>
<ul>
<li><strong>Regarder</strong> où l'on va, un quart de cercle à l'avance.</li>
<li><strong>Incurver</strong> le cheval du côté intérieur : rêne d'ouverture ou d'appui, jambe intérieure à la sangle, jambe extérieure un peu en arrière pour empêcher les hanches de s'échapper.</li>
<li>Garder la <strong>même cadence</strong> et le même rayon tout du long : une figure ronde, pas un œuf ni une poire.</li>
<li>Revenir exactement à la lettre de départ.</li>
</ul>
<h2>Erreurs fréquentes</h2>
<ul><li>Cercle « ovale » qui longe la piste trop longtemps.</li><li>Cheval qui rentre l'épaule intérieure (le cercle rétrécit) ou qui part sur l'épaule extérieure (il s'agrandit).</li><li>Ne pas revenir sur la lettre.</li></ul>
''')

    gd = mf.fig_ligne(['K', 'X', 'M'])
    gd2 = mf.fig_ligne(['F', 'X', 'H'])
    larg = mf.fig_ligne(['E', 'B'])
    milieu = mf.fig_ligne(['A', 'D', 'L', 'X', 'I', 'G', 'C'])
    pages['figure-changements-de-main.html'] = page_figure(
        'figure-changements-de-main.html', 'Changements de main', FIGURES[1][2],
        svg_carriere([(gd, OR, False), (gd2, VERT, False)], 60, surligner=['K', 'M', 'F', 'H'],
                     legende='Grandes diagonales : de K à M (doré) et de F à H (vert), par X.')
        + svg_carriere([(larg, OR, False), (milieu, CHARBON, True)], 60, surligner=['E', 'B'],
                       legende='Doubler dans la largeur de E à B (doré) ; doubler dans la longueur, de A à C par la ligne du milieu (pointillés).'),
        '''
<p>Changer de main, c'est passer de main à gauche à main à droite (ou l'inverse). On le fait régulièrement pour travailler le cheval des deux côtés. Les figures ci-dessous changent de main, sauf le doubler, qui ne change de main que si on le demande.</p>
<h2>Par la diagonale</h2>
<p>La <strong>grande diagonale</strong> relie deux lettres de coin opposées en passant par X : <strong>K-X-M, M-X-K, F-X-H, H-X-F</strong>. On quitte la piste juste après le coin, on va droit sur X puis sur la lettre d'arrivée, et on reprend la piste à l'autre main. Il existe aussi des <strong>demi-diagonales</strong>, plus courtes (par exemple de K à B).</p>
<h2>En doublant</h2>
<p><strong>Doubler dans la largeur</strong>, c'est traverser la carrière en ligne droite entre deux lettres qui se font face (V-P, E-B, S-R). En doublant, on <strong>reste à la même main</strong> : en arrivant sur l'autre grand côté, on tourne du même côté qu'au départ. Pour <strong>changer de main en doublant</strong>, on tourne de l'autre côté en arrivant. <strong>Doubler dans la longueur</strong>, c'est suivre la ligne du milieu de A à C (ou de C à A), puis tourner à la main voulue en arrivant.</p>
<h2>Par une demi-volte</h2>
<p>La <a href="figure-demi-volte.html">demi-volte</a> et la <a href="figure-demi-volte-renversee.html">demi-volte renversée</a> changent aussi de main, sur une plus petite distance.</p>
<h2>Comment le réussir</h2>
<ul>
<li>Préparer le tournant avant la lettre de départ, et viser la lettre d'arrivée dès qu'on a quitté la piste.</li>
<li>Rester <strong>droit</strong> sur la ligne : le cheval ne doit pas « tomber » vers la piste.</li>
<li>Changer l'incurvation (et au trot enlevé, le <strong>diagonal</strong>) en passant sur la ligne du milieu ou en reprenant la piste.</li>
</ul>
''')

    dvg = mf.fig_dv('B', 10, 'gauche')
    dvd = mf.fig_dv('E', 8, 'droite')
    pages['figure-demi-volte.html'] = page_figure(
        'figure-demi-volte.html', 'Demi-volte', FIGURES[2][2],
        svg_carriere([(dvg, OR, False), (dvd, VERT, False)], 60, surligner=['B', 'E'],
                     legende='Demi-volte de 10 m en B à main gauche (doré) et de 8 m en E à main droite (vert).'),
        '''
<p>La <strong>demi-volte</strong> est une moitié de volte suivie d'une oblique qui ramène sur la piste. Elle sert à <strong>changer de main</strong> sur peu de place.</p>
<h2>Le tracé</h2>
<ol>
<li>À la lettre, on quitte la piste sur une demi-volte (6, 8 ou 10 m).</li>
<li>Arrivé au bout du demi-cercle, le cheval regarde en sens inverse.</li>
<li>On revient en oblique, en ligne droite, rejoindre la piste <strong>derrière</strong> la lettre de départ, à l'autre main.</li>
</ol>
<p>Dans l'application, l'oblique rejoint la piste à une distance égale au diamètre de la demi-volte.</p>
<h2>Comment la réussir</h2>
<ul><li>Incurver le cheval sur le demi-cercle comme sur une volte.</li><li>Le redresser au début de l'oblique, puis changer d'incurvation juste avant de reprendre la piste.</li><li>Rejoindre la piste en douceur, sans couper le coin ni arriver à angle droit.</li></ul>
''')

    rvg = mf.fig_dv('B', 10, 'gauche', True)
    rvd = mf.fig_dv('E', 8, 'droite', True)
    pages['figure-demi-volte-renversee.html'] = page_figure(
        'figure-demi-volte-renversee.html', 'Demi-volte renversée', FIGURES[3][2],
        svg_carriere([(rvg, OR, False), (rvd, VERT, False)], 60, surligner=['B', 'E'],
                     legende='Demi-volte renversée de 10 m à partir de B à main gauche (doré) et de 8 m à partir de E à main droite (vert).'),
        '''
<p>La <strong>demi-volte renversée</strong> est l'inverse de la <a href="figure-demi-volte.html">demi-volte</a> : <strong>l'oblique d'abord, le demi-cercle ensuite</strong>. Elle change aussi de main.</p>
<h2>Le tracé</h2>
<ol>
<li>À la lettre, on quitte la piste en oblique, vers l'intérieur et vers l'avant.</li>
<li>On décrit un demi-cercle qui ramène sur la piste, à l'autre main, <strong>devant</strong> la lettre de départ.</li>
</ol>
<h2>Comment la réussir</h2>
<ul><li>Bien préparer le demi-cercle à la fin de l'oblique : c'est là qu'on change d'incurvation.</li><li>Garder la même taille de demi-cercle que pour une demi-volte classique.</li><li>Ne pas confondre avec la demi-volte : se demander « est-ce que je tourne tout de suite ? » Si oui, c'est une demi-volte ; si on part d'abord en ligne droite, c'est une renversée.</li></ul>
''')

    s3 = mf.fig_serp(3, True, 'gauche')
    s4 = mf.fig_serp(4, False, 'droite')
    pages['figure-serpentine.html'] = page_figure(
        'figure-serpentine.html', 'Serpentine', FIGURES[4][2],
        svg_carriere([(s3, OR, False)], 60, surligner=['A', 'C'],
                     legende='Serpentine de 3 boucles de A à C, en commençant à main gauche.')
        + svg_carriere([(s4, VERT, False)], 60, surligner=['A', 'C'],
                       legende='Serpentine de 4 boucles de C à A, en commençant à main droite.'),
        '''
<p>La <strong>serpentine</strong> enchaîne des boucles d'un petit côté à l'autre. Chaque boucle touche un grand côté ; entre deux boucles, on traverse la ligne du milieu.</p>
<h2>Le tracé</h2>
<ul>
<li>Le nombre de boucles (3, 4 ou 5 dans une carrière de 20 × 60 m) partage la longueur en parts égales : avec 3 boucles, chacune occupe 20 m ; avec 4 boucles, 15 m.</li>
<li>Chaque boucle va toucher la piste puis revient vers l'autre côté.</li>
<li>On traverse la ligne du milieu <strong>perpendiculairement</strong>, c'est-à-dire bien droit, d'un grand côté vers l'autre.</li>
</ul>
<h2>Comment la réussir</h2>
<ul><li>À chaque passage de la ligne du milieu, <strong>changer de main et d'incurvation</strong> (et au trot enlevé, de diagonal).</li><li>Faire des boucles de même taille : compter les lettres pour savoir où toucher la piste.</li><li>Garder la cadence d'une boucle à l'autre.</li></ul>
''')
    return pages


# ---------------------------------------------------------------------------
# Lexique
# ---------------------------------------------------------------------------

LEXIQUE = [
    ('Aides', "Moyens qu'utilise le cavalier pour communiquer avec le cheval. Aides naturelles : jambes, mains (par les rênes), assiette, voix. Aides artificielles : cravache, éperons."),
    ('Allures', "Façons de se déplacer du cheval. Les trois allures naturelles sont le pas (4 temps), le trot (2 temps, par diagonaux) et le galop (3 temps, suivi d'un temps de suspension)."),
    ('Appuyer', "Mouvement de deux pistes où le cheval avance en se déplaçant de côté, incurvé dans la direction où il va."),
    ('Arrêt', "Transition vers l'immobilité : le cheval s'arrête droit, d'aplomb sur ses quatre membres, et reste immobile."),
    ('Assiette', "Façon d'être assis sur le cheval : liant, équilibre et stabilité du bassin."),
    ('Bride', "Embouchure double (mors de bride et filet) utilisée pour le travail des chevaux et cavaliers avancés."),
    ('Cadence', "Régularité et rythme bien marqué d'une allure."),
    ('Changement de main', "Passage de main à gauche à main à droite, ou l'inverse. Voir les <a href=\"figure-changements-de-main.html\">changements de main</a>."),
    ('Cession à la jambe', "Mouvement où le cheval se déplace de côté en avançant, en cédant à la pression d'une jambe, presque droit."),
    ('Contre-galop', "Galop volontaire sur le pied extérieur (par exemple galop à droite sur un cercle à main gauche)."),
    ('Diagonal', "Au trot, paire formée d'un antérieur et du postérieur opposé. Au trot enlevé, on se lève sur un diagonal et on en change au changement de main."),
    ('Doubler', "Quitter la piste pour traverser la carrière en ligne droite, dans la largeur ou dans la longueur."),
    ('Encolure', "Partie du cheval entre la tête et le garrot."),
    ('Épaule en dedans', "Mouvement de deux pistes où les épaules du cheval sont amenées vers l'intérieur, le cheval incurvé autour de la jambe intérieure du cavalier."),
    ('Filet', "Embouchure la plus courante, agissant sur la commissure des lèvres."),
    ('Galop à juste', "Galop sur le bon pied : à main droite, le cheval galope à droite (l'antérieur droit va plus loin que le gauche)."),
    ('Garrot', "Saillie à la jonction de l'encolure et du dos ; on mesure la taille du cheval au garrot."),
    ('Grand côté / petit côté', "Les grands côtés de la carrière portent les lettres K V E S H et F P B R M ; les petits côtés, A et C."),
    ('Incurvation', "Courbure régulière du cheval, de la nuque à la queue, du côté de la courbe qu'il suit (on dit aussi « pli »)."),
    ('Jambe intérieure / extérieure', "Celle qui est du côté de l'intérieur ou de l'extérieur de la carrière (ou de la courbe)."),
    ('Ligne du milieu', "Ligne qui relie A et C en passant par D, L, X, I et G."),
    ('Longe', "Corde servant à mener ou attacher le cheval ; travailler en longe, c'est faire tourner le cheval autour de soi au bout d'une longe."),
    ('Main (à gauche, à droite)', "On est à main gauche quand l'intérieur de la carrière est à gauche du cavalier, à main droite quand il est à droite."),
    ('Pansage', "Ensemble des soins de toilette du cheval : étrille, bouchon, brosse douce, cure-pied, peigne…"),
    ('Piste', "Chemin qui longe les côtés de la carrière, au plus près de la lice (la barrière)."),
    ('Rênes (effets de)', "Actions des rênes : rêne d'ouverture, rêne d'appui (ou contraire), rêne directe d'opposition, rêne contraire d'opposition, rêne intermédiaire."),
    ('Robe', "Couleur du pelage et des crins du cheval : alezan, bai, noir, gris, isabelle, pie…"),
    ('Serpentine', "Figure faite de boucles d'un petit côté à l'autre. Voir la <a href=\"figure-serpentine.html\">serpentine</a>."),
    ('Transition', "Passage d'une allure à une autre (transition montante ou descendante) ou changement d'amplitude dans une allure."),
    ('Trot assis / enlevé', "Au trot assis, le cavalier reste assis ; au trot enlevé, il se lève un temps sur deux."),
    ('Volte', "Petit cercle de 6, 8 ou 10 m de diamètre. Voir <a href=\"figure-cercle-volte.html\">cercle et volte</a>."),
    ('X', "Centre de la carrière, au croisement de la ligne du milieu et de la ligne E-B : à 30 m de A et de C, à 10 m de E et de B."),
]


def page_lexique():
    # Même lexique que dans l'application (assets/contenu/lexique.json).
    chemin = os.path.join(RACINE, 'assets', 'contenu', 'lexique.json')
    if os.path.exists(chemin):
        with open(chemin, encoding='utf-8') as f:
            mots = json.load(f)['mots']
    else:
        mots = [{'mot': m, 'definition': d} for m, d in LEXIQUE]

    def entree(m):
        galop = f' <small>(Galop {m["galop"]})</small>' if m.get('galop') else ''
        return f'<dt>{e(m["mot"])}{galop}</dt><dd>{e(m["definition"])}</dd>'

    entrees = ''.join(entree(m) for m in sorted(mots, key=lambda x: x['mot'].lower()))
    corps = f'''
<h1>Lexique équestre</h1>
<p>Les mots qu'on rencontre dans les questions et les fiches de révision, expliqués simplement, avec le Galop où ils apparaissent. Les fiches de l'application vont plus loin, Galop par Galop (voir <a href="galops.html">les Galops</a>).</p>
<dl class="lexique">{entrees}</dl>
'''
    return gabarit('lexique.html', 'Lexique équestre', "Le vocabulaire équestre des Galops expliqué simplement : allures, aides, figures, carrière, soins.", corps)


# ---------------------------------------------------------------------------
# Écriture
# ---------------------------------------------------------------------------

STYLE_SUPPLEMENT = '''
figure.schema svg{max-height:480px}
.sommaire a{white-space:nowrap}
ol li,ul li{margin:4px 0}
'''


def ecrire(nom, texte):
    with open(os.path.join(WEB, nom), 'w', encoding='utf-8') as f:
        f.write(texte)


def main():
    pages = {
        'mentions-legales.html': page_mentions(),
        'confidentialite.html': page_confidentialite(),
        'conditions-de-vente.html': page_cgv(),
        'suppression-compte.html': page_suppression(),
        'contact.html': page_contact(),
        'a-propos.html': page_a_propos(),
        'guide.html': page_guide(),
        'galops.html': page_galops(),
        'lettres-carriere.html': page_lettres(),
        'figures.html': page_figures(),
        'lexique.html': page_lexique(),
        **pages_figures(),
    }
    for nom, texte in pages.items():
        ecrire(nom, texte)
    style = open(os.path.join(os.path.dirname(__file__), 'style_dressage.css'), encoding='utf-8').read()
    ecrire('style.css', style.rstrip() + '\n' + STYLE_SUPPLEMENT.lstrip())
    ecrire('robots.txt', f'User-agent: *\nAllow: /\nSitemap: {SITE}/sitemap.xml\n')
    urls = ['/'] + ['/' + n for n in pages]
    ecrire('sitemap.xml', '<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
           + ''.join(f'<url><loc>{SITE}{u}</loc><lastmod>2026-12-01</lastmod></url>\n' for u in urls) + '</urlset>\n')
    print(f'{len(pages)} pages écrites dans web/, plus style.css, robots.txt et sitemap.xml.')


if __name__ == '__main__':
    main()
    if a_completer():
        print('À compléter avant de vendre en mode réel : ' + ', '.join(a_completer()))
