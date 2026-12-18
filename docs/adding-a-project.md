# Adicionando um projeto

## 1. Escolha os workflows

A implementação da CI é mantida em `eu-joao/devops`. No projeto consumidor, crie somente arquivos pequenos em `.github/workflows/` que definem os eventos e chamam os workflows centrais com `uses`.

Não copie etapas, scripts ou arquivos de implementação para o projeto consumidor.

### Estratégia de branches

Use Trunk-Based Development nos projetos:

- `main` é a única branch permanente e deve permanecer funcional.
- Crie branches curtas e descritivas, como `feat/game-board`, `fix/win-detection`, `docs/setup-guide` ou `ci/android-build`.
- Não exija número de issue no nome da branch.
- Abra PRs diretamente para `main` e faça merge depois da aprovação dos checks e da revisão.
- Exclua branches após o merge. Projetos com release-please não criam tags à mão: a automação cria a tag e o GitHub Release (veja a seção Releases com release-please).

O workflow chamador deve executar a CI em PRs destinados a `main` e em pushes para `main`. Não crie uma branch permanente `dev` apenas para integração.

### Vue, React ou outro projeto Node

Use `ci-node.yml` para verificações genéricas de Node:

```yaml
name: CI

on:
  push:
    branches: [main]
  pull_request:
    branches: [main]

jobs:
  ci:
    permissions:
      contents: read
    uses: eu-joao/devops/.github/workflows/ci-node.yml@main
    with:
      package_manager: npm
```

O workflow executa lint, typecheck, testes e build quando os scripts correspondentes existem no `package.json`. Os inputs `run_lint`, `run_typecheck`, `run_tests` e `run_build` controlam essas etapas.

### Mobile com Expo / React Native

Use `ci-mobile-expo.yml`. Ele instala dependências e pode executar Prettier, lint, TypeScript, Expo Doctor e exportação de bundles para iOS, Android e Web.

```yaml
jobs:
  mobile:
    permissions:
      contents: read
    uses: eu-joao/devops/.github/workflows/ci-mobile-expo.yml@main
    with:
      package_manager: npm
```

As etapas podem ser desligadas pelos inputs `run_prettier`, `run_lint`, `run_typecheck`, `run_expo_doctor` e `run_export` quando o projeto não usar a verificação correspondente.

### Web com Next.js

Use `ci-nextjs.yml`:

```yaml
jobs:
  web:
    permissions:
      contents: read
    uses: eu-joao/devops/.github/workflows/ci-nextjs.yml@main
    with:
      package_manager: npm
```

O workflow executa lint, Next.js typegen, TypeScript, build e, quando houver script `test`, testes. Os inputs `run_lint`, `run_typecheck`, `run_build` e `run_tests` controlam essas etapas.

### Spring Boot / Maven

Use `ci-spring.yml`:

```yaml
jobs:
  backend:
    permissions:
      contents: read
    uses: eu-joao/devops/.github/workflows/ci-spring.yml@main
    with:
      working_directory: "backend"
```

### Projetos com mais de uma stack ou monorepos

Declare um job para cada workflow aplicável. Cada job pode apontar para seu próprio diretório de trabalho. Informe `working_directory` somente quando a aplicação não estiver na raiz do repositório.

Por exemplo, para um frontend dentro de `frontend/`:

```yaml
jobs:
  web:
    permissions:
      contents: read
    uses: eu-joao/devops/.github/workflows/ci-nextjs.yml@main
    with:
      working_directory: frontend
```

### Verificações adicionais

Título de PR, mensagens de commit e Markdownlint são workflows separados para que cada projeto escolha quais verificações deseja adotar:

```yaml
jobs:
  pr-title:
    permissions:
      pull-requests: read
    uses: eu-joao/devops/.github/workflows/ci-pr-title.yml@main

  commitlint:
    permissions:
      contents: read
    uses: eu-joao/devops/.github/workflows/ci-commitlint.yml@main

  markdownlint:
    permissions:
      contents: read
    uses: eu-joao/devops/.github/workflows/ci-markdownlint.yml@main
```

O workflow de Commitlint instala a ferramenta diretamente no ambiente da CI e usa a configuração do projeto consumidor. Não exige `package.json`, lockfile ou dependências Node no repositório; basta manter um arquivo de configuração do Commitlint, como `commitlint.config.mjs`.

O workflow de Markdownlint verifica `**/*.md` por padrão, desativa `MD013` (comprimento de linha) e permite títulos repetidos em seções diferentes (`MD024` com `siblings_only`). O `CHANGELOG.md` gerado pelo release-please fica fora da verificação, porque esse formato tem linhas em branco dobradas entre as seções. Projetos podem sobrescrever esse padrão ou configurar outras regras em `.markdownlint-cli2.yaml` ou `.markdownlint.yaml`. Use o input `globs` para restringir ou ampliar os arquivos verificados.

### Releases com release-please

Para gerar versão, changelog, tag e GitHub Release a partir dos Conventional Commits, crie o chamador em `.github/workflows/release-please.yml`:

```yaml
name: release-please

on:
  push:
    branches: [main]

permissions: {}

jobs:
  release-please:
    permissions:
      contents: write
      issues: write
      pull-requests: write
    uses: eu-joao/devops/.github/workflows/release-please.yml@main
```

O projeto mantém também:

- `release-please-config.json`: define a estratégia de release, a versão inicial e as seções do changelog por tipo de commit.
- `.release-please-manifest.json`: começa vazio (`{}`) na primeira adoção e passa a registrar a versão atual a cada release.
- `version.txt` com o conteúdo `0.0.0`: obrigatório quando a estratégia é `simple`, porque ela atualiza esse arquivo em vez de criá-lo. Precisa existir antes da primeira release.

O workflow roda em pushes para a `main`. Ele abre ou atualiza o PR de release; depois do merge desse PR, cria a tag e o GitHub Release. Não edite `version.txt`, `CHANGELOG.md` nem o manifesto à mão.

Os inputs `config_file`, `manifest_file` e `target_branch` são opcionais; sem `target_branch`, o PR de release mira a branch padrão do repositório. Sem o secret opcional `token`, a automação usa o `GITHUB_TOKEN` da execução. Nesse caso, o repositório precisa permitir que o GitHub Actions crie pull requests. Em Settings → Actions → General → Workflow permissions, ative a opção "Allow GitHub Actions to create and approve pull requests"; sem ela, a execução falha ao abrir o PR de release. Atenção: PRs criados com `GITHUB_TOKEN` não disparam outros workflows. Para que o PR de release também rode a CI, encaminhe no chamador um token de PAT ou de GitHub App como secret `token`.

## 2. Configuração de pacotes

Os workflows Node especializados aceitam `npm`, `pnpm` ou `yarn`, usam o lockfile do diretório indicado e instalam dependências em modo imutável.

Todos os workflows compartilham Node.js 24 e Java Temurin 17 como padrões. Para um projeto que precise de outra versão, informe `node_version` ou `java_version` no bloco `with` do workflow consumidor. Não é necessário alterar o workflow central.

## 3. Templates de contribuição

O template de issue fica em `.github/ISSUE_TEMPLATE/` e o de pull request em `.github/pull_request_template.md`.

## 4. Habilite agentes (opcional)

Os workflows de agentes também são reutilizáveis. No repositório consumidor, crie um arquivo pequeno para o evento desejado e aponte para um dos workflows centrais:

- `agent-review-pr.yml`: revisão de pull requests.
- `agent-triage-issue.yml`: triagem de issues.
- `agent-update-deps.yml`: atualização de dependências.

Informe o input obrigatório `devops_repository: eu-joao/devops`. Use `devops_ref` para selecionar a branch, tag ou SHA do repositório compartilhado. Configure `agent_provider` e encaminhe os secrets necessários. Consulte [secrets.md](secrets.md) e [permissions.md](permissions.md).

A CI determinística não depende de secrets de IA nem de GitHub App.

## 5. Fixe uma versão

Durante o desenvolvimento, `@main` acompanha as alterações mais recentes. O resolvedor de runtime é chamado por caminho relativo dentro do repositório central e acompanha automaticamente a mesma branch, tag ou SHA do workflow consumidor. Depois de validar uma versão estável, prefira uma tag ou SHA completo para execuções reproduzíveis.
