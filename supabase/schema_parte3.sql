-- Escola Digital: parte 3 (salas, avaliação contínua, livro de ponto)
-- Corre DEPOIS do schema.sql e do schema_parte2.sql.
-- (Se o Claude já fez isto por ti no Supabase, não precisas de correr outra vez.)

alter table turmas add column sala text;

alter table notas
  add column tipo text not null default 'prova'
  check (tipo in ('prova','avaliacao_continua'));

create table livro_ponto (
  id uuid primary key default gen_random_uuid(),
  criado_por uuid not null default auth.uid() references perfis(id),
  turma_id uuid not null references turmas(id),
  disciplina text not null,
  data date not null default current_date,
  hora text,
  sumario text not null,
  criado_em timestamptz default now()
);

alter table livro_ponto enable row level security;

create policy "livro de ponto" on livro_ponto for all to authenticated
  using (meu_papel() = 'diretor' or (meu_papel() = 'professor' and criado_por = auth.uid()))
  with check (meu_papel() = 'diretor' or (meu_papel() = 'professor' and criado_por = auth.uid()));
