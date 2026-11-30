-- EquiTools Galop — schéma initial (lot 1, pas encore utilisé par l'app).
-- À appliquer d'abord sur le projet Supabase de DÉVELOPPEMENT.
--
-- Identité : user_id est le « sub » du jeton (auth.jwt() ->> 'sub').
-- Cela fonctionne avec Supabase Auth comme avec Firebase Auth branché en
-- fournisseur tiers : la décision sur le compte EquiTools commun reste ouverte.

create or replace function public.utilisateur_courant() returns text
language sql stable
as $$ select auth.jwt() ->> 'sub' $$;

-- ---------------------------------------------------------------------------
-- Contenu pédagogique : lisible par tous une fois publié, écrit seulement
-- avec la clé de service (aucune politique d'écriture).
-- ---------------------------------------------------------------------------

create table public.galops (
  id text primary key,                      -- ex. 'cavalier-1'
  filiere text not null check (filiere in ('cavalier', 'poney', 'specialite')),
  niveau int not null check (niveau between 1 and 7),
  libelle text not null,
  version_programme text not null
);

create table public.notions (
  id text primary key,                      -- ex. 'g1-fiche-allures'
  galop_id text not null references public.galops (id),
  domaine text not null check (domaine in (
    'connaissances_generales', 'connaissance_cheval', 'soins_cheval',
    'pratique_a_pied', 'pratique_a_cheval')),
  titre text not null,
  fiche_markdown text not null,
  rang int not null check (rang >= 1),
  image_url text,
  statut text not null default 'brouillon'
    check (statut in ('brouillon', 'relue', 'publiee', 'retiree')),
  unique (galop_id, rang)
);

create table public.questions (
  id text primary key,                      -- ex. 'g1-allures-pas'
  galop_id text not null references public.galops (id),
  notion_id text references public.notions (id),
  domaine text not null check (domaine in (
    'connaissances_generales', 'connaissance_cheval', 'soins_cheval',
    'pratique_a_pied', 'pratique_a_cheval')),
  type text not null check (type in ('qcm', 'vrai_faux', 'ordre', 'figure')),
  enonce text not null,
  choix jsonb not null,
  bonne_reponse jsonb not null,
  explication text not null,
  difficulte int not null default 1 check (difficulte between 1 and 3),
  figure jsonb,                             -- séquence lue par equitools_carriere
  statut text not null default 'brouillon'
    check (statut in ('brouillon', 'relue', 'publiee', 'retiree')),
  relu_par text,
  mis_a_jour_le timestamptz not null default now()
);

create index questions_galop_statut on public.questions (galop_id, statut);

alter table public.galops enable row level security;
alter table public.notions enable row level security;
alter table public.questions enable row level security;

create policy galops_lecture on public.galops for select using (true);
create policy notions_lecture on public.notions for select using (statut = 'publiee');
create policy questions_lecture on public.questions for select using (statut = 'publiee');

-- ---------------------------------------------------------------------------
-- Profils. Pas de nom ni de date de naissance : une tranche d'âge suffit.
-- ---------------------------------------------------------------------------

create table public.profils (
  id text primary key default public.utilisateur_courant(),
  pseudo text not null check (char_length(pseudo) between 2 and 30),
  galop_actuel int check (galop_actuel between 0 and 7),
  galop_vise int check (galop_vise between 1 and 7),
  date_examen date,
  plan text not null default 'gratuit' check (plan in ('gratuit', 'medium', 'premium')),
  plan_fin_le timestamptz,
  tranche_age text not null check (tranche_age in ('moins_15', '15_plus')),
  parent_id text references public.profils (id) on delete set null,
  cree_le timestamptz not null default now()
);

alter table public.profils enable row level security;

create policy profils_lecture on public.profils for select
  using (id = public.utilisateur_courant() or parent_id = public.utilisateur_courant());
create policy profils_creation on public.profils for insert
  with check (id = public.utilisateur_courant() and plan = 'gratuit');
create policy profils_modification on public.profils for update
  using (id = public.utilisateur_courant());

-- Le plan n'est modifiable que par le webhook RevenueCat (clé de service),
-- et le lien parent seulement par un flux dédié (lot comptes).
revoke update on public.profils from anon, authenticated;
grant update (pseudo, galop_actuel, galop_vise, date_examen, tranche_age)
  on public.profils to authenticated;

-- Un parent lit les données de ses enfants liés.
create or replace function public.peut_lire(proprietaire text) returns boolean
language sql stable security definer set search_path = public
as $$
  select proprietaire = public.utilisateur_courant()
      or exists (
        select 1 from public.profils p
        where p.id = proprietaire and p.parent_id = public.utilisateur_courant()
      )
$$;

-- ---------------------------------------------------------------------------
-- Activité de révision
-- ---------------------------------------------------------------------------

create table public.reponses (
  id bigint generated always as identity primary key,
  user_id text not null default public.utilisateur_courant() references public.profils (id) on delete cascade,
  question_id text not null references public.questions (id),
  correcte boolean not null,
  duree_ms int check (duree_ms >= 0),
  repondu_le timestamptz not null default now()
);
create index reponses_utilisateur on public.reponses (user_id, repondu_le desc);

create table public.quiz_termines (
  id bigint generated always as identity primary key,
  user_id text not null default public.utilisateur_courant() references public.profils (id) on delete cascade,
  galop_id text not null references public.galops (id),
  bonnes int not null check (bonnes >= 0),
  total int not null check (total > 0 and bonnes <= total),
  termine_le timestamptz not null default now()
);
-- Sert au contrôle du quota mensuel côté serveur (lot abonnements).
create index quiz_termines_quota on public.quiz_termines (user_id, galop_id, termine_le);

create table public.revisions_espacees (
  user_id text not null default public.utilisateur_courant() references public.profils (id) on delete cascade,
  question_id text not null references public.questions (id),
  prochaine_date date not null,
  intervalle_j int not null check (intervalle_j >= 1),
  primary key (user_id, question_id)
);

create table public.signalements (
  id bigint generated always as identity primary key,
  question_id text not null references public.questions (id),
  user_id text not null default public.utilisateur_courant(),
  motif text not null check (char_length(motif) between 3 and 500),
  cree_le timestamptz not null default now(),
  unique (question_id, user_id)
);

alter table public.reponses enable row level security;
alter table public.quiz_termines enable row level security;
alter table public.revisions_espacees enable row level security;
alter table public.signalements enable row level security;

create policy reponses_lecture on public.reponses for select using (public.peut_lire(user_id));
create policy reponses_ajout on public.reponses for insert
  with check (user_id = public.utilisateur_courant());

create policy quiz_lecture on public.quiz_termines for select using (public.peut_lire(user_id));
create policy quiz_ajout on public.quiz_termines for insert
  with check (user_id = public.utilisateur_courant());

create policy revisions_toutes on public.revisions_espacees for all
  using (user_id = public.utilisateur_courant())
  with check (user_id = public.utilisateur_courant());

create policy signalements_ajout on public.signalements for insert
  with check (user_id = public.utilisateur_courant());

-- Retrait automatique d'une question après 3 signalements distincts,
-- jusqu'à relecture.
create or replace function public.retirer_si_signalee() returns trigger
language plpgsql security definer set search_path = public
as $$
begin
  if (select count(*) from public.signalements where question_id = new.question_id) >= 3 then
    update public.questions set statut = 'retiree', mis_a_jour_le = now()
    where id = new.question_id and statut = 'publiee';
  end if;
  return new;
end
$$;

create trigger signalements_retrait
after insert on public.signalements
for each row execute function public.retirer_si_signalee();

-- Référentiel des Galops de cavalier.
insert into public.galops (id, filiere, niveau, libelle, version_programme)
select 'cavalier-' || n, 'cavalier', n, 'Galop ' || n, 'à vérifier'
from generate_series(1, 7) as n;
