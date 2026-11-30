import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../comptes/profil_compte.dart';
import '../../data/donnees_locales.dart';
import '../../design/palette.dart';
import '../../domain/offre.dart';
import '../../state/providers.dart';
import '../offres/offres_ecran.dart';

/// Connexion, inscription, ou profil du compte connecté.
class CompteEcran extends ConsumerWidget {
  const CompteEcran({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final service = ref.watch(serviceCompteProvider);
    final compte = ref.watch(compteProvider).valueOrNull;

    return Scaffold(
      appBar: AppBar(title: const Text('Mon compte')),
      body: SafeArea(
        child: !service.disponible
            ? const _Message('Les comptes ne sont pas encore activés sur cette version de l’app.')
            : compte == null
                ? const _ConnexionOuInscription()
                : _Profil(compte: compte),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message(this.texte);

  final String texte;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Text(texte, style: Theme.of(context).textTheme.bodyLarge),
    );
  }
}

/// Affiche une erreur de compte dans une barre en bas de l'écran.
void afficherErreur(BuildContext context, Object erreur) {
  final message = erreur is ErreurCompte ? erreur.message : 'Une erreur est survenue. Réessaie.';
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
}

class _ConnexionOuInscription extends StatefulWidget {
  const _ConnexionOuInscription();

  @override
  State<_ConnexionOuInscription> createState() => _ConnexionOuInscriptionState();
}

class _ConnexionOuInscriptionState extends State<_ConnexionOuInscription> {
  bool _inscription = false;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
      children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Se connecter')),
            ButtonSegment(value: true, label: Text('Créer un compte')),
          ],
          selected: {_inscription},
          onSelectionChanged: (choix) => setState(() => _inscription = choix.first),
        ),
        const SizedBox(height: 24),
        if (_inscription) const _FormulaireInscription() else const _FormulaireConnexion(),
      ],
    );
  }
}

String? _validerEmail(String? valeur) {
  final v = valeur?.trim() ?? '';
  if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(v)) return 'Adresse e-mail invalide';
  return null;
}

String? _validerMotDePasse(String? valeur) {
  if ((valeur ?? '').length < 8) return '8 caractères minimum';
  return null;
}

class _FormulaireConnexion extends ConsumerStatefulWidget {
  const _FormulaireConnexion();

  @override
  ConsumerState<_FormulaireConnexion> createState() => _FormulaireConnexionState();
}

class _FormulaireConnexionState extends ConsumerState<_FormulaireConnexion> {
  final _cle = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _motDePasse = TextEditingController();
  bool _enCours = false;

  @override
  void dispose() {
    _email.dispose();
    _motDePasse.dispose();
    super.dispose();
  }

  Future<void> _connecter() async {
    if (!_cle.currentState!.validate()) return;
    setState(() => _enCours = true);
    try {
      await ref.read(serviceCompteProvider).connecter(email: _email.text, motDePasse: _motDePasse.text);
    } catch (e) {
      if (mounted) afficherErreur(context, e);
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  Future<void> _oublie() async {
    if (_validerEmail(_email.text) != null) {
      afficherErreur(context, const ErreurCompte('Saisis d’abord ton adresse e-mail.'));
      return;
    }
    try {
      await ref.read(serviceCompteProvider).envoyerReinitialisation(_email.text);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Un lien pour choisir un nouveau mot de passe t’a été envoyé.')),
      );
    } catch (e) {
      if (mounted) afficherErreur(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _cle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: const InputDecoration(labelText: 'Adresse e-mail'),
            validator: _validerEmail,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _motDePasse,
            obscureText: true,
            autofillHints: const [AutofillHints.password],
            decoration: const InputDecoration(labelText: 'Mot de passe'),
            validator: _validerMotDePasse,
            onFieldSubmitted: (_) => _connecter(),
          ),
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _enCours ? null : _connecter,
            child: Text(_enCours ? 'Connexion…' : 'Se connecter'),
          ),
          TextButton(onPressed: _oublie, child: const Text('Mot de passe oublié ?')),
        ],
      ),
    );
  }
}

class _FormulaireInscription extends ConsumerStatefulWidget {
  const _FormulaireInscription();

  @override
  ConsumerState<_FormulaireInscription> createState() => _FormulaireInscriptionState();
}

class _FormulaireInscriptionState extends ConsumerState<_FormulaireInscription> {
  final _cle = GlobalKey<FormState>();
  final _pseudo = TextEditingController();
  final _email = TextEditingController();
  final _motDePasse = TextEditingController();
  bool _consentement = false;
  bool _enCours = false;

  @override
  void dispose() {
    _pseudo.dispose();
    _email.dispose();
    _motDePasse.dispose();
    super.dispose();
  }

  Future<void> _inscrire(TrancheAge tranche) async {
    if (!_cle.currentState!.validate()) return;
    final moinsDe15 = tranche == TrancheAge.moinsDe15;
    if (moinsDe15 && !_consentement) {
      afficherErreur(context, const ErreurCompte('L’accord d’un parent est nécessaire pour créer le compte.'));
      return;
    }
    setState(() => _enCours = true);
    try {
      final resultat = await ref.read(serviceCompteProvider).inscrire(
            email: _email.text,
            motDePasse: _motDePasse.text,
            pseudo: _pseudo.text,
            trancheAge: tranche,
            consentementParent: moinsDe15 && _consentement,
          );
      if (!mounted) return;
      if (resultat == ResultatInscription.confirmationEnvoyee) {
        await showDialog<void>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Vérifie ta boîte mail'),
            content: Text(
              'Un lien de confirmation a été envoyé à ${_email.text.trim()}. '
              'Ouvre-le, puis reviens te connecter.',
            ),
            actions: [TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('OK'))],
          ),
        );
      }
    } catch (e) {
      if (mounted) afficherErreur(context, e);
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tranche = ref.watch(trancheAgeProvider) ?? TrancheAge.quinzeEtPlus;
    final moinsDe15 = tranche == TrancheAge.moinsDe15;
    final textes = Theme.of(context).textTheme;

    return Form(
      key: _cle,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (moinsDe15) ...[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: Palette.orPale, borderRadius: BorderRadius.circular(14)),
              child: Text(
                'Tu as moins de 15 ans : le compte se crée avec un parent ou un responsable légal, '
                'de préférence avec son adresse e-mail.',
                style: textes.bodyMedium,
              ),
            ),
            const SizedBox(height: 16),
          ],
          TextFormField(
            controller: _pseudo,
            decoration: const InputDecoration(
              labelText: 'Pseudo',
              helperText: 'Pas ton vrai nom : un pseudo suffit.',
            ),
            validator: (v) {
              final t = v?.trim() ?? '';
              return t.length < 2 || t.length > 30 ? 'Entre 2 et 30 caractères' : null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            autofillHints: const [AutofillHints.email],
            decoration: InputDecoration(labelText: moinsDe15 ? 'Adresse e-mail du parent' : 'Adresse e-mail'),
            validator: _validerEmail,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _motDePasse,
            obscureText: true,
            autofillHints: const [AutofillHints.newPassword],
            decoration: const InputDecoration(labelText: 'Mot de passe (8 caractères minimum)'),
            validator: _validerMotDePasse,
          ),
          if (moinsDe15) ...[
            const SizedBox(height: 8),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: _consentement,
              onChanged: (v) => setState(() => _consentement = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text(
                'Je suis le parent ou le responsable légal, et j’accepte la création de ce compte '
                'et l’enregistrement de la progression de mon enfant.',
              ),
            ),
          ],
          const SizedBox(height: 20),
          FilledButton(
            onPressed: _enCours ? null : () => _inscrire(tranche),
            child: Text(_enCours ? 'Création…' : 'Créer le compte'),
          ),
          const SizedBox(height: 12),
          Text(
            'Le compte garde ton pseudo, ta tranche d’âge et ton abonnement. '
            'Tu peux le supprimer à tout moment depuis cet écran.',
            style: textes.bodySmall,
          ),
        ],
      ),
    );
  }
}

class _Profil extends ConsumerStatefulWidget {
  const _Profil({required this.compte});

  final CompteConnecte compte;

  @override
  ConsumerState<_Profil> createState() => _ProfilState();
}

class _ProfilState extends ConsumerState<_Profil> {
  bool _enCours = false;

  Future<void> _portail() async {
    setState(() => _enCours = true);
    try {
      final url = await ref.read(apiAbonnementProvider).portail(jeton: widget.compte.jeton);
      await launchUrl(url, webOnlyWindowName: '_self');
    } catch (e) {
      if (mounted) afficherErreur(context, e);
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  Future<void> _supprimer() async {
    final confirme = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Supprimer le compte ?'),
        content: const Text(
          'L’abonnement en cours est résilié, puis le compte et toute la progression enregistrée '
          'sont effacés. C’est définitif.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: const Text('Annuler')),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: Palette.faux),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirme != true) return;
    setState(() => _enCours = true);
    try {
      await ref.read(apiAbonnementProvider).supprimerCompte(jeton: widget.compte.jeton);
      await ref.read(serviceCompteProvider).deconnecter();
    } catch (e) {
      if (mounted) afficherErreur(context, e);
    } finally {
      if (mounted) setState(() => _enCours = false);
    }
  }

  static String _date(DateTime d) {
    String deux(int n) => n.toString().padLeft(2, '0');
    final l = d.toLocal();
    return '${deux(l.day)}/${deux(l.month)}/${l.year}';
  }

  @override
  Widget build(BuildContext context) {
    final profil = ref.watch(profilProvider);
    final textes = Theme.of(context).textTheme;

    return RefreshIndicator(
      onRefresh: () => ref.refresh(profilProvider.future),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        children: [
          profil.when(
            loading: () => const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
            error: (e, _) => Text('Profil illisible : $e'),
            data: (p) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(p?.pseudo ?? 'Cavalier', style: textes.headlineSmall),
                Text(widget.compte.email ?? '', style: textes.bodyMedium),
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(color: Palette.orPale, borderRadius: BorderRadius.circular(16)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Offre ${p?.plan.libelle ?? 'Gratuit'}', style: textes.titleLarge),
                      if (p?.planFinLe != null)
                        Text('Renouvellement le ${_date(p!.planFinLe!)}', style: textes.bodyMedium),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if ((p?.plan ?? NiveauOffre.gratuit) == NiveauOffre.gratuit)
                  FilledButton(
                    onPressed: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(builder: (_) => const OffresEcran()),
                    ),
                    child: const Text('Voir les offres'),
                  )
                else
                  OutlinedButton(
                    onPressed: _enCours ? null : _portail,
                    child: const Text('Gérer mon abonnement'),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          OutlinedButton(
            onPressed: _enCours ? null : () => ref.read(serviceCompteProvider).deconnecter(),
            child: const Text('Se déconnecter'),
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: _enCours ? null : _supprimer,
            style: TextButton.styleFrom(foregroundColor: Palette.faux),
            child: const Text('Supprimer mon compte'),
          ),
        ],
      ),
    );
  }
}
