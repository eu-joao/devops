# Sincronização de skills compartilhadas

O workflow `sync-skills.yml` compara as skills de `.agents/skills/` deste repositório com as cópias nos projetos consumidores e abre PRs apenas onde existem diferenças. Ele roda toda segunda-feira às 03:30 UTC e pode ser executado manualmente em **Actions > Sincronizar skills compartilhadas > Run workflow**.

A automação é determinística: não usa provedores de IA nem consome cotas. O repositório `devops` continua sendo a única fonte de verdade das skills.

## Configuração

A lista de consumidores e skills fica em [`.agents/skills/sync.json`](../.agents/skills/sync.json):

| Campo | Descrição |
| --- | --- |
| `repository` | Repositório consumidor (`owner/nome`) ou uma URL/patch local para testes. |
| `skills` | Skills de `.agents/skills/` que o consumidor recebe. |
| `base` | Branch de destino do PR; opcional, o padrão é `main`. |

Para adicionar um consumidor, inclua uma entrada em `consumers` e instale o GitHub App nele. Nenhuma outra alteração é necessária.

## Funcionamento

1. O workflow faz o checkout deste repositório e executa `scripts/sync-skills.sh`.
2. O script clona cada consumidor e compara cada skill listada com a origem usando `diff`.
3. Sem diferenças, a execução termina sem abrir PR.
4. Com diferenças, o script copia as skills alteradas para a branch fixa `chore/sync-skills` do consumidor, faz commit e push.
5. O PR é aberto apenas se não existir um PR aberto para essa branch; execuções seguintes atualizam o PR existente em vez de duplicar.

O corpo do PR indica a origem (`eu-joao/devops@<sha>`) e lista cada skill sincronizada como `adicionada` ou `atualizada`.

## Permissões

O job tem apenas `contents: read` e não recebe secrets de IA. A publicação usa o GitHub App, com os secrets `GH_APP_ID` e `GH_APP_PRIVATE_KEY` configurados **neste repositório** (`devops`). O App precisa estar instalado nos consumidores e ter as permissões:

- Contents: read/write (criar branch e commit).
- Pull requests: read/write (abrir e atualizar PR).

Sem o App configurado, o workflow relata as diferenças com um aviso e não publica nada.

## Execução manual

No GitHub, use **Actions > Sincronizar skills compartilhadas > Run workflow**.

Localmente, com um token que tenha `contents: write` e `pull-requests: write` nos consumidores:

```bash
GH_TOKEN=<token> bash scripts/sync-skills.sh
```

Sem `GH_TOKEN`, o script compara e relata diferenças sem publicar.
