-- EquiTools Galop — comptes Supabase Auth et abonnements Stripe (v3).

-- Colonnes Stripe et consentement parental sur le profil.
alter table public.profils
  add column stripe_customer_id text unique,
  add column stripe_subscription_id text,
  add column consentement_parent_le timestamptz;

-- Le profil est créé par la base à l'inscription (déclencheur ci-dessous),
-- jamais par l'app : la politique d'insertion côté client disparaît.
drop policy if exists profils_creation on public.profils;

-- Rappel : seules ces colonnes sont modifiables par l'utilisateur.
-- plan, plan_fin_le et les colonnes Stripe ne le sont que par la clé de
-- service (webhook Stripe) : impossible de changer d'offre sans payer.
revoke insert, update on public.profils from anon, authenticated;
grant update (pseudo, galop_actuel, galop_vise, date_examen) on public.profils to authenticated;

create or replace function public.creer_profil() returns trigger
language plpgsql security definer set search_path = public
as $$
declare
  v_pseudo text := trim(coalesce(new.raw_user_meta_data ->> 'pseudo', ''));
  v_tranche text := new.raw_user_meta_data ->> 'tranche_age';
begin
  insert into public.profils (id, pseudo, tranche_age, consentement_parent_le)
  values (
    new.id::text,
    case when char_length(v_pseudo) between 2 and 30 then v_pseudo else 'Cavalier' end,
    case when v_tranche = 'moins_15' then 'moins_15' else '15_plus' end,
    case when new.raw_user_meta_data ->> 'consentement_parent' = 'true' then now() end
  )
  on conflict (id) do nothing;
  return new;
end
$$;

drop trigger if exists auth_creer_profil on auth.users;
create trigger auth_creer_profil
after insert on auth.users
for each row execute function public.creer_profil();
