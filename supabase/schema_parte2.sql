-- Escola Digital: parte 2 (provas, mensagens por classe, sanções)
-- Corre DEPOIS do schema.sql: SQL Editor > New query > cola tudo > Run

-- ========== CLASSES ==========
alter table turmas
  add column classe int check (classe between 10 and 13),
  add column numero text;

create or replace function minha_classe() returns int
language sql stable security definer set search_path = public as $$
  select t.classe from perfis p
  join alunos a on a.id = p.aluno_id
  join turmas t on t.id = a.turma_id
  where p.id = auth.uid()
$$;

-- ========== PROVAS ==========
create table provas (
  id uuid primary key default gen_random_uuid(),
  criado_por uuid not null default auth.uid(),
  titulo text not null,
  disciplina text not null,
  classe int not null check (classe between 10 and 13),
  periodo text not null,
  data_prova date not null,
  materia text,                    -- o tópico que os alunos vão ver
  criada_em timestamptz default now()
);

create table prova_perguntas (     -- respostas certas: só o professor vê
  id uuid primary key default gen_random_uuid(),
  prova_id uuid not null references provas(id) on delete cascade,
  ordem int not null default 0,
  pergunta text not null,
  resposta_certa text not null,
  pontos numeric(4,1) not null check (pontos > 0)
);

create table respostas (
  id uuid primary key default gen_random_uuid(),
  prova_id uuid not null references provas(id) on delete cascade,
  aluno_id uuid not null references alunos(id) on delete cascade,
  pergunta_id uuid not null references prova_perguntas(id) on delete cascade,
  texto text,
  nota_ia numeric(4,1),
  comentario_ia text,
  nota_final numeric(4,1),
  unique (prova_id, aluno_id, pergunta_id)
);

alter table notas
  add column prova_id uuid references provas(id) on delete set null,
  add constraint notas_aluno_prova unique (aluno_id, prova_id);

-- ========== MENSAGENS E SANÇÕES (só leitura para os alunos) ==========
create table comunicados (
  id uuid primary key default gen_random_uuid(),
  tipo text not null check (tipo in ('aviso','sancao')),
  classe int check (classe between 10 and 13),   -- vazio = toda a escola
  turma_id uuid references turmas(id),
  titulo text not null,
  texto text not null,
  criado_em timestamptz not null default now(),
  check (tipo <> 'sancao' or turma_id is not null)
);

-- ========== SEGURANÇA ==========
alter table provas enable row level security;
alter table prova_perguntas enable row level security;
alter table respostas enable row level security;
alter table comunicados enable row level security;

create policy "gerir provas" on provas for all to authenticated
  using (meu_papel() = 'diretor' or (meu_papel() = 'professor' and criado_por = auth.uid()))
  with check (meu_papel() = 'diretor' or (meu_papel() = 'professor' and criado_por = auth.uid()));
-- O aluno só vê provas da sua classe, até ao dia da prova (depois "desaparecem")
create policy "alunos veem provas" on provas for select to authenticated
  using (meu_papel() = 'aluno' and classe = minha_classe() and data_prova >= current_date);

create policy "gerir perguntas" on prova_perguntas for all to authenticated
  using (exists (select 1 from provas p where p.id = prova_id
         and (meu_papel() = 'diretor' or (meu_papel() = 'professor' and p.criado_por = auth.uid()))))
  with check (exists (select 1 from provas p where p.id = prova_id
         and (meu_papel() = 'diretor' or (meu_papel() = 'professor' and p.criado_por = auth.uid()))));

create policy "gerir respostas" on respostas for all to authenticated
  using (exists (select 1 from provas p where p.id = prova_id
         and (meu_papel() = 'diretor' or (meu_papel() = 'professor' and p.criado_por = auth.uid()))))
  with check (exists (select 1 from provas p where p.id = prova_id
         and (meu_papel() = 'diretor' or (meu_papel() = 'professor' and p.criado_por = auth.uid()))));
create policy "ver as minhas respostas" on respostas for select to authenticated
  using (aluno_id = meu_aluno());

create policy "ver comunicados" on comunicados for select to authenticated
  using (tipo = 'sancao'
         or meu_papel() in ('professor','tesouraria','diretor')
         or classe is null or classe = minha_classe());
create policy "diretor publica" on comunicados for all to authenticated
  using (meu_papel() = 'diretor') with check (meu_papel() = 'diretor');

-- ========== LIMPEZA AUTOMÁTICA (opcional) ==========
-- Apaga provas com mais de 30 dias. Para correr todos os dias:
-- ativa a extensão pg_cron em Database > Extensions e depois corre:
--   select cron.schedule('limpar-provas', '0 3 * * *', 'select limpar_provas_antigas()');
create or replace function limpar_provas_antigas() returns void
language sql security definer set search_path = public as $$
  delete from provas where data_prova < current_date - 30;
$$;
