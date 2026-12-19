-- Escola Digital v2: base de dados completa
-- Supabase > SQL Editor > New query > cola tudo > Run

-- ========== TABELAS ==========
create table turmas (
  id uuid primary key default gen_random_uuid(),
  nome text not null unique
);

create table alunos (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  data_nascimento date,
  turma_id uuid references turmas(id),
  encarregado text,
  telefone text,
  criado_em timestamptz default now()
);

create table perfis (            -- quem é cada conta de login
  id uuid primary key references auth.users(id) on delete cascade,
  nome text not null,
  papel text not null check (papel in ('aluno','professor','tesouraria','diretor')),
  aluno_id uuid references alunos(id)   -- só para contas de alunos
);

create table professores (
  id uuid primary key default gen_random_uuid(),
  nome text not null,
  ativo boolean not null default true
);

create table faltas (
  id uuid primary key default gen_random_uuid(),
  aluno_id uuid not null references alunos(id) on delete cascade,
  data date not null default current_date,
  presente boolean not null,
  unique (aluno_id, data)
);

create table pagamentos (
  id uuid primary key default gen_random_uuid(),
  aluno_id uuid not null references alunos(id) on delete cascade,
  mes text not null,               -- exemplo: 2027-01
  valor numeric(12,2) not null,
  pago boolean not null default false,
  unique (aluno_id, mes)
);

create table notas (
  id uuid primary key default gen_random_uuid(),
  aluno_id uuid not null references alunos(id) on delete cascade,
  disciplina text not null,
  periodo text not null,
  valor numeric(4,1) not null check (valor between 0 and 20)
);

create table castigos (
  id uuid primary key default gen_random_uuid(),
  professor_id uuid not null references professores(id),
  tipo text not null,
  motivo text not null,
  decidido_em date not null default current_date
);

-- Denúncias anónimas: NÃO têm nenhuma ligação ao aluno.
create table denuncias (
  id uuid primary key default gen_random_uuid(),
  professor_id uuid not null references professores(id),
  texto text not null,
  grave boolean not null default false,
  falsa boolean not null default false,
  criada_em date not null default current_date,   -- só a data, sem hora
  castigo_id uuid references castigos(id)
);

-- Guarda apenas "este aluno já denunciou este professor" (para contar 1 vez por aluno).
-- Nunca é ligada ao texto. Ninguém consegue ler esta tabela pela app.
create table denuncia_registos (
  aluno_id uuid not null references alunos(id) on delete cascade,
  professor_id uuid not null references professores(id),
  primary key (aluno_id, professor_id)
);

-- ========== FUNÇÕES AUXILIARES ==========
create or replace function meu_papel() returns text
language sql stable security definer set search_path = public as
$$ select papel from perfis where id = auth.uid() $$;

create or replace function meu_aluno() returns uuid
language sql stable security definer set search_path = public as
$$ select aluno_id from perfis where id = auth.uid() $$;

-- O aluno envia uma denúncia anónima
create or replace function enviar_denuncia(p_professor uuid, p_texto text, p_grave boolean)
returns void language plpgsql security definer set search_path = public as $$
declare a uuid;
begin
  a := meu_aluno();
  if meu_papel() is distinct from 'aluno' or a is null then
    raise exception 'Só alunos podem denunciar.';
  end if;
  if length(trim(coalesce(p_texto,''))) < 10 then
    raise exception 'Descreve melhor o que aconteceu.';
  end if;
  begin
    insert into denuncia_registos(aluno_id, professor_id) values (a, p_professor);
  exception when unique_violation then
    raise exception 'Já denunciaste este professor.';
  end;
  insert into denuncias(professor_id, texto, grave)
  values (p_professor, trim(p_texto), coalesce(p_grave, false));
end $$;

-- O diretor aplica castigo: só com mais de 10 denúncias válidas, ou caso grave
create or replace function aplicar_castigo(p_professor uuid, p_tipo text, p_motivo text)
returns void language plpgsql security definer set search_path = public as $$
declare total int; graves int; cid uuid;
begin
  if meu_papel() is distinct from 'diretor' then
    raise exception 'Só o diretor pode aplicar castigos.';
  end if;
  if length(trim(coalesce(p_motivo,''))) < 5 then
    raise exception 'Escreve o motivo da decisão.';
  end if;
  select count(*), count(*) filter (where grave) into total, graves
  from denuncias where professor_id = p_professor and castigo_id is null and not falsa;
  if total <= 10 and graves = 0 then
    raise exception 'Precisa de mais de 10 denúncias válidas (ou um caso grave).';
  end if;
  insert into castigos(professor_id, tipo, motivo)
  values (p_professor, p_tipo, trim(p_motivo)) returning id into cid;
  update denuncias set castigo_id = cid
  where professor_id = p_professor and castigo_id is null and not falsa;
end $$;

-- ========== SEGURANÇA (quem vê e mexe em quê) ==========
alter table turmas enable row level security;
alter table alunos enable row level security;
alter table perfis enable row level security;
alter table professores enable row level security;
alter table faltas enable row level security;
alter table pagamentos enable row level security;
alter table notas enable row level security;
alter table castigos enable row level security;
alter table denuncias enable row level security;
alter table denuncia_registos enable row level security;  -- sem regras = ninguém lê

create policy "ver turmas" on turmas for select to authenticated using (true);
create policy "gerir turmas" on turmas for all to authenticated
  using (meu_papel() in ('tesouraria','diretor')) with check (meu_papel() in ('tesouraria','diretor'));

create policy "ver alunos" on alunos for select to authenticated
  using (meu_papel() in ('professor','tesouraria','diretor') or id = meu_aluno());
create policy "gerir alunos" on alunos for all to authenticated
  using (meu_papel() in ('tesouraria','diretor')) with check (meu_papel() in ('tesouraria','diretor'));

create policy "ver o meu perfil" on perfis for select to authenticated
  using (id = auth.uid() or meu_papel() = 'diretor');
create policy "diretor gere perfis" on perfis for all to authenticated
  using (meu_papel() = 'diretor') with check (meu_papel() = 'diretor');

create policy "ver professores" on professores for select to authenticated using (true);
create policy "gerir professores" on professores for all to authenticated
  using (meu_papel() = 'diretor') with check (meu_papel() = 'diretor');

create policy "ver faltas" on faltas for select to authenticated
  using (meu_papel() in ('professor','tesouraria','diretor') or aluno_id = meu_aluno());
create policy "gerir faltas" on faltas for all to authenticated
  using (meu_papel() in ('professor','diretor')) with check (meu_papel() in ('professor','diretor'));

create policy "ver pagamentos" on pagamentos for select to authenticated
  using (meu_papel() in ('tesouraria','diretor') or aluno_id = meu_aluno());
create policy "gerir pagamentos" on pagamentos for all to authenticated
  using (meu_papel() in ('tesouraria','diretor')) with check (meu_papel() in ('tesouraria','diretor'));

create policy "ver notas" on notas for select to authenticated
  using (meu_papel() in ('professor','tesouraria','diretor') or aluno_id = meu_aluno());
create policy "gerir notas" on notas for all to authenticated
  using (meu_papel() in ('professor','diretor')) with check (meu_papel() in ('professor','diretor'));

create policy "diretor ve castigos" on castigos for select to authenticated using (meu_papel() = 'diretor');

create policy "diretor ve denuncias" on denuncias for select to authenticated using (meu_papel() = 'diretor');
create policy "diretor marca falsas" on denuncias for update to authenticated
  using (meu_papel() = 'diretor') with check (meu_papel() = 'diretor');
