# Escola Digital (versão 2)

Sistema de gestão para escola, feito para acabar com a papelada.

## Quem usa e o que vê

| Perfil | O que faz |
|---|---|
| **Aluno** | Vê as suas notas, faltas e propinas. Faz denúncias anónimas. |
| **Professor** | Faz a chamada, regista as aulas no **livro de ponto**, dá notas de **avaliação contínua**, publica provas de trimestre (matéria para os alunos), corrige com IA e lança notas. |
| **Tesouraria** | Matricula alunos, cria turmas, gera cobranças e marca pagamentos. |
| **Diretor** | Painel com gráficos, avisos por classe, sanções por turma, denúncias anónimas, castigos e professores. |

## Denúncias anónimas

- O texto da denúncia **não tem ligação ao aluno**.
- Cada aluno só pode denunciar cada professor **uma vez**, por isso as denúncias contadas são de alunos diferentes.
- Só o diretor lê as denúncias. Ele pode marcar uma como **falsa** (deixa de contar).
- O castigo só pode ser aplicado com **mais de 10 denúncias válidas**, ou se existir um **caso grave**. A regra é verificada no servidor, não só no botão.

## Como pôr a funcionar

### 1. Base de dados (Supabase)

1. Cria um projeto em **supabase.com**.
2. **SQL Editor** > **New query**, cola todo o `supabase/schema.sql` e clica **Run**.
3. Faz o mesmo com o `supabase/schema_parte2.sql` (provas, avisos e sanções) e depois com o `supabase/schema_parte3.sql` (salas, avaliação contínua e livro de ponto). Corre sempre o `schema.sql` primeiro.

### 2. Ligar o site

1. **Project Settings** > **API**: copia o **Project URL** e a chave **anon public**.
2. Cola-os no ficheiro `config.js`.

### 3. Criar a escola e as contas

1. Abre o site, escreve um email e uma senha e toca em **Sou uma escola nova: criar conta**.
2. Se o Supabase pedir confirmação por email, confirma no teu email e volta a entrar.
3. Preenche o nome da escola e escolhe o **nível**: Primária (1ª a 6ª), Secundária (7ª a 9ª) ou Ensino médio (10ª a 13ª). Tu ficas como **diretor**.
4. No separador **Controlo**, o diretor cria as contas dos professores, da tesouraria e dos alunos. Mais ninguém cria contas.

### 4. Publicar no GitHub

1. Cria um repositório e envia todos os ficheiros.
2. **Settings** > **Pages** > **Deploy from a branch** > `main` > `/ (root)` > **Save**.
3. Abre o endereço que o GitHub mostrar. No telemóvel, usa **Adicionar ao ecrã inicial**.

### 5. Primeiro uso (como diretor)

1. **Controlo**: adiciona os professores e cria as contas de acesso.
2. **Matrícula**: cria as turmas (classe, letra e sala) e matricula os alunos.
3. **Horário**: monta o horário semanal de cada turma.

## Provas e correção com IA

- O professor cria a prova de trimestre: matéria, perguntas e respostas certas. Os alunos da classe só veem a **matéria**, até ao dia da prova. Depois ela desaparece da vista deles.
- Para corrigir, o professor escolhe o aluno, escreve (ou cola) as respostas e toca em **Corrigir com IA**. A IA sugere as notas e o professor **confirma ou muda** antes de lançar.
- As chaves da IA ficam guardadas no Supabase, nunca no site. Usamos **Gemini** e **Groq**, 3 chaves de cada. Se uma falhar ou a quota acabar, a função tenta a seguinte. Passos (uma só vez):
  1. No Supabase, abre **Edge Functions** > **Deploy a new function** > **Via Editor**. Dá o nome `corrigir` e cola o conteúdo de `supabase/functions/corrigir/index.ts`. Faz **Deploy**.
  2. Em **Edge Functions** > **Secrets**, cria estes segredos (um por chave): `GEMINI_KEY_1`, `GEMINI_KEY_2`, `GEMINI_KEY_3`, `GROQ_KEY_1`, `GROQ_KEY_2`, `GROQ_KEY_3`.
  3. Opcional: `GEMINI_MODEL` e `GROQ_MODEL`, para trocar de modelo sem mexer no código. Se não criares, usa `gemini-3.8-flash` e `openai/gpt-oss-120b`.
- Podes começar só com uma chave de cada. As que faltarem são ignoradas.

## Mensagens e sanções

- As mensagens são separadas por **classe** (10ª, 11ª, 12ª, 13ª) ou para toda a escola. Os alunos só leem, não há conversa.
- Sanção a uma turma: o diretor escolhe a classe e a turma e escreve a sanção. Aparece como mensagem para todos, mas com o nome da turma no título.

## Listas, salas e livro de ponto

- Cada turma tem uma **sala**. A lista de alunos de cada turma é sempre ordenada **de A a Z**, com número (1, 2, 3...). Quando entra um aluno novo, a lista reorganiza-se sozinha.
- O **livro de ponto**: o professor regista cada aula (turma, disciplina, hora e sumário). A data e o nome ficam automáticos. O diretor vê no painel as aulas registadas hoje.
- **Avaliação contínua**: o professor lança a nota escolhendo o tipo "Avaliação contínua" ou "Prova".

## Instalar no telemóvel (Android e iPhone)

A app funciona no navegador e instala-se no ecrã inicial, sem loja de aplicações.

- **Android (Chrome):** abre o endereço do site, toca nos três pontos e em **Instalar app** (ou **Adicionar ao ecrã inicial**).
- **iPhone (Safari):** abre o endereço no **Safari**, toca no botão de **Partilhar** e em **Adicionar ao ecrã principal**.

## Várias escolas

Cada escola tem os seus próprios dados, separados das outras. Uma escola nunca vê os alunos, notas ou denúncias de outra.

## Estrutura

```
escola-digital/
├── index.html        ← o site
├── config.js         ← os dados do teu Supabase
├── manifest.json     ← faz o site instalar-se como app
├── sw.js             ← abre a app mesmo com internet fraca
├── icon-180.png, icon-192.png, icon-512.png  ← ícone da app
├── README.md
└── supabase/
    ├── schema.sql
    ├── schema_parte2.sql
    ├── schema_parte3.sql
    ├── schema_parte4.sql
    ├── schema_parte5.sql
    └── functions/
        ├── corrigir/index.ts
        └── criar-conta/index.ts
```
